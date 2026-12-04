# frozen_string_literal: true

module UnitsLocale
  # Raised when no form exists after the locale chain is exhausted.
  class MissingForm < StandardError
    attr_reader :identity, :locale, :width

    def initialize(identity, locale, width)
      @identity = identity
      @locale = locale
      @width = width
      super("no localized form for #{identity} in #{locale} (#{width})")
    end
  end

  # Selects and composes localized forms. Number rendering is the caller's;
  # this class receives the rendered number and its plural category.
  class Formatter
    def initialize(corpus)
      @corpus = corpus
    end

    def display_name(identity, locale:, width: :long)
      width = width.to_s
      @corpus.chain(locale).each do |candidate|
        form = @corpus.form(identity, locale: candidate, width: width)
        return form.display_name if form&.display_name
      end
      raise MissingForm.new(identity, locale, width)
    end

    def format(identity, number:, plural_category:, locale:, width: :long)
      width = width.to_s
      @corpus.chain(locale).each do |candidate|
        form = @corpus.form(identity, locale: candidate, width: width,
                                     plural_category: plural_category)
        return form.value.sub("{0}", number.to_s) if form&.value
      end
      raise MissingForm.new(identity, locale, width)
    end

    def format_expression(expression, number:, locale:, width: :long)
      width = width.to_s
      rule = @corpus.composition_for(locale)
      raise MissingForm.new(expression, locale, width) unless rule

      separator = rule.product_separator.to_s
      numerator = expression.numerator.map { |i| display_name(i, locale: locale, width: width) }.join(separator)
      denominator = expression.denominator.map { |i| display_name(i, locale: locale, width: width) }.join(separator)
      text = if rule.quotient_order == "numerator_first"
               rule.quotient_pattern.sub("{0}", numerator).sub("{1}", denominator)
             else
               rule.quotient_pattern.sub("{1}", denominator).sub("{0}", numerator)
             end
      number.nil? ? text : "#{number}#{separator}#{text}"
    end
  end
end
