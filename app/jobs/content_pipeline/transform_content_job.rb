module ContentPipeline
  class TransformContentJob < ContentPipeline::ApplicationJob
    queue_as :default

    def perform(item_id)
      item = ContentPipeline::Item.find_by(id: item_id)
      return if item.nil?

      ContentPipeline::TransformContentService.new(item: item).call
      item.reload

      return unless item.output_destination&.auto_approve && item.ai_draft_body.present?

      publish_at = next_publish_time(item.output_destination)
      item.update!(status: "approved", publish_after: publish_at)
      ContentPipeline::PublishContentJob.set(wait_until: publish_at).perform_later(item.id)
    end

    private

    def next_publish_time(destination)
      return Time.current unless destination.stagger_minutes.present?

      last_queued = ContentPipeline::Item
        .where(output_destination: destination, status: %w[pending approved])
        .where.not(publish_after: nil)
        .maximum(:publish_after)

      candidate = last_queued ? last_queued + destination.stagger_minutes.minutes : Time.current
      [candidate, Time.current].max
    end
  end
end
