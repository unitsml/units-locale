# frozen_string_literal: true

require "json"

module UnitsdbLocale
  # The frozen conformance corpus: forms, quantity labels, composition
  # rules, locale chains and the replay vectors.
  class Corpus
    attr_reader :schema_version, :corpus_version, :forms, :quantity_forms,
                :composition, :locale_chain, :vectors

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
      @quantity_forms = data.fetch("quantity_forms").map do |form|
        QuantityForm.new(
          quantity: form.fetch("quantity"),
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
          power: rule["power"] || {},
          number_unit_space: rule["number_unit_space"].to_s
        )
      end.to_h { |rule| [rule.locale, rule] }
      @locale_chain = data.fetch("locale_chain")
      @vectors = data["vectors"] || {}
    end

    # `with:` selects a form that carries the field the caller needs
    # (:value or :display_name); a category label and its pattern share
    # the same features, so the lookup must not return the other one.
    def form(identity, locale:, width:, features: {}, with: nil)
      requested = features.transform_keys(&:to_s)
      forms.find do |form|
        form.identity == identity &&
          form.locale == locale &&
          form.width == width &&
          features_match?(form.features, requested) &&
          field_present?(form, with)
      end
    end

    def quantity_form(quantity, locale:, width:)
      quantity_forms.find do |form|
        form.quantity == quantity && form.locale == locale && form.width == width
      end
    end

    def composition_for(locale)
      composition[locale]
    end

    def chain(locale)
      [locale] + Array(locale_chain[locale])
    end

    private

    def field_present?(form, field)
      case field
      when :value then !form.value.nil?
      when :display_name then !form.display_name.nil?
      else true
      end
    end

    # A requested feature must be carried by the form with the same value;
    # a form that leaves it unspecified matches only when nothing is asked.
    def features_match?(form_features, requested)
      requested.all? do |key, value|
        next true if value.nil?

        form_features.key?(key) && form_features[key].to_s == value.to_s
      end
    end
  end
end
