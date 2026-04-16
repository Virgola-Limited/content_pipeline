class AddDestinationTypeAndAutoApproveToOutputDestinations < ActiveRecord::Migration[7.2]
  def change
    add_column :content_pipeline_output_destinations, :destination_type, :string, default: "webhook", null: false
    add_column :content_pipeline_output_destinations, :auto_approve, :boolean, default: false, null: false
  end
end
