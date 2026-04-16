module ContentPipeline
  class PublishContentJob < ContentPipeline::ApplicationJob
    queue_as :default

    def perform(item_id)
      item = ContentPipeline::Item.find_by(id: item_id)
      return if item.nil?
      return unless item.status == "approved"

      ContentPipeline::PublishContentService.new(item: item).call
    end
  end
end
