class CreateContentPipelineItems < ActiveRecord::Migration[7.1]
  def change
    create_table :content_pipeline_items do |t|
      t.string :headline, null: false
      t.string :url
      t.string :source_name
      t.text :raw_content
      t.string :ai_draft_title
      t.text :ai_draft_body
      t.text :ai_draft_excerpt
      t.string :status, null: false, default: "pending"
      t.bigint :input_source_id
      t.bigint :output_destination_id
      t.datetime :published_at

      t.timestamps
    end

    add_foreign_key :content_pipeline_items, :content_pipeline_input_sources, column: :input_source_id
    add_foreign_key :content_pipeline_items, :content_pipeline_output_destinations, column: :output_destination_id

    add_index :content_pipeline_items, :status
    add_index :content_pipeline_items, :input_source_id
  end
end
