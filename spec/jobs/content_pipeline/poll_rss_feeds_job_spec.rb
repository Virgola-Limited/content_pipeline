require "rails_helper"

RSpec.describe ContentPipeline::PollRssFeedsJob do
  subject(:job) { described_class.new }

  # --- helpers ---

  def build_source(name:, keyword_filter: nil)
    double("ContentPipeline::InputSource", name: name, keyword_filter: keyword_filter)
  end

  def build_entry(headline:, raw_content: nil, url: "https://example.com/#{headline.downcase.gsub(/\s+/, '-')}")
    { headline: headline, url: url, raw_content: raw_content }
  end

  def stub_sources(*sources)
    scope = double("ActiveRecord::Relation")
    allow(ContentPipeline::InputSource).to receive(:active).and_return(scope)
    allow(scope).to receive(:rss).and_return(sources)
  end

  def stub_feed(source, entries)
    service = instance_double(ContentPipeline::FetchRssFeedService, call: entries)
    allow(ContentPipeline::FetchRssFeedService).to receive(:new).with(input_source: source).and_return(service)
  end

  before do
    allow(ContentPipeline::NotifyAdminJob).to receive(:perform_later)
    allow(ContentPipeline::Item).to receive(:create!)
    allow(ContentPipeline::Item).to receive(:exists?).and_return(false)
  end

  # --- no filter ---

  context "when a source has no keyword filter" do
    let(:source) { build_source(name: "RNZ", keyword_filter: nil) }

    before do
      stub_sources(source)
      stub_feed(source, [
        build_entry(headline: "Commercial property boom", url: "https://example.com/1"),
        build_entry(headline: "Residential housing update", url: "https://example.com/2")
      ])
    end

    it "ingests every entry" do
      job.perform
      expect(ContentPipeline::Item).to have_received(:create!).twice
    end

    it "notifies admin with the full count" do
      job.perform
      expect(ContentPipeline::NotifyAdminJob).to have_received(:perform_later).with(new_count: 2)
    end
  end

  context "when a source has a blank keyword filter" do
    let(:source) { build_source(name: "RNZ", keyword_filter: "") }

    it "ingests every entry" do
      stub_sources(source)
      stub_feed(source, [
        build_entry(headline: "Anything", url: "https://example.com/1")
      ])

      job.perform

      expect(ContentPipeline::Item).to have_received(:create!).once
    end
  end

  # --- keyword filter ---

  context "when a source has a keyword filter" do
    let(:source) { build_source(name: "RNZ", keyword_filter: "'healthy homes' OR 'rental properties'") }

    it "ingests entries whose headline matches the filter" do
      stub_sources(source)
      stub_feed(source, [
        build_entry(headline: "Calls for healthy homes standards", url: "https://example.com/1"),
        build_entry(headline: "Commercial property boom",          url: "https://example.com/2")
      ])

      job.perform

      expect(ContentPipeline::Item).to have_received(:create!).once.with(
        hash_including(headline: "Calls for healthy homes standards")
      )
    end

    it "ingests entries whose raw_content matches the filter (not just headline)" do
      stub_sources(source)
      stub_feed(source, [
        build_entry(
          headline:    "New property rules announced",
          raw_content: "The healthy homes standard requires landlords to insulate...",
          url:         "https://example.com/1"
        )
      ])

      job.perform

      expect(ContentPipeline::Item).to have_received(:create!).once
    end

    it "skips entries that do not match the filter" do
      stub_sources(source)
      stub_feed(source, [
        build_entry(headline: "Sports results", url: "https://example.com/1")
      ])

      job.perform

      expect(ContentPipeline::Item).not_to have_received(:create!)
    end

    it "only counts filtered-in articles in the admin notification" do
      stub_sources(source)
      stub_feed(source, [
        build_entry(headline: "Healthy homes audit NZ", url: "https://example.com/1"),
        build_entry(headline: "Commercial real estate",  url: "https://example.com/2")
      ])

      job.perform

      expect(ContentPipeline::NotifyAdminJob).to have_received(:perform_later).with(new_count: 1)
    end
  end

  context "with a compound AND/OR filter" do
    let(:source) { build_source(name: "RNZ", keyword_filter: "('rental properties' OR 'healthy homes') AND NZ") }

    before do
      stub_sources(source)
      stub_feed(source, [
        build_entry(headline: "NZ healthy homes audit",          url: "https://example.com/1"),  # matches
        build_entry(headline: "Australia healthy homes audit",   url: "https://example.com/2"),  # wrong country
        build_entry(headline: "Commercial property in NZ",       url: "https://example.com/3"),  # missing phrase
        build_entry(headline: "NZ rental properties rules",      url: "https://example.com/4"),  # matches
      ])
    end

    it "ingests only entries satisfying both sides of the AND" do
      job.perform

      expect(ContentPipeline::Item).to have_received(:create!).twice
      expect(ContentPipeline::Item).to have_received(:create!).with(hash_including(headline: "NZ healthy homes audit"))
      expect(ContentPipeline::Item).to have_received(:create!).with(hash_including(headline: "NZ rental properties rules"))
    end
  end

  # --- deduplication still applies ---

  context "deduplication" do
    let(:source) { build_source(name: "RNZ", keyword_filter: "'healthy homes'") }

    it "skips a duplicate URL even when the filter would match" do
      entry = build_entry(headline: "Healthy homes update NZ", url: "https://example.com/existing")
      stub_sources(source)
      stub_feed(source, [entry])
      allow(ContentPipeline::Item).to receive(:exists?).with(url: "https://example.com/existing").and_return(true)

      job.perform

      expect(ContentPipeline::Item).not_to have_received(:create!)
    end

    it "ingests an entry with a new URL when the filter matches" do
      entry = build_entry(headline: "Healthy homes update NZ", url: "https://example.com/new")
      stub_sources(source)
      stub_feed(source, [entry])
      allow(ContentPipeline::Item).to receive(:exists?).with(url: "https://example.com/new").and_return(false)

      job.perform

      expect(ContentPipeline::Item).to have_received(:create!).once
    end
  end

  # --- multiple sources with independent filters ---

  context "with multiple sources each having their own filter" do
    it "applies each source's filter independently and sums the total count" do
      source_a = build_source(name: "RNZ",   keyword_filter: "'healthy homes'")
      source_b = build_source(name: "Stuff", keyword_filter: nil)

      stub_sources(source_a, source_b)

      stub_feed(source_a, [
        build_entry(headline: "Healthy homes audit",    url: "https://rnz.co.nz/1"),  # passes filter
        build_entry(headline: "Sports results",          url: "https://rnz.co.nz/2"),  # blocked by filter
      ])
      stub_feed(source_b, [
        build_entry(headline: "Anything at all",         url: "https://stuff.co.nz/1"), # no filter, passes
      ])

      job.perform

      expect(ContentPipeline::Item).to have_received(:create!).twice
      expect(ContentPipeline::NotifyAdminJob).to have_received(:perform_later).with(new_count: 2)
    end
  end
end
