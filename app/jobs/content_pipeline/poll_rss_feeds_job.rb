module ContentPipeline
  class PollRssFeedsJob < ContentPipeline::ApplicationJob
    queue_as :default

    def perform
      new_count = 0

      ContentPipeline::InputSource.active.rss.each do |source|
        entries = ContentPipeline::FetchRssFeedService.new(input_source: source).call
        filter = ContentPipeline::KeywordFilterService.new(source.keyword_filter)

        entries.each do |entry|
          next if entry[:url].present? && ContentPipeline::Item.exists?(url: entry[:url])

          searchable_text = [ entry[:headline], entry[:raw_content] ].compact.join(" ")
          next unless filter.matches?(searchable_text)

          ContentPipeline::Item.create!(
            headline: entry[:headline],
            url: entry[:url],
            source_name: source.name,
            raw_content: entry[:raw_content],
            input_source: source,
            status: "pending"
          )
          new_count += 1
        end
      end

      ContentPipeline::NotifyAdminJob.perform_later(new_count: new_count)
    end
  end
end
