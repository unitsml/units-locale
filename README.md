# units-locale

The units **formatting/localization model** for the UnitsML ecosystem: schema, provider contract, and conformance corpus. It is the units analogue of plurimath's number-formatting model.

Related:
- unitsdb identity/symbol gaps and decisions: https://github.com/unitsml/unitsdb/issues/147
- Vocabulary context: https://github.com/plurimath/plurimath/issues/664

## Why a separate model

unitsdb is a data repository; unitsml parses units and renders symbols/XML. Localized text rendering is a third concern: forms, plural/case grammar, composition words, fallback. Putting it in unitsdb would couple a data release to locale grammar; putting it in an l10n engine would make the engine own a domain model. A small model repo with schema + conformance keeps the layers MECE:

| Layer | Owns | Does not own |
|---|---|---|
| unitsdb | unit/prefix/quantity/dimension identity; symbols; lexical names (en/fr); conversion | locale grammar, plural rules, locale resolution, the formatting API |
| units-locale (this repo) | localized form schema; composition rules; fallback policy; provenance/status; conformance tests | unit identity/symbols/conversions; locale mechanics; number rendering; the CLDR corpus |
| Provider implementations (any locale-data source) | supply localized forms, plural categories, and the locale chain through the model's provider interface | the model, unit identity, number rendering |
| Consumers (plurimath, l10n engines) | use the model; plurimath owns number rendering and substitution | the model, unit identity, locale data |

CLDR is a translation corpus absorbed with provenance; its flat unit ids are source references, never the identity. The model does not depend on any particular provider or consumer.

## Scope

- Owns: localized unit/prefix/quantity form schema; composition rules; fallback policy; provenance/status; conformance tests.
- Does not own: unit identity/symbols/conversions (unitsdb), locale mechanics (provider implementations), number rendering (plurimath), or CLDR (source corpus).
- Consumes: unitsdb identities/symbols/lexical names (en/fr); locale data through the provider contract; a rendered number from plurimath.

## Relationship to UnitsDB names

UnitsDB already carries lexical names (`value` + `lang`): 380/380 units have names (519 English entries including synonyms, 44 French), 200/200 quantities have names (227 English, 78 French); prefixes, currencies, dimensions, scales, and unit systems are English-only. Those names are the lexical source; this model must not duplicate them:

- A bare display label in a language UnitsDB curates SHOULD reuse the UnitsDB name; UnitsDB needs a primary/preferred-name flag to make the choice deterministic.
- Numeric contexts need plural/case patterns, which UnitsDB does not carry; the provider supplies them.
- UnitsDB `short` is a single non-localized string and its symbols are locale-independent; localized short/narrow forms come from the provider, falling back to the UnitsDB symbol.
- UnitsDB's language tag schema currently allows only `xx` and `xx-YY` (no scripts/variants); a model needing `zh-Hant` or `sr-Latn` must either widen that schema or keep those forms in the provider package.

## Schema (draft)

```
UnitIdentity      = UnitRef | Expression
UnitRef           = { unit: "u:meter", prefix: "p:kilo" | nil, power: rational }
Expression        = { numerator: [Term], denominator: [Term] }   # nested terms allowed
Term              = UnitRef | Expression

LocalizedUnitForm {
  identity:     UnitIdentity
  locale:       BCP-47
  width:        long | short | narrow
  features:     { plural_category?, case?, gender?, definiteness? }
  value:        string | nil      # pattern with {0} for a number
  display_name: string | nil      # bare label, e.g. "kilometers"
  status:       verified | imported | draft | missing
  source:       { corpus: cldr, release, id, pattern } | { corpus: unitsdb, lang } | manual
}

LocalizedQuantityForm { quantity: "q:length", locale, value, status, source }

CompositionRules {
  locale
  product:  { separator: " " | "·" | "", order }
  quotient: { pattern: "{0} per {1}", order: numerator_first | denominator_first }
  power:    { "2": "square {0}" | "{0}²", "3": ..., "n": ... }
  number_unit_space, denominator_pluralization, grouping, parentheses
}
```

