module ContentPipeline
  class PollRssFeedsJob < ContentPipeline::ApplicationJob
    queue_as :default

    def perform
      new_count = 0

      ContentPipeline::InputSource.active.rss.each do |source|
        entries = ContentPipeline::FetchRssFeedService.new(input_source: source).call
        entries.each do |entry|
          next if entry[:url].present? && ContentPipeline::Item.exists?(url: entry[:url])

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
