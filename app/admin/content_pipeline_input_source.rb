ActiveAdmin.register ContentPipeline::InputSource, as: "ContentPipelineInputSource" do
  menu label: "Input Sources", parent: "Content Pipeline"

  filter :name
  filter :source_type, as: :select, collection: ContentPipeline::InputSource::SOURCE_TYPES
  filter :active

  index do
    selectable_column
    id_column
    column :name
    column :feed_url
    column :source_type
    column :active
    column :keyword_filter
    column :created_at
    actions
  end

  permit_params :name, :feed_url, :source_type, :active, :keyword_filter

  form do |f|
    f.inputs do
      f.input :name
      f.input :feed_url
      f.input :source_type, as: :select, collection: ContentPipeline::InputSource::SOURCE_TYPES
      f.input :active
      f.input :keyword_filter,
              as: :text,
              input_html: { rows: 3 },
              hint: "Optional boolean search expression. Supports AND, OR, NOT, parentheses, and quoted phrases. "\
                    "Leave blank to ingest all articles. "\
                    "Example: ('rental properties' OR 'healthy homes') AND NZ"
    end
    f.actions
  end
end
