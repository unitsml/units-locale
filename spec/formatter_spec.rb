# frozen_string_literal: true

require "spec_helper"

RSpec.describe UnitsLocale::Formatter do
  subject(:formatter) { described_class.new(corpus) }

  let(:corpus) { UnitsLocale::Corpus.load(File.expand_path("../conformance", __dir__)) }
  let(:kilometer) { UnitsLocale::Identity.new(unit: "u:meter", prefix: "p:kilo") }
  let(:hour) { UnitsLocale::Identity.new(unit: "u:hour") }

  it "selects the pluralized pattern" do
    expect(formatter.format(kilometer, number: 2, plural_category: "other", locale: "fr"))
      .to eq("2 kilomètres")
    expect(formatter.format(kilometer, number: 21, plural_category: "one", locale: "ru"))
      .to eq("21 километр")
    expect(formatter.format(kilometer, number: 5, plural_category: "many", locale: "ru"))
      .to eq("5 километров")
  end

  it "returns the bare display name for a label" do
    expect(formatter.display_name(kilometer, locale: "en")).to eq("kilometers")
  end

  it "falls back along the locale chain" do
    expect(formatter.format(kilometer, number: 2, plural_category: "other", locale: "fr-CA"))
      .to eq("2 kilomètres")
  end

  it "composes a quotient from the composition rules" do
    expression = UnitsLocale::Expression.new(numerator: [kilometer], denominator: [hour])
    expect(formatter.format_expression(expression, number: 5, locale: "en"))
      .to eq("5 kilometers per hour")
    expect(formatter.format_expression(expression, number: 5, locale: "fr"))
      .to eq("5 kilomètres par heure")
  end

  it "raises an explicit missing-form error when no form exists" do
    expect { formatter.display_name(UnitsLocale::Identity.new(unit: "u:parsec"), locale: "en") }
      .to raise_error(UnitsLocale::MissingForm, /no localized form for u:parsec/)
  end
end
