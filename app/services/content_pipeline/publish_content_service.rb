require "net/http"
require "json"
require "x"

module ContentPipeline
  class PublishContentService
    def initialize(item:)
      @item = item
    end

    def call
      return error("Item has no output destination") if @item.output_destination.nil?
      return error("Item has no AI draft") if @item.ai_draft_body.blank?
      return error("Item is not approved") unless @item.status == "approved"

      destination  = @item.output_destination
      publish_time = @item.published_at || Time.current

      published_url = destination.twitter? ? post_to_twitter : post_to_webhook(destination, publish_time)

      if published_url != false
        @item.update!(status: "published", published_at: publish_time, published_url: published_url.presence)
        Result.new(success: true)
      else
        Result.new(success: false, error: "Publish failed for item #{@item.id}")
      end
    rescue StandardError => e
      Result.new(success: false, error: e.message)
    end

    private

    Result = Struct.new(:success, :error, keyword_init: true) do
      def success? = success
    end

    def post_to_webhook(destination, published_at)
      uri  = URI.parse(destination.api_url)
      http = Net::HTTP.new(uri.host, uri.port)
      if uri.scheme == "https"
        http.use_ssl     = true
        http.verify_mode = Rails.env.development? ? OpenSSL::SSL::VERIFY_NONE : OpenSSL::SSL::VERIFY_PEER
      end

      request      = Net::HTTP::Post.new(uri.path, { "Content-Type" => "application/json", "Authorization" => "Bearer #{destination.api_key_encrypted}" })
      request.body = JSON.generate({
        title:        @item.ai_draft_title,
        body:         @item.ai_draft_body,
        excerpt:      @item.ai_draft_excerpt,
        source_url:   @item.url,
        source_name:  @item.source_name,
        published_at: published_at.iso8601
      })

      response = http.request(request)
      return false unless response.is_a?(Net::HTTPCreated)

      body = JSON.parse(response.body) rescue {}
      body["url"] || body["permalink"] || ""
    end

    def post_to_twitter
      tweet_text = [@item.ai_draft_body, @item.url].compact.join("\n\n")
      config     = ContentPipeline.config
      client     = X::Client.new(
        api_key:             config.twitter_api_key,
        api_key_secret:      config.twitter_api_key_secret,
        access_token:        config.twitter_access_token,
        access_token_secret: config.twitter_access_token_secret
      )
      response = client.post("tweets", { text: tweet_text }.to_json)
      tweet_id = response.dig("data", "id")
      tweet_id ? "https://x.com/i/web/status/#{tweet_id}" : false
    rescue StandardError => e
      Rails.logger.error "[ContentPipeline] Twitter post error: #{e.message}"
      false
    end

    def error(message)
      Result.new(success: false, error: message)
    end
  end
end
