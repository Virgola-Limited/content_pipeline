class CreateContentPipelineOutputDestinations < ActiveRecord::Migration[7.1]
  def change
    create_table :content_pipeline_output_destinations do |t|
      t.string :name, null: false
      t.string :api_url, null: false
      t.string :api_key_encrypted
      t.boolean :active, null: false, default: true

      t.timestamps
    end
  end
end
