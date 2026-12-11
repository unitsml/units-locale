# frozen_string_literal: true

require "spec_helper"

RSpec.describe UnitsdbLocale::Provider do
  subject(:provider) { described_class.new(corpus, plural_category: plural) }

  let(:corpus) { UnitsdbLocale::Corpus.load(File.expand_path("../conformance", __dir__)) }
  let(:plural) { ->(number, locale, _type) { "#{locale}:#{number}" } }
  let(:kilometer) { UnitsdbLocale::Identity.new(unit: "u:meter", prefix: "p:kilo") }

  it "supplies the locale chain" do
    expect(provider.locale_chain("fr-CA")).to eq(%w[fr-CA fr])
  end

  it "supplies the forms for an identity, locale and width" do
    forms = provider.localized_unit_forms(kilometer, "fr")
    expect(forms.map(&:value).compact).to include("{0} kilomètre", "{0} kilomètres")
  end

  it "supplies the quantity forms for a quantity and locale" do
    forms = provider.localized_quantity_forms("q:length", "fr")
    expect(forms.map(&:display_name)).to eq(["longueur"])
  end

  it "returns no quantity forms for an unknown quantity" do
    expect(provider.localized_quantity_forms("q:luminosity", "en")).to be_empty
  end

  it "delegates plural categories to the host source" do
    expect(provider.plural_category(2, "fr")).to eq("fr:2")
  end

  it "raises when no plural source is configured" do
    expect { described_class.new(corpus).plural_category(2, "fr") }
      .to raise_error(NotImplementedError, /no plural-category source/)
  end
end
