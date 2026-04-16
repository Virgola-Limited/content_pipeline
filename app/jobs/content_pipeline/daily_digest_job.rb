module ContentPipeline
  class DailyDigestJob < ContentPipeline::ApplicationJob
    queue_as :default

    def perform
      published_items = ContentPipeline::Item
        .published
        .where(published_at: 24.hours.ago..Time.current)
        .order(published_at: :desc)
        .to_a

      pending_count = ContentPipeline::Item.pending.count

      base_url   = ContentPipeline.config.admin_base_url
      review_url = "#{base_url}/admin/content_pipeline_items?q%5Bstatus_eq%5D=pending"

      ContentPipelineMailer.daily_digest(
        published_items: published_items,
        pending_count:   pending_count,
        review_url:      review_url
      ).deliver_later
    end
  end
end
