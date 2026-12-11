# frozen_string_literal: true

require_relative "lib/unitsdb_locale/version"

Gem::Specification.new do |spec|
  spec.name = "unitsdb-locale"
  spec.authors = ["UnitsML contributors"]
  spec.version = UnitsdbLocale::VERSION
  spec.summary = "Units localization model"
  spec.description = "Localized unit and quantity forms, composition rules, fallback and the provider contract for UnitsML."
  spec.homepage = "https://github.com/unitsml/unitsdb-locale"
  spec.license = "MIT"
  spec.files = Dir["lib/**/*.rb", "schema/*.json", "conformance/*.json", "README.md", "PLAN.md", "LICENSE", "LICENSE-UNICODE"]
  spec.add_development_dependency "rspec"
  spec.add_development_dependency "json-schema"
end
