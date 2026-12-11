# frozen_string_literal: true

module UnitsdbLocale
  # A unit reference: a UnitsDB unit, an optional prefix, and a power.
  # Source identifiers (CLDR ids and the like) are provenance, never identity.
  class Identity
    attr_reader :unit, :prefix, :power

    def initialize(unit:, prefix: nil, power: 1)
      @unit = unit
      @prefix = prefix
      @power = normalize_power(power)
    end

    def self.from_h(hash)
      new(unit: hash.fetch("unit"), prefix: hash["prefix"], power: hash.fetch("power", 1))
    end

    def key
      parts = []
      parts << "#{prefix}*" if prefix
      parts << unit
      parts << "^#{power}" unless power == 1
      parts.join
    end

    def ==(other)
      other.is_a?(Identity) && key == other.key
    end
    alias eql? ==

    def hash
      key.hash
    end

    def to_s
      key
    end

    private

    def normalize_power(power)
      return 1 if power.nil?

      power.to_s.match?(/\A\d+\z/) ? power.to_i : power
    end
  end

  # A quotient of products of identities.
  class Expression
    attr_reader :numerator, :denominator

    def initialize(numerator:, denominator: [])
      @numerator = numerator
      @denominator = denominator
    end

    def self.from_h(hash)
      new(
        numerator: Array(hash["numerator"]).map { |term| Identity.from_h(term) },
        denominator: Array(hash["denominator"]).map { |term| Identity.from_h(term) }
      )
    end

    def key
      "#{numerator.map(&:key).join('+')}/#{denominator.map(&:key).join('+')}"
    end

    def to_s
      key
    end
  end
end
