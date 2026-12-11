# frozen_string_literal: true

module UnitsdbLocale
  # Raised when no form exists after the locale chain and symbol fallback
  # are exhausted.
  class MissingForm < StandardError
    attr_reader :identity, :locale, :width

    def initialize(subject, locale, width)
      @identity = subject
      @locale = locale
      @width = width
      super("no localized form for #{subject} in #{locale} (#{width})")
    end
  end

  # Selects and composes localized forms. Number rendering is the caller's;
  # this class receives the rendered number and its plural category.
  class Formatter
    def initialize(corpus)
      @corpus = corpus
    end

    # The bare label for an identity. Falls back along the locale chain,
    # composes powers from the base label, then falls back to the symbol.
    # A feature-specific lookup (for example the singular label used by
    # denominators) is tried before the unspecified label.
    def display_name(identity, locale:, width: :long, features: {}, symbol: nil)
      width = width.to_s
      [features, {}].each do |requested|
        @corpus.chain(locale).each do |candidate|
          form = @corpus.form(identity, locale: candidate, width: width,
                                       features: requested, with: :display_name)
          return form.display_name if form&.display_name
        end
      end

      if identity.power != 1
        base_name = begin
          display_name(
            Identity.new(unit: identity.unit, prefix: identity.prefix),
            locale: locale, width: width, features: features
          )
        rescue MissingForm
          nil
        end
        return power_name(base_name, identity.power, locale) if base_name
      end

      return symbol if symbol

      raise MissingForm.new(identity, locale, width)
    end

    # The number pattern for an identity. `features` selects case, gender or
    # definiteness variants when the corpus carries them.
    def format(identity, number:, plural_category:, locale:, width: :long, features: {},
               symbol: nil)
      width = width.to_s
      requested = { plural_category: plural_category }.merge(features)
      @corpus.chain(locale).each do |candidate|
        form = @corpus.form(identity, locale: candidate, width: width,
                                    features: requested, with: :value)
        return substitute(form.value, number.to_s, locale) if form&.value
      end

      return "#{number}#{number_space(locale)}#{symbol}" if symbol

      raise MissingForm.new(identity, locale, width)
    end

    # The bare label for a quantity, with the same locale-chain fallback.
    def quantity_name(quantity, locale:, width: :long)
      width = width.to_s
      @corpus.chain(locale).each do |candidate|
        form = @corpus.quantity_form(quantity, locale: candidate, width: width)
        return form.display_name || form.value if form
      end

      raise MissingForm.new(quantity, locale, width)
    end

    # Composes a quotient from per-term labels. `symbols` keyed by identity
    # provide a last-resort label for terms with no localized form.
    def format_expression(expression, number: nil, locale:, width: :long, symbols: {})
      width = width.to_s
      rule = composition_rule(locale)
      raise MissingForm.new(expression, locale, width) unless rule

      separator = rule.product_separator.to_s
      numerator = expression.numerator.map do |identity|
        display_name(identity, locale: locale, width: width, symbol: symbols[identity.key])
      end.join(separator)
      denominator = expression.denominator.map do |identity|
        display_name(identity, locale: locale, width: width,
                                features: { plural_category: "one" },
                                symbol: symbols[identity.key])
      end.join(separator)

      text = if rule.quotient_order == "numerator_first"
               rule.quotient_pattern.sub("{0}", numerator).sub("{1}", denominator)
             else
               rule.quotient_pattern.sub("{1}", denominator).sub("{0}", numerator)
             end

      number.nil? ? text : "#{number}#{rule.number_unit_space}#{text}"
    end

    private

    def substitute(value, number, locale)
      return value.sub("{0}", number) if value.include?("{0}")

      "#{number}#{number_space(locale)}#{value}"
    end

    def power_name(base, power, locale)
      pattern = composition_rule(locale)&.power&.fetch(power.to_s, nil) ||
                composition_rule(locale)&.power&.fetch("n", nil) || "{0}^{1}"
      pattern.sub("{0}", base).sub("{1}", power.to_s)
    end

    def number_space(locale)
      composition_rule(locale)&.number_unit_space || " "
    end

    def composition_rule(locale)
      @corpus.chain(locale).each do |candidate|
        rule = @corpus.composition_for(candidate)
        return rule if rule
      end
      nil
    end
  end
end
