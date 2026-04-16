class AddSiteSlugToContentPipelineOutputDestinations < ActiveRecord::Migration[7.1]
  def change
    add_column :content_pipeline_output_destinations, :site_slug, :string
    add_index  :content_pipeline_output_destinations, :site_slug
  end
end
