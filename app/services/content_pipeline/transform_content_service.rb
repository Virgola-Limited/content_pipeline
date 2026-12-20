require "anthropic"

module ContentPipeline
  class TransformContentService
    BLOG_SYSTEM_PROMPT = <<~PROMPT.freeze
      You are a content writer. Transform the source content into a blog post using
      the instructions provided. You MUST respond with valid JSON only — no preamble,
      no markdown fences, no explanation outside the JSON object.

      Required keys:
        "title"   — the post title (string)
        "body"    — the full post body as HTML (use <h2>, <p>, <strong>, <ul>, <li> etc. No <html>, <head> or <body> tags)
        "excerpt" — a plain-text summary, maximum 160 characters (string)
    PROMPT

    TWEET_SYSTEM_PROMPT = <<~PROMPT.freeze
      You write tweets for a financial data site. Audience: Australian savers deciding where to park their money.
      Style: punchy, factual, varied — rotate between statements, questions, and hot takes.
      Rules: max 255 characters, no hashtags, no URL (appended separately).
      You MUST respond with valid JSON only: {"tweet_text": "your tweet here"}
    PROMPT

    def initialize(item:, output_destination: nil)
      @item = item
      @destination = output_destination || @item.output_destination
    end

    def call
      return if @item.ai_draft_body.present?
      return if @destination.nil?

      prompt = @destination.prompt_template_for(@item)
      return if prompt.blank?

      response = client.messages.create(
        model: "claude-sonnet-4-5-20250929",
        max_tokens: @destination.twitter? ? 120 : 4096,
        system: @destination.twitter? ? TWEET_SYSTEM_PROMPT : BLOG_SYSTEM_PROMPT,
        messages: [{ role: "user", content: prompt }]
      )

      text   = response.content.first.text.gsub(/\A```(?:json)?\n?/, "").gsub(/\n?```\z/, "").strip
      parsed = JSON.parse(text)

      if @destination.twitter?
        @item.update!(ai_draft_body: parsed["tweet_text"])
      else
        @item.update!(
          ai_draft_title:   parsed["title"],
          ai_draft_body:    parsed["body"],
          ai_draft_excerpt: parsed["excerpt"]
        )
      end
    rescue JSON::ParserError => e
      Rails.logger.error("[ContentPipeline] JSON parse error for item #{@item.id}: #{e.message}")
      nil
    rescue => e
      Rails.logger.error("[ContentPipeline] Transform failed for item #{@item.id}: #{e.message}")
      nil
    end

    private

    def client
      @client ||= Anthropic::Client.new(
        api_key: ContentPipeline.config.anthropic_api_key
      )
    end
  end
end
