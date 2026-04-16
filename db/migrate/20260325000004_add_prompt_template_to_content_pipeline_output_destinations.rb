class AddPromptTemplateToContentPipelineOutputDestinations < ActiveRecord::Migration[7.2]
  def change
    add_column :content_pipeline_output_destinations, :prompt_template, :text
  end
end
