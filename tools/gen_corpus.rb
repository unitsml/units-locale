# frozen_string_literal: true

# Regenerates the frozen conformance corpus from the pinned sources:
#
#   CLDR_DIR=../rhoella-cldr/data/units UNITSDB_DIR=../unitsdb ruby tools/gen_corpus.rb
#
# The corpus is generated, never hand-edited: CI re-runs this script against
# the same pinned sources and requires a byte-identical conformance/.
require "digest"
require "json"
require "yaml"

CLDR_DIR = ENV.fetch("CLDR_DIR", "../rhoella-cldr/data/units")
UNITSDB_DIR = ENV.fetch("UNITSDB_DIR", "../unitsdb")

SCHEMA_VERSION = "1.1.0"
CORPUS_VERSION = "2026.12.1"
CLDR_RELEASE = JSON.parse(File.read(File.expand_path("../manifest.json", CLDR_DIR)))["cldr_release"]

LOCALES = %w[en fr fr-CA ru ar ja zh af].freeze
WIDTHS = %w[long short narrow].freeze
CATEGORIES = %w[zero one two few many other].freeze
NUMBERS = { "zero" => "0", "one" => "1", "two" => "2", "few" => "3", "many" => "5", "other" => "2" }.freeze

# CLDR unit ids included in the conformance corpus and their UnitsDB
# identities, taken from mapping/cldr-units.tsv. Only identities that
# UnitsDB carries are included; the remaining rows keep their recorded
# gap/review/decision/not-unit disposition.
IDENTITIES = {
  "angle-degree" => { "unit" => "u:arc_degree" },
  "area-square-kilometer" => { "unit" => "u:meter", "prefix" => "p:kilo", "power" => 2 },
  "area-square-meter" => { "unit" => "u:square_meter" },
  "digital-kilobyte" => { "unit" => "u:byte", "prefix" => "p:kilo" },
  "duration-hour" => { "unit" => "u:hour" },
  "duration-minute" => { "unit" => "u:minute" },
  "duration-second" => { "unit" => "u:second" },
  "length-centimeter" => { "unit" => "u:meter", "prefix" => "p:centi" },
  "length-kilometer" => { "unit" => "u:meter", "prefix" => "p:kilo" },
  "length-meter" => { "unit" => "u:meter" },
  "mass-kilogram" => { "unit" => "u:gram", "prefix" => "p:kilo" },
  "speed-meter-per-second" => { "unit" => "u:meter_per_second" },
  "temperature-celsius" => { "unit" => "u:degree_Celsius" },
  "volume-liter" => { "unit" => "u:liter" }
}.freeze

QUANTITIES = {
  "q:length" => "length",
  "q:mass" => "mass",
  "q:time" => "time",
  "q:area" => "area",
  "q:volume" => "volume"
}.freeze

def cldr_path(locale)
  File.join(CLDR_DIR, "#{locale}.json")
end

def cldr(locale)
  @cldr ||= {}
  @cldr[locale] ||= JSON.parse(File.read(cldr_path(locale)))
end

def identity(cldr_id)
  IDENTITIES.fetch(cldr_id)
end

def identity_key(identity)
  parts = []
  parts << "#{identity['prefix']}*" if identity["prefix"]
  parts << identity["unit"]
  parts << "^#{identity['power']}" unless identity["power"].nil? || identity["power"] == 1
  parts.join
end

def base_identity(identity)
  identity.reject { |key, _| key == "power" }
end

def source(cldr_id, pattern)
  { "corpus" => "cldr", "release" => CLDR_RELEASE, "id" => cldr_id, "pattern" => pattern }
end

def number_space(patterns)
  pattern = patterns.values.find { |value| value.include?("{0}") }
  return "" unless pattern
  tail = pattern.split("{0}", 2)[1].to_s
  tail[/\A[ \u00a0\u202f]*/]
end

def separator(times)
  times.to_s[/\A\{0\}(.*?)\{1\}\z/, 1] || ""
end

def order(per)
  per.index("{1}").to_i < per.index("{0}").to_i ? "denominator_first" : "numerator_first"
end

def chain(locale_chain, locale)
  [locale] + Array(locale_chain[locale])
end

def substitute(value, number, space)
  return value.sub("{0}", number) if value.include?("{0}")
  "#{number}#{space}#{value}"
end

def format_value(forms, locale_chain, compositions, identity, number, category, locale, width, symbol = nil)
  chain(locale_chain, locale).each do |candidate|
    form = forms.find do |f|
      identity_key(f["identity"]) == identity_key(identity) &&
        f["locale"] == candidate && f["width"] == width &&
        f.dig("features", "plural_category") == category && f.key?("value")
    end
    next unless form
    rule = compositions.find { |composition| composition["locale"] == candidate }
    space = rule ? rule["number_unit_space"] : " "
    return substitute(form["value"], number, space)
  end
  return "#{number} #{symbol}" if symbol
  nil
