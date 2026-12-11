# frozen_string_literal: true

module UnitsdbLocale
  # The locale-data provider contract. A provider supplies data only:
  # selection and composition belong to the Formatter. Plural categories
  # come from the host's plural engine (the corpus does not carry rules).
  class Provider
    def initialize(corpus, plural_category: nil)
      @corpus = corpus
      @plural_category = plural_category
    end

    def plural_category(number, locale, type = :cardinal)
      unless @plural_category
        raise NotImplementedError, "no plural-category source configured"
      end

      @plural_category.call(number, locale, type)
    end

    def locale_chain(locale)
      @corpus.chain(locale)
    end

    def localized_unit_forms(identity, locale, width: :long)
      width = width.to_s
      @corpus.forms.select do |form|
        form.identity == identity && form.locale == locale && form.width == width
      end
    end

    def localized_quantity_forms(quantity, locale)
      @corpus.quantity_forms.select do |form|
        form.quantity == quantity && form.locale == locale
      end
    end
  end
end
