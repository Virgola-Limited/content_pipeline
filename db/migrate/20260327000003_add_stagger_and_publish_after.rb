class AddStaggerAndPublishAfter < ActiveRecord::Migration[7.2]
  def change
    add_column :content_pipeline_output_destinations, :stagger_minutes, :integer
    add_column :content_pipeline_items, :publish_after, :datetime

    # Set stagger on the Twitter destination created in the previous migration
    ContentPipeline::OutputDestination
      .find_by(destination_type: "twitter")
      &.update!(stagger_minutes: 30)
  end
end
