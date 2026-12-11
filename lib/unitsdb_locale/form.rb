# frozen_string_literal: true

module UnitsdbLocale
  # A localized form bound to an identity, locale and width.
  Form = Struct.new(
    :identity, :locale, :width, :features, :value, :display_name, :status, :source,
    keyword_init: true
  )

  # A localized quantity label (a bare display name; patterns are optional).
  QuantityForm = Struct.new(
    :quantity, :locale, :width, :features, :value, :display_name, :status, :source,
    keyword_init: true
  )

  # A locale's composition rules.
  Composition = Struct.new(
    :locale, :product_separator, :quotient_pattern, :quotient_order, :power, :number_unit_space,
    keyword_init: true
  )
end
