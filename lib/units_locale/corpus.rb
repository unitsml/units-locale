# frozen_string_literal: true

require "json"

module UnitsLocale
  # The frozen conformance corpus: forms, composition rules and locale chains.
  class Corpus
    attr_reader :schema_version, :corpus_version, :forms, :composition, :locale_chain

    def self.load(dir)
      new(JSON.parse(File.read(File.join(dir, "index.json"))))
    end

    def initialize(data)
      @schema_version = data.fetch("schema_version")
      @corpus_version = data.fetch("corpus_version")
      @forms = data.fetch("forms").map do |form|
        Form.new(
          identity: Identity.from_h(form.fetch("identity")),
          locale: form.fetch("locale"),
          width: form.fetch("width"),
          features: form["features"] || {},
          value: form["value"],
          display_name: form["display_name"],
          status: form.fetch("status"),
          source: form.fetch("source")
        )
      end
      @composition = data.fetch("composition").map do |rule|
        Composition.new(
          locale: rule.fetch("locale"),
          product_separator: rule.dig("product", "separator"),
          quotient_pattern: rule.dig("quotient", "pattern"),
          quotient_order: rule.dig("quotient", "order"),
          power: rule["power"] || {}
        )
      end.to_h { |rule| [rule.locale, rule] }
      @locale_chain = data.fetch("locale_chain")
    end

    def form(identity, locale:, width:, plural_category: nil)
      forms.find do |form|
        form.identity == identity &&
          form.locale == locale &&
          form.width == width &&
          (plural_category.nil? || form.features["plural_category"].nil? ||
           form.features["plural_category"] == plural_category)
      end
    end

    def composition_for(locale)
      composition[locale]
    end

    def chain(locale)
      [locale] + Array(locale_chain[locale])
    end
  end
end