The expression shape is illustrative; UnitsML's `Formula` remains the authority for parsing/composition. Features are nullable and extensible: CLDR does not model case/gender/definiteness, so initial data marks them missing rather than pretending completeness.

## Rendering flow

1. The caller supplies an expression, a rendered number string, the number's plural category, locale, and width.
2. The formatter looks up forms for the expression or composes them from atoms via `CompositionRules`.
3. It selects the form matching the plural category (and other features when present).
4. It substitutes the rendered number into `{0}`, or uses `display_name` for a bare label.
5. It falls back locale → parent → symbol → missing.

Number rendering (decimal/group signs, digits) stays with plurimath; a provider supplies the plural category and locale facts; unitsdb supplies symbols. Symbols are canonical from unitsdb; a localized symbol variant, if needed, is a form with `width: short/narrow` or a future symbol field.

## Conformance example

```
fr / p:kilo·u:meter / long / 1   → "{0} kilomètre"
fr / p:kilo·u:meter / long / 2   → "{0} kilomètres"
ru / p:kilo·u:meter / long / 21  → "{0} километр"
en / km/h / long / 2             → "kilometers per hour" (composed)
fr / p:kilo·u:meter / long / label → "kilomètres"
```

## Repo layout (proposal)

```
schema/            JSON Schema for forms + composition rules
spec/              identity, fallback, composition, provenance
conformance/       corpus + expected outputs (locale × expression)
ruby/              lutaml-model classes + formatter (first runtime)
ts/ py/ rs/        later runtimes driven by the same schema/corpus
```

## Provider contract (implemented by any locale-data provider; data only, no selection)

```
plural_category(number, locale, type)
locale_chain(locale)
localized_unit_forms(identity, locale, width)
localized_quantity_forms(quantity, locale)
```

Symbols come from unitsdb directly. Number symbols and rendering are outside this contract (Plurimath's numeric model). A provider returns data conforming to the units-locale schema; it does not define the types, the selection, or the composition rules.

## Provenance, versioning, coverage

- Every form records its source: CLDR release + id + pattern key, unitsdb lang/name, or manual.
- The package pins and records the CLDR release and the unitsdb data version; conformance results are reproducible.
- CLDR-derived data carries the Unicode License v3 attribution; distribute the license text with the data.
- A generated coverage report counts, per locale and per identity: verified / imported / missing forms, the UnitsDB lexical-name coverage (units en 380/380, fr 44; quantities en 200/200, fr 78; prefixes/currencies/dimensions/scales/systems en-only), and the fallback in effect. The report is generated from the package, not hand-maintained.

## Audit

- Every CLDR id has a disposition in the units domain: expression, quantity/scale, not-a-unit, gap, or review. The first 234-row disposition table is prepared from the candidate audit (121 expressions, 32 aliases, 35 gaps, 16 reviews, 15 model decisions, 15 not-units).
- Every unitsdb unit/prefix/quantity has a localization strategy: CLDR-mapped, en/fr from unitsdb, symbol-only, or missing.
- No duplicate identity with conflicting forms; semantic ambiguities are explicit decisions, never silent.

## Migration consequences

- Source-specific APIs (for example, CLDR-id-keyed lookups) are implementation details of a provider, not the model.
- A provider may keep its source pipeline internally; the model consumes the provider's output through the contract.
- plurimath#664 is corrected to point at this model.

## Reference implementation

`lib/units_locale` is the first runtime: `Corpus` loads the frozen conformance data, `Formatter` selects forms, walks the locale chain and composes quotients, and `Identity`/`Expression` carry the UnitsDB/UnitsML identities. The corpus lives in `conformance/`, the schema in `schema/`, and `bundle exec rspec` validates the corpus against the schema and replays the form, composition and fallback vectors.

## Runtimes

The Ruby reference lives in `lib/units_locale`; the TypeScript runtime in `ts/` (`npm test`), the Python runtime in `python/` (`PYTHONPATH=src python3 -m pytest tests`), and the Rust runtime in `rust/` (`cargo test`) replay the same corpus. All four select forms, walk the locale chain and compose quotients; the provider contract (`UnitsLocale::Provider`) supplies data only. CI runs each runtime against `conformance/index.json` so a corpus change is verified in every language.
