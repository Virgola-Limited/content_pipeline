class AddTwitterDestinationSupport < ActiveRecord::Migration[7.2]
  def up
    change_column_null :content_pipeline_output_destinations, :api_url, true
  end

  def down
    change_column_null :content_pipeline_output_destinations, :api_url, false
  end
end
