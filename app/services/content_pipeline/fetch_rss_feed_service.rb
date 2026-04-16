require "rss"
require "net/http"

module ContentPipeline
  class FetchRssFeedService
    def initialize(input_source:)
      @input_source = input_source
    end

    def call
      body = fetch(@input_source.feed_url)
      return [] if body.nil?

      parse(body)
    end

    private

    def fetch(url)
      uri = URI.parse(url)
      response = fetch_following_redirects(uri)
      response.body if response.is_a?(Net::HTTPSuccess)
    rescue StandardError => e
      Sentry.capture_exception(e, hint: { message: "FetchRssFeedService failed for #{url}" })
      nil
    end

    def fetch_following_redirects(uri, limit = 5)
      raise "Too many redirects fetching #{uri}" if limit.zero?

      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https") do |http|
        request = Net::HTTP::Get.new(uri)
        request["User-Agent"] = "RatePulse/1.0 RSS Reader"
        response = http.request(request)

        if response.is_a?(Net::HTTPRedirection)
          fetch_following_redirects(URI.parse(response["location"]), limit - 1)
        else
          response
        end
      end
    end

    def parse(body)
      feed = RSS::Parser.parse(body, false)
      return [] if feed.nil?

      items = feed.respond_to?(:entries) ? feed.entries : feed.items
      items.map do |entry|
        {
          headline: entry.title.respond_to?(:content) ? entry.title.content : entry.title.to_s,
          url: entry.respond_to?(:link) ? entry.link.to_s : nil,
          raw_content: extract_content(entry)
        }
      end
    rescue RSS::Error => e
      Sentry.capture_exception(e, hint: { message: "FetchRssFeedService failed to parse RSS for #{@input_source.feed_url}" })
      []
    end

    def extract_content(entry)
      if entry.respond_to?(:content) && entry.content
        entry.content.content
      elsif entry.respond_to?(:summary) && entry.summary
        entry.summary.respond_to?(:content) ? entry.summary.content : entry.summary.to_s
      elsif entry.respond_to?(:description)
        entry.description.to_s
      end
    end
  end
end
