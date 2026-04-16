class AddKeywordFilterToContentPipelineInputSources < ActiveRecord::Migration[7.1]
  def change
    add_column :content_pipeline_input_sources, :keyword_filter, :text
    add_column :content_pipeline_input_sources, :keyword_filter_fields, :string, default: "headline,raw_content"
  end
end
