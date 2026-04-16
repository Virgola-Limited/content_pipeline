module ContentPipeline
  class InputSource < ApplicationRecord
    self.table_name = "content_pipeline_input_sources"

    SOURCE_TYPES = %w[rss webhook internal].freeze

    validates :name, presence: true
    validates :source_type, inclusion: { in: SOURCE_TYPES }
    validates :feed_url, presence: true, unless: -> { source_type == "internal" }

    scope :active, -> { where(active: true) }
    scope :rss, -> { where(source_type: "rss") }

    def self.ransackable_attributes(auth_object = nil)
      %w[name feed_url source_type active keyword_filter created_at updated_at id]
    end

    def self.ransackable_associations(auth_object = nil)
      %w[items]
    end

    has_many :items, class_name: "ContentPipeline::Item", foreign_key: "input_source_id"
  end
end
