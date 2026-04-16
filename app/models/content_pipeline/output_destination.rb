module ContentPipeline
  class OutputDestination < ApplicationRecord
    self.table_name = "content_pipeline_output_destinations"

    DESTINATION_TYPES = %w[webhook twitter].freeze

    validates :name, presence: true
    validates :destination_type, inclusion: { in: DESTINATION_TYPES }
    validates :api_url, presence: true, unless: :twitter?

    scope :active,   -> { where(active: true) }
    scope :twitter,  -> { where(destination_type: "twitter") }
    scope :webhooks, -> { where(destination_type: "webhook") }

    def twitter? = destination_type == "twitter"

    def self.ransackable_attributes(auth_object = nil)
      %w[name api_url active site_slug created_at updated_at id]
    end

    def prompt_template_for(item)
      return nil if prompt_template.blank?

      prompt_template
        .gsub("{{headline}}", item.headline.to_s)
        .gsub("{{raw_content}}", item.raw_content.to_s)
        .gsub("{{source_name}}", item.source_name.to_s)
    end

    def self.ransackable_associations(auth_object = nil)
      %w[items]
    end

    has_many :items, class_name: "ContentPipeline::Item", foreign_key: "output_destination_id"
  end
end
