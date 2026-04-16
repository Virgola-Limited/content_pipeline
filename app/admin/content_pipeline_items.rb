ActiveAdmin.register ContentPipeline::Item, as: "ContentPipelineItem" do
  menu label: "Content Items", parent: "Content Pipeline"

  batch_action :approve do |ids|
    batch_action_collection.where(id: ids).update_all(status: "approved")
    redirect_to collection_path, notice: "#{ids.count} item(s) approved."
  end

  batch_action :reject, confirm: "Reject selected items?" do |ids|
    batch_action_collection.where(id: ids).update_all(status: "rejected")
    redirect_to collection_path, notice: "#{ids.count} item(s) rejected."
  end

  filter :headline
  filter :status, as: :select, collection: ContentPipeline::Item::STATUSES
  filter :source_name
  filter :created_at

  scope "Pending", :pending, default: true
  scope "Approved", :approved
  scope "Rejected", :rejected
  scope "Published", :published

  index download_links: false do
    selectable_column
    column(:headline) do |item|
      link_to truncate(item.headline.to_s, length: 70), admin_content_pipeline_item_path(item)
    end
    column("Content") do |item|
      if item.raw_content.present?
        content_tag :span, truncate(item.raw_content, length: 80),
                    title: item.raw_content, style: "cursor: help;"
      end
    end
    column("Destination") do |item|
      destinations = ContentPipeline::OutputDestination.all
      select_tag "destination_#{item.id}",
                 options_from_collection_for_select(destinations, :id, :name, item.output_destination_id),
                 include_blank: "— none —",
                 style: "font-size: 0.85em",
                 onchange: "window.location.href='#{set_destination_admin_content_pipeline_item_path(item)}?output_destination_id=' + this.value"
    end
    if params[:scope] == "published"
      column("Published") do |item|
        link_to "View", item.published_url, target: "_blank", rel: "noopener" if item.published_url.present?
      end
    else
      column("AI Draft") do |item|
        if item.output_destination_id.nil?
          content_tag :span, "Set destination first", style: "color: #999; font-size: 0.85em;"
        elsif item.ai_draft_title.present?
          content_tag :span, truncate(item.ai_draft_title.to_s, length: 60),
                      title: item.ai_draft_title, style: "cursor: help;"
        else
          link_to "Generate", transform_admin_content_pipeline_item_path(item), method: :put
        end
      end
    end
    column("Publish after") { |item| item.publish_after&.strftime("%d %b %H:%M") }
    column(:created_at) { |item| item.created_at.strftime("%d %b %H:%M") }
    column("Actions") do |item|
      links = [ link_to("View", admin_content_pipeline_item_path(item)) ]
      if item.status == "pending"
        links << link_to("Approve", approve_admin_content_pipeline_item_path(item), method: :put)
        links << link_to("Reject", reject_admin_content_pipeline_item_path(item), method: :put,
                         data: { confirm: "Reject this item?" })
      end
      safe_join(links, " · ")
    end
  end

  show do
    attributes_table do
      row :headline
      row :status
      row :output_destination
      row(:published_url) { |item| link_to item.published_url, item.published_url, target: "_blank", rel: "noopener" if item.published_url.present? }
      row :url
      row :source_name
      row :input_source
      row :published_at
      row :created_at
    end

    if resource.raw_content.present?
      panel "Raw Content" do
        div do
          simple_format resource.raw_content
        end
      end
    end

    if resource.ai_draft_body.present?
      panel "AI Draft" do
        attributes_table_for resource do
          row :ai_draft_title
          row :ai_draft_excerpt
        end
        div do
          simple_format resource.ai_draft_body
        end
      end
    end
  end

  permit_params :headline, :url, :source_name, :status, :raw_content,
                :ai_draft_title, :ai_draft_excerpt, :ai_draft_body,
                :output_destination_id, :published_at, :published_url

  form do |f|
    f.inputs "Item" do
      f.input :headline
      f.input :url
      f.input :source_name
      f.input :status, as: :select, collection: ContentPipeline::Item::STATUSES
      f.input :raw_content, as: :text, input_html: { rows: 8 }
      f.input :ai_draft_title
      f.input :ai_draft_excerpt, as: :text, input_html: { rows: 3 }
      f.input :ai_draft_body, as: :text, input_html: { rows: 15 }
      f.input :output_destination
      f.input :published_at, as: :datetime_picker
    end
    f.actions
  end

  action_item :retry_publish, only: :show, if: -> { resource.status == "approved" && resource.output_destination.present? } do
    link_to "Retry Publish", publish_admin_content_pipeline_item_path(resource), method: :put, data: { confirm: "Retry publishing to #{resource.output_destination.name}?" }
  end

  action_item :transform, only: :show, if: -> { resource.ai_draft_title.blank? } do
    link_to "Generate AI Draft", transform_admin_content_pipeline_item_path(resource), method: :put
  end

  action_item :approve, only: :show, if: -> { resource.status == "pending" } do
    link_to "Approve", approve_admin_content_pipeline_item_path(resource), method: :put
  end

  action_item :reject, only: :show, if: -> { resource.status == "pending" } do
    link_to "Reject", reject_admin_content_pipeline_item_path(resource), method: :put, data: { confirm: "Reject this item?" }
  end

  member_action :set_destination, method: :get do
    resource.update!(output_destination_id: params[:output_destination_id].presence)
    redirect_to admin_content_pipeline_items_path, notice: "Destination updated."
  end

  member_action :publish, method: :put do
    result = ContentPipeline::PublishContentService.new(item: resource).call
    if result.success?
      redirect_to admin_content_pipeline_item_path(resource), notice: "Published successfully."
    else
      redirect_to admin_content_pipeline_item_path(resource), alert: "Publish failed: #{result.error}"
    end
  end

  member_action :transform, method: :put do
    ContentPipeline::TransformContentService.new(item: resource).call
    resource.reload
    if resource.ai_draft_body.present?
      redirect_to admin_content_pipeline_item_path(resource), notice: "AI draft generated."
    else
      redirect_to admin_content_pipeline_item_path(resource), alert: "AI draft failed — check logs."
    end
  end

  member_action :approve, method: :put do
    resource.update!(status: "approved")
    missing = []
    missing << "destination" if resource.output_destination.blank?
    missing << "AI draft"    if resource.ai_draft_body.blank?
    if missing.empty?
      ContentPipeline::PublishContentJob.perform_later(resource.id)
      redirect_to admin_content_pipeline_item_path(resource), notice: "Approved — publishing now."
    else
      redirect_to admin_content_pipeline_item_path(resource), alert: "Approved but not published — missing: #{missing.join(', ')}."
    end
  end

  member_action :reject, method: :put do
    resource.update!(status: "rejected")
    redirect_to admin_content_pipeline_item_path(resource), notice: "Item rejected."
  end
end
