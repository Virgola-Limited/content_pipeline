require "rails_helper"

RSpec.describe ContentPipeline::KeywordFilterService do
  def matches(expression, text)
    described_class.new(expression).matches?(text)
  end

  describe "#matches?" do
    context "with a blank/nil expression" do
      it "matches any text when expression is nil" do
        expect(matches(nil, "anything at all")).to be true
      end

      it "matches any text when expression is empty" do
        expect(matches("", "anything at all")).to be true
      end

      it "matches empty text when expression is blank" do
        expect(matches("  ", "")).to be true
      end
    end

    context "with a bare term" do
      it "matches when the term is present (case-insensitive)" do
        expect(matches("NZ", "housing crisis in NZ")).to be true
        expect(matches("NZ", "Housing crisis in nz")).to be true
      end

      it "does not match when the term is absent" do
        expect(matches("NZ", "housing crisis in Australia")).to be false
      end
    end

    context "with a quoted phrase" do
      it "matches a single-quoted phrase" do
        expect(matches("'rental properties'", "new rules for rental properties in Auckland")).to be true
      end

      it "matches a double-quoted phrase" do
        expect(matches('"healthy homes"', "healthy homes standards have been updated")).to be true
      end

      it "does not match when phrase is absent" do
        expect(matches("'rental properties'", "commercial property market rises")).to be false
      end

      it "is case-insensitive" do
        expect(matches("'Healthy Homes'", "healthy homes standards update")).to be true
      end
    end

    context "with OR" do
      it "matches when the left operand matches" do
        expect(matches("'rental properties' OR 'healthy homes'", "rental properties rules tightened")).to be true
      end

      it "matches when the right operand matches" do
        expect(matches("'rental properties' OR 'healthy homes'", "healthy homes audit announced")).to be true
      end

      it "does not match when neither operand matches" do
        expect(matches("'rental properties' OR 'healthy homes'", "commercial real estate boom")).to be false
      end
    end

    context "with AND" do
      it "matches when both operands match" do
        expect(matches("'healthy homes' AND NZ", "healthy homes rules in NZ tightened")).to be true
      end

      it "does not match when only one operand matches" do
        expect(matches("'healthy homes' AND NZ", "healthy homes standards in Australia")).to be false
        expect(matches("'healthy homes' AND NZ", "NZ property market update")).to be false
      end
    end

    context "with NOT" do
      it "matches when the negated term is absent" do
        expect(matches("property AND NOT commercial", "residential property update")).to be true
      end

      it "does not match when the negated term is present" do
        expect(matches("property AND NOT commercial", "commercial property update")).to be false
      end
    end

    context "with parentheses" do
      it "evaluates grouped OR before AND" do
        expr = "('rental properties' OR 'healthy homes') AND NZ"
        expect(matches(expr, "rental properties rules in NZ")).to be true
        expect(matches(expr, "healthy homes audit in NZ")).to be true
        expect(matches(expr, "rental properties rules in Australia")).to be false
        expect(matches(expr, "NZ commercial property boom")).to be false
      end
    end

    context "with complex expressions" do
      it "handles multiple ORs" do
        expr = "landlord OR tenant OR 'rental properties'"
        expect(matches(expr, "landlord obligations updated")).to be true
        expect(matches(expr, "new rules for rental properties")).to be true
        expect(matches(expr, "commercial leasing trends")).to be false
      end

      it "handles NOT within AND" do
        expr = "housing AND NOT commercial"
        expect(matches(expr, "housing shortage in Auckland")).to be true
        expect(matches(expr, "housing and commercial property boom")).to be false
      end

      it "handles deeply nested parens" do
        expr = "(landlord OR (tenant AND NZ)) AND housing"
        expect(matches(expr, "landlord housing rules")).to be true
        expect(matches(expr, "tenant NZ housing rights")).to be true
        expect(matches(expr, "tenant Australia housing rights")).to be false
      end
    end

    context "with malformed expressions" do
      it "handles unmatched opening paren gracefully" do
        expect { matches("(healthy homes", "healthy homes text") }.not_to raise_error
      end

      it "handles trailing operator gracefully" do
        expect { matches("healthy AND", "healthy stuff") }.not_to raise_error
      end

      it "handles empty parens gracefully" do
        expect { matches("() AND NZ", "NZ property") }.not_to raise_error
      end
    end
  end
end
