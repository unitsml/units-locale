# frozen_string_literal: true

require "spec_helper"

RSpec.describe UnitsLocale::Provider do
  subject(:provider) { described_class.new(corpus, plural_category: plural) }

  let(:corpus) { UnitsLocale::Corpus.load(File.expand_path("../conformance", __dir__)) }
  let(:plural) { ->(number, locale, _type) { "#{locale}:#{number}" } }
  let(:kilometer) { UnitsLocale::Identity.new(unit: "u:meter", prefix: "p:kilo") }

  it "supplies the locale chain" do
    expect(provider.locale_chain("fr-CA")).to eq(%w[fr-CA fr])
  end

  it "supplies the forms for an identity, locale and width" do
    forms = provider.localized_unit_forms(kilometer, "fr")
    expect(forms.map(&:value)).to include("{0} kilomètre", "{0} kilomètres")
  end

  it "delegates plural categories to the host source" do
    expect(provider.plural_category(2, "fr")).to eq("fr:2")
  end

  it "raises when no plural source is configured" do
    expect { described_class.new(corpus).plural_category(2, "fr") }
      .to raise_error(NotImplementedError, /no plural-category source/)
  end
end
