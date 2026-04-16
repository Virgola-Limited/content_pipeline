class CreateContentPipelineInputSources < ActiveRecord::Migration[7.1]
  def change
    create_table :content_pipeline_input_sources do |t|
      t.string :name, null: false
      t.string :feed_url
      t.string :source_type, null: false, default: "rss"
      t.boolean :active, null: false, default: true

      t.timestamps
    end
  end
end
