# frozen_string_literal: true

require "spec_helper"

RSpec.describe UnitsdbLocale::Formatter do
  subject(:formatter) { described_class.new(corpus) }

  let(:corpus) { UnitsdbLocale::Corpus.load(File.expand_path("../conformance", __dir__)) }

  def identity(hash)
    UnitsdbLocale::Identity.from_h(hash)
  end

  it "replays every format vector" do
    corpus.vectors.fetch("format").each do |vector|
      actual = formatter.format(
        identity(vector["identity"]),
        number: vector["number"],
        plural_category: vector["plural_category"],
        locale: vector["locale"],
        width: vector["width"]
      )
      expect(actual).to eq(vector["expected"]), vector.inspect
    end
  end

  it "replays every display-name vector" do
    corpus.vectors.fetch("display_name").each do |vector|
      actual = formatter.display_name(
        identity(vector["identity"]),
        locale: vector["locale"],
        width: vector["width"],
        features: vector["features"] || {},
        symbol: vector["symbol"]
      )
      expect(actual).to eq(vector["expected"]), vector.inspect
    end
  end

  it "replays every quantity-name vector" do
    corpus.vectors.fetch("quantity_name").each do |vector|
      actual = formatter.quantity_name(
        vector["quantity"], locale: vector["locale"], width: vector.fetch("width", "long")
      )
      expect(actual).to eq(vector["expected"]), vector.inspect
    end
  end

  it "replays every composition vector" do
    corpus.vectors.fetch("composition").each do |vector|
      actual = formatter.format_expression(
        UnitsdbLocale::Expression.from_h(vector["expression"]),
        number: vector["number"],
        locale: vector["locale"],
        width: vector["width"]
      )
      expect(actual).to eq(vector["expected"]), vector.inspect
    end
  end

  it "replays every fallback vector" do
    corpus.vectors.fetch("fallback").each do |vector|
      actual = formatter.format(
        identity(vector["identity"]),
        number: vector["number"],
        plural_category: vector["plural_category"],
        locale: vector["locale"],
        width: vector["width"],
        symbol: vector["symbol"]
      )
      expect(actual).to eq(vector["expected"]), vector.inspect
    end
  end

  it "raises MissingForm for every missing vector" do
    corpus.vectors.fetch("missing").each do |vector|
      call = lambda do
        case vector["operation"]
        when "display_name"
          formatter.display_name(identity(vector["identity"]), locale: vector["locale"],
                                                             width: vector.fetch("width", "long"))
        when "format"
          formatter.format(identity(vector["identity"]), number: vector["number"],
                                                        plural_category: vector["plural_category"],
                                                        locale: vector["locale"],
                                                        width: vector.fetch("width", "long"))
        when "quantity_name"
          formatter.quantity_name(vector["quantity"], locale: vector["locale"],
                                                    width: vector.fetch("width", "long"))
        end
      end
      expect(call).to raise_error(UnitsdbLocale::MissingForm), vector.inspect
    end
  end

  it "matches wildcard features and reports the missing subject" do
    kilometer = UnitsdbLocale::Identity.new(unit: "u:meter", prefix: "p:kilo")
    expect(formatter.display_name(kilometer, locale: "en")).to eq("kilometers")
    expect { formatter.display_name(UnitsdbLocale::Identity.new(unit: "u:parsec"), locale: "en") }
      .to raise_error(UnitsdbLocale::MissingForm, /no localized form for u:parsec/)
  end
end