end

# --- forms -----------------------------------------------------------------

forms = []
LOCALES.each do |locale|
  data = cldr(locale)
  WIDTHS.each do |width|
    IDENTITIES.each_key do |cldr_id|
      form = data.dig("forms", width, cldr_id)
      next unless form

      if form["displayName"] && !form["displayName"].empty?
        forms << {
          "identity" => identity(cldr_id),
          "locale" => locale,
          "width" => width,
          "features" => {},
          "display_name" => form["displayName"],
          "status" => "verified",
          "source" => source(cldr_id, "displayName")
        }
      end

      (form["patterns"] || {}).each do |category, pattern|
        forms << {
          "identity" => identity(cldr_id),
          "locale" => locale,
          "width" => width,
          "features" => { "plural_category" => category },
          "value" => pattern,
          "status" => "verified",
          "source" => source(cldr_id, "unitPattern-count-#{category}")
        }

        # A bare category label for composition (denominators use the
        # singular): only patterns with the number at an edge can be
        # stripped without leaving stray words.
        next unless pattern.start_with?("{0}") || pattern.end_with?("{0}")

        bare = pattern.sub("{0}", "")
                      .sub(/\A[   ]+/, "")
                      .sub(/[   ]+\z/, "")
        next if bare.empty?

        forms << {
          "identity" => identity(cldr_id),
          "locale" => locale,
          "width" => width,
          "features" => { "plural_category" => category },
          "display_name" => bare,
          "status" => "verified",
          "source" => source(cldr_id, "unitPattern-count-#{category}")
        }
      end
    end
  end
end

category_order = CATEGORIES.each_with_index.to_h
forms.sort_by! do |form|
  [form["locale"], identity_key(form["identity"]), form["width"],
   category_order.fetch(form.dig("features", "plural_category"), -1),
   form.key?("display_name") ? 0 : 1]
end

# --- composition -----------------------------------------------------------

compositions = LOCALES.map do |locale|
  long = cldr(locale).dig("compound", "long")
  kilometer = cldr(locale).dig("forms", "long", "length-kilometer", "patterns")
  {
    "locale" => locale,
    "product" => { "separator" => separator(long["times"]) },
    "quotient" => { "pattern" => long["per"], "order" => order(long["per"]) },
    "power" => { "2" => long["power2"], "3" => long["power3"], "n" => "{0}^{1}" },
    "number_unit_space" => number_space(kilometer)
  }
end

locale_chain = {}
LOCALES.each { |locale| locale_chain[locale] = [] }
locale_chain.merge!(
  "ar-EG" => ["ar"],
  "de" => [],
  "en-GB" => ["en"],
  "en-US" => ["en"],
  "fr-BE" => ["fr"],
  "fr-CA" => ["fr"],
  "zh-Hant" => ["zh"]
)

# --- quantity forms --------------------------------------------------------

unitsdb_units = YAML.load_file(File.join(UNITSDB_DIR, "units.yaml"))
unitsdb_quantities = YAML.load_file(File.join(UNITSDB_DIR, "quantities.yaml"))["quantities"]
quantity_forms = []
QUANTITIES.each do |quantity_id, _label|
  record = unitsdb_quantities.find do |candidate|
    Array(candidate["identifiers"]).any? { |identifier| identifier["id"] == quantity_id }
  end
  next unless record

  record["names"].select { |name| %w[en fr].include?(name["lang"]) }
        .group_by { |name| name["lang"] }
        .each do |lang, names|
    quantity_forms << {
      "quantity" => quantity_id,
      "locale" => lang,
      "width" => "long",
      "display_name" => names.first["value"],
      "status" => "verified",
      "source" => { "corpus" => "unitsdb", "lang" => lang }
    }
  end
end
quantity_forms.sort_by! { |form| [form["quantity"], form["locale"]] }

# --- vectors ---------------------------------------------------------------

vectors = { "format" => [], "display_name" => [], "quantity_name" => [], "composition" => [],
            "fallback" => [], "missing" => [] }

forms.each do |form|
  next unless form.key?("display_name")
  vector = {
    "identity" => form["identity"], "locale" => form["locale"], "width" => form["width"],
    "expected" => form["display_name"]
  }
  vector["features"] = form["features"] unless form["features"].empty?
  vectors["display_name"] << vector
end

forms.each do |form|
  next unless form.key?("value")
  category = form.dig("features", "plural_category")
  number = NUMBERS.fetch(category)
  expected = format_value(forms, locale_chain, compositions, form["identity"], number, category,
                          form["locale"], form["width"])
  vectors["format"] << {
    "identity" => form["identity"], "number" => number, "plural_category" => category,
    "locale" => form["locale"], "width" => form["width"], "expected" => expected
  }
end

quantity_forms.each do |form|
  vectors["quantity_name"] << {
    "quantity" => form["quantity"], "locale" => form["locale"], "expected" => form["display_name"]
  }
