# frozen_string_literal: true

module UnitsLocale
  # A localized form bound to an identity, locale and width.
  Form = Struct.new(
    :identity, :locale, :width, :features, :value, :display_name, :status, :source,
    keyword_init: true
  )

  # A locale's composition rules.
  Composition = Struct.new(
    :locale, :product_separator, :quotient_pattern, :quotient_order, :power,
    keyword_init: true
  )
end
