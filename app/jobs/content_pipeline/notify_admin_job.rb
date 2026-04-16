module ContentPipeline
  class NotifyAdminJob < ContentPipeline::ApplicationJob
    queue_as :default

    def perform(new_count:)
      return if new_count.zero?

      base_url   = ContentPipeline.config.admin_base_url
      review_url = "#{base_url}/admin/content_pipeline_items"

      ContentPipelineMailer.new_items_digest(new_count: new_count, review_url: review_url).deliver_later
    end
  end
end