end

[
  ["en", "5 meters per second", "5"],
  ["fr", "5 mètres par seconde", "5"],
  ["ru", "5 метры/секунда", "5"],
  ["ja", "5 メートル毎秒", "5"]
].each do |locale, expected, number|
  vectors["composition"] << {
    "expression" => {
      "numerator" => [{ "unit" => "u:meter" }],
      "denominator" => [{ "unit" => "u:second" }]
    },
    "number" => number,
    "locale" => locale,
    "width" => "long",
    "expected" => expected
  }
end

[
  ["en", "square meters", { "unit" => "u:meter", "power" => 2 }],
  ["fr", "mètres²", { "unit" => "u:meter", "power" => 2 }],
  ["ja", "平方メートル", { "unit" => "u:meter", "power" => 2 }],
  ["zh", "米²", { "unit" => "u:meter", "power" => 2 }]
].each do |locale, expected, identity_hash|
  vectors["display_name"] << {
    "identity" => identity_hash, "locale" => locale, "width" => "long", "expected" => expected
  }
end

kilometer = { "unit" => "u:meter", "prefix" => "p:kilo" }
vectors["display_name"] << { "identity" => kilometer, "locale" => "fr-BE", "width" => "long",
                             "expected" => "kilomètres" }
vectors["fallback"] << { "identity" => kilometer, "number" => "2", "plural_category" => "other",
                         "locale" => "fr-BE", "width" => "long", "expected" => "2 kilomètres" }
vectors["display_name"] << { "identity" => kilometer, "locale" => "de", "width" => "long",
                             "symbol" => "km", "expected" => "km" }
vectors["fallback"] << { "identity" => kilometer, "number" => "5", "plural_category" => "other",
                         "locale" => "de", "width" => "long", "symbol" => "km", "expected" => "5 km" }
vectors["fallback"] << { "identity" => { "unit" => "u:meter", "prefix" => "p:kilo", "power" => 2 },
                         "number" => "5", "plural_category" => "other", "locale" => "de",
                         "width" => "long", "symbol" => "km²", "expected" => "5 km²" }
vectors["missing"] << { "operation" => "display_name", "identity" => { "unit" => "u:parsec" },
                        "locale" => "de", "width" => "long", "error" => "MissingForm" }
vectors["missing"] << { "operation" => "format", "identity" => { "unit" => "u:parsec" },
                        "number" => "5", "plural_category" => "other", "locale" => "de",
                        "width" => "long", "error" => "MissingForm" }
vectors["quantity_name"] << { "quantity" => "q:length", "locale" => "fr-BE", "expected" => "longueur" }
vectors["missing"] << { "operation" => "quantity_name", "quantity" => "q:length", "locale" => "de",
                        "error" => "MissingForm" }

# --- write -----------------------------------------------------------------

# Canonical JSON: fixed key order (insertion), compact empty collections,
# two-space indentation. Independent of the Ruby JSON version so the
# regeneration gate is byte-identical everywhere.
def canonical_json(value, level = 0)
  case value
  when Hash
    return "{}" if value.empty?

    "{\n" + value.map do |key, item|
      "#{' ' * (level + 2)}#{JSON.generate(key)}: #{canonical_json(item, level + 2)}"
    end.join(",\n") + "\n#{' ' * level}}"
  when Array
    return "[]" if value.empty?

    "[\n" + value.map do |item|
      "#{' ' * (level + 2)}#{canonical_json(item, level + 2)}"
    end.join(",\n") + "\n#{' ' * level}]"
  else
    JSON.generate(value)
  end
end

corpus = {
  "schema_version" => SCHEMA_VERSION,
  "corpus_version" => CORPUS_VERSION,
  "forms" => forms,
  "quantity_forms" => quantity_forms,
  "composition" => compositions,
  "locale_chain" => locale_chain,
  "vectors" => vectors
}

json = canonical_json(corpus) + "\n"
File.write(File.expand_path("../conformance/index.json", __dir__), json)

manifest = {
  "schema_version" => SCHEMA_VERSION,
  "corpus_version" => CORPUS_VERSION,
  "sha256" => Digest::SHA256.hexdigest(json),
  "sources" => {
    "cldr" => { "package" => "rhoella-cldr", "release" => CLDR_RELEASE, "license" => "Unicode-3.0" },
    "unitsdb" => { "package" => "unitsdb", "schema_version" => unitsdb_units["schema_version"] }
  },
  "counts" => {
    "forms" => forms.size,
    "quantity_forms" => quantity_forms.size,
    "vectors" => vectors.transform_values(&:size)
  }
}
File.write(File.expand_path("../conformance/manifest.json", __dir__),
           canonical_json(manifest) + "\n")

puts "generated #{forms.size} forms, #{quantity_forms.size} quantity forms, " \
     "#{vectors.values.sum(&:size)} vectors (sha256 #{manifest['sha256'][0, 12]})"
