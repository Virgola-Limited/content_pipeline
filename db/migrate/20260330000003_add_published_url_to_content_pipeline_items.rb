class AddPublishedUrlToContentPipelineItems < ActiveRecord::Migration[7.1]
  def change
    add_column :content_pipeline_items, :published_url, :string
  end
end
