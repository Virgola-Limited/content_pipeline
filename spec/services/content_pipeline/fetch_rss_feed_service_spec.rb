require "rails_helper"

RSpec.describe ContentPipeline::FetchRssFeedService do
  subject(:service) { described_class.new(input_source: input_source) }

  let(:input_source) { instance_double("InputSource", feed_url: "https://example.com/feed.rss") }

  # Minimal valid RSS 2.0 body
  let(:rss_body) do
    <<~XML
      <?xml version="1.0" encoding="UTF-8"?>
      <rss version="2.0">
        <channel>
          <title>Test Feed</title>
          <item>
            <title>Rate cuts incoming</title>
            <link>https://example.com/article-1</link>
            <description>Banks are cutting rates across the board.</description>
          </item>
          <item>
            <title>Second article</title>
            <link>https://example.com/article-2</link>
          </item>
        </channel>
      </rss>
    XML
  end

  # Minimal valid Atom body
  let(:atom_body) do
    <<~XML
      <?xml version="1.0" encoding="UTF-8"?>
      <feed xmlns="http://www.w3.org/2005/Atom">
        <title>Atom Feed</title>
        <entry>
          <title type="text">Atom entry title</title>
          <link href="https://example.com/atom-entry"/>
          <content type="html">Full entry content here.</content>
          <summary>Entry summary.</summary>
        </entry>
      </feed>
    XML
  end

  def stub_http_success(body)
    response = instance_double(Net::HTTPOK, body: body)
    allow(response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
    allow(response).to receive(:is_a?).with(Net::HTTPRedirection).and_return(false)
    http = instance_double(Net::HTTP)
    allow(http).to receive(:request).and_return(response)
    allow(Net::HTTP).to receive(:start).and_yield(http).and_return(response)
    response
  end

  def stub_http_redirect(from:, to:)
    redirect_response = instance_double(Net::HTTPMovedPermanently, body: nil)
    allow(redirect_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(false)
    allow(redirect_response).to receive(:is_a?).with(Net::HTTPRedirection).and_return(true)
    allow(redirect_response).to receive(:[]).with("location").and_return(to)

    final_response = instance_double(Net::HTTPOK, body: rss_body)
    allow(final_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
    allow(final_response).to receive(:is_a?).with(Net::HTTPRedirection).and_return(false)

    http = instance_double(Net::HTTP)
    call_count = 0
    allow(http).to receive(:request) do
      call_count += 1
      call_count == 1 ? redirect_response : final_response
    end

    allow(Net::HTTP).to receive(:start).and_yield(http).and_return(final_response)
  end

  def stub_http_error(exception)
    allow(Net::HTTP).to receive(:start).and_raise(exception)
  end

  describe "#call" do
    context "with a valid RSS feed" do
      before { stub_http_success(rss_body) }

      it "returns an array of articles" do
        result = service.call
        expect(result).to be_an(Array)
        expect(result.size).to eq(2)
      end

      it "maps headline from item title" do
        expect(service.call.first[:headline]).to eq("Rate cuts incoming")
      end

      it "maps url from item link" do
        expect(service.call.first[:url]).to eq("https://example.com/article-1")
      end

      it "maps raw_content from item description" do
        expect(service.call.first[:raw_content]).to eq("Banks are cutting rates across the board.")
      end
    end

    context "with a valid Atom feed" do
      before { stub_http_success(atom_body) }

      it "returns one article" do
        expect(service.call.size).to eq(1)
      end

      it "extracts the entry title content" do
        expect(service.call.first[:headline]).to eq("Atom entry title")
      end

      it "extracts the entry content" do
        expect(service.call.first[:raw_content]).to eq("Full entry content here.")
      end
    end

    context "when the HTTP request fails" do
      before do
        stub_http_error(StandardError.new("connection refused"))
        allow(Sentry).to receive(:capture_exception)
      end

      it "returns an empty array" do
        expect(service.call).to eq([])
      end

      it "reports the error to Sentry" do
        service.call
        expect(Sentry).to have_received(:capture_exception).with(
          an_instance_of(StandardError),
          hint: { message: "FetchRssFeedService failed for https://example.com/feed.rss" }
        )
      end
    end

    context "when RSS::Parser raises an error" do
      before do
        stub_http_success(rss_body)
        allow(RSS::Parser).to receive(:parse).and_raise(RSS::Error, "parse failure")
        allow(Sentry).to receive(:capture_exception)
      end

      it "returns an empty array" do
        expect(service.call).to eq([])
      end

      it "reports the parse error to Sentry" do
        service.call
        expect(Sentry).to have_received(:capture_exception).with(
          an_instance_of(RSS::Error),
          hint: { message: "FetchRssFeedService failed to parse RSS for https://example.com/feed.rss" }
        )
      end
    end

    context "when the feed body is unrecognised XML (parser returns nil)" do
      before { stub_http_success("<unknown>not rss</unknown>") }

      it "returns an empty array without raising" do
        expect(service.call).to eq([])
      end
    end
  end

  describe "redirect following" do
    it "follows a single redirect and returns articles" do
      stub_http_redirect(from: "https://example.com/feed.rss", to: "https://example.com/new-feed.rss")
      result = service.call
      expect(result).not_to be_empty
    end

    it "raises when redirect limit is exceeded" do
      response = instance_double(Net::HTTPMovedPermanently, body: nil)
      allow(response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(false)
      allow(response).to receive(:is_a?).with(Net::HTTPRedirection).and_return(true)
      allow(response).to receive(:[]).with("location").and_return("https://example.com/feed.rss")
      http = instance_double(Net::HTTP)
      allow(http).to receive(:request).and_return(response)
      allow(Net::HTTP).to receive(:start).and_yield(http).and_return(response)
      allow(Sentry).to receive(:capture_exception)

      # Should be captured by Sentry and return []
      expect(service.call).to eq([])
      expect(Sentry).to have_received(:capture_exception).with(
        an_instance_of(RuntimeError),
        anything
      )
    end
  end
end
