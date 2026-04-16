module ContentPipeline
  class Item < ApplicationRecord
    self.table_name = "content_pipeline_items"

    belongs_to :input_source, class_name: "ContentPipeline::InputSource", optional: true
    belongs_to :output_destination, class_name: "ContentPipeline::OutputDestination", optional: true

    STATUSES = %w[pending approved rejected published].freeze
    validates :headline, presence: true
    validates :status, inclusion: { in: STATUSES }

    scope :pending, -> { where(status: "pending") }
    scope :approved, -> { where(status: "approved") }
    scope :rejected, -> { where(status: "rejected") }
    scope :published, -> { where(status: "published") }

    def self.ransackable_attributes(auth_object = nil)
      %w[headline url source_name status ai_draft_title created_at updated_at id]
    end

    def self.ransackable_associations(auth_object = nil)
      %w[input_source output_destination]
    end

    def self.push(headline:, url: nil, source_name: nil, raw_content: nil)
      create!(headline: headline, url: url, source_name: source_name, raw_content: raw_content, status: "pending")
    end
  end
end
