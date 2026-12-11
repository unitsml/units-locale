# unitsdb-locale

The units **formatting/localization model** for the UnitsML ecosystem: schema, conformance corpus, provider contract, and four runtimes. It is the units analogue of plurimath's number-formatting model.

Related:
- unitsdb identity/symbol gaps and decisions: https://github.com/unitsml/unitsdb/issues/147
- Vocabulary context: https://github.com/plurimath/plurimath/issues/664
- UnitsML Part 9 (localization model): https://github.com/unitsml/docs

## Why a separate model

unitsdb is a data repository; unitsml parses units and renders symbols/XML. Localized text rendering is a third concern: forms, plural/case grammar, composition words, fallback. Putting it in unitsdb would couple a data release to locale grammar; putting it in an l10n engine would make the engine own a domain model. A small model repo with schema + conformance keeps the layers MECE:

| Layer | Owns | Does not own |
|---|---|---|
| unitsdb | unit/prefix/quantity/dimension identity; symbols; lexical names (en/fr/ja); conversion | locale grammar, plural rules, locale resolution, the formatting API |
| unitsdb-locale (this repo) | localized form schema; composition rules; fallback policy; provenance/status; conformance corpus | unit identity/symbols/conversions; locale mechanics; number rendering; the CLDR corpus |
| Provider implementations (any locale-data source) | supply localized forms, plural categories, and the locale chain through the model's provider interface | the model, unit identity, number rendering |
| Consumers (plurimath, l10n engines) | use the model; plurimath owns number rendering and substitution | the model, unit identity, locale data |

CLDR is a translation corpus absorbed with provenance; its flat unit ids are source references, never the identity. The model does not depend on any particular provider or consumer.

## Schema

`schema/unitsdb-locale.schema.json` (JSON Schema draft-06, schema version 1.1.0) defines:

```
UnitIdentity          = { unit: "u:meter", prefix: "p:kilo" | nil, power: 1 }
Expression            = { numerator: [UnitIdentity], denominator: [UnitIdentity] }

LocalizedUnitForm {
  identity, locale, width: long | short | narrow,
  features: { plural_category?, case?, gender?, definiteness? },
  value: "{0} kilomètres" | nil, display_name: "kilomètres" | nil,
  status: verified | imported | draft | missing,
  source: { corpus: cldr | unitsdb, release, id, pattern, lang }
}

LocalizedQuantityForm { quantity: "q:length", locale, width, value/display_name, status, source }

CompositionRules {
  locale,
  product: { separator }, quotient: { pattern, order: numerator_first | denominator_first },
  power: { "2": "square {0}", "3": "cubic {0}", "n": "{0}^{1}" },
  number_unit_space: " " | " " | ""
}
```

Features are matched strictly: a lookup asking for `plural_category` selects a form that carries that category. Category-specific bare labels (the singular used by denominators) are carried as display forms with the same feature.

## Conformance corpus

`conformance/index.json` is **generated, never hand-edited**:

```bash
CLDR_DIR=../rhoella-cldr/data/units UNITSDB_DIR=../unitsdb ruby tools/gen_corpus.rb
```

It carries 1,949 unit forms, 10 quantity forms and 1,976 replay vectors from the pinned CLDR 49 bake and UnitsDB data: eight locales (`en`, `fr`, `fr-CA`, `ru`, `ar`, `ja`, `zh`, `af`), three widths, all six CLDR plural categories, power and quotient composition, bare labels, locale-chain fallback, symbol fallback and missing-form errors. `conformance/manifest.json` seals `index.json` with its sha256, schema/corpus versions, source pins and counts. CI regenerates the corpus from the pinned sources and requires a byte-identical diff; `reports/coverage.md` summarizes both the 234-row CLDR→UnitsDB disposition and the corpus.

## Runtimes

The Ruby reference lives in `lib/unitsdb_locale`; the TypeScript runtime in `ts/`, the Python runtime in `python/`, and the Rust runtime in `src/`. All four replay the same corpus byte-identically:

```bash
bundle exec rspec                                    # Ruby
(cd ts && npm test && npm run typecheck)             # TypeScript
(cd python && PYTHONPATH=src python3 -m pytest tests) # Python
cargo test                                           # Rust
```

Every runtime exposes the same operations:

| Operation | Result |
|---|---|
| `display_name(identity, locale, width, features?, symbol?)` | bare label; falls back locale → parent → singular label → power composition → symbol |
| `format(identity, number, plural_category, locale, width, features?, symbol?)` | number pattern with `{0}` substituted; a value without `{0}` prepends the number with `number_unit_space` |
| `quantity_name(quantity, locale, width)` | quantity label with the same locale-chain fallback |
| `format_expression(expression, number?, locale, width, symbols?)` | composed quotient; numerators use the bare label, denominators the singular |

Missing forms raise `MissingForm` naming the identity, locale and width — never a silent fallback.

## Provider contract

Implemented by any locale-data provider; data only, no selection:

```
plural_category(number, locale, type)        # delegated to the host's plural engine
locale_chain(locale)
localized_unit_forms(identity, locale, width)
localized_quantity_forms(quantity, locale)
```

The provider returns data conforming to the schema; it does not define the types, the selection, or the composition rules. Symbols come from unitsdb; the formatter accepts a `symbol` (and a per-identity `symbols` map for expressions) for the last-resort fallback.

## Fallback and composition

- Locale fallback follows `locale_chain` (`fr-BE` → `fr`, `en-GB` → `en`, `ar-EG` → `ar`).
- A power identity (`meter²`) first looks for a direct form, then composes the base label with the locale's power rule (`square meters`, `mètres²`, `平方メートル`, `米²`).
- Quotients use the locale's pattern and order: `{0} per {1}` (en), `{0} par {1}` (fr), `{0}/{1}` (ru), `{0}毎{1}` (ja), `每{1}{0}` (zh, denominator first).
- Number-unit spacing follows `number_unit_space` (NBSP in French, none in Chinese and Japanese narrow forms).

## Relationship to UnitsDB names

UnitsDB carries lexical names (`value` + `lang`): units en 555 entries / fr 62 / ja 18, quantities en 227 / fr 78; prefixes, currencies, dimensions, scales and unit systems are English-only. Those names are the lexical source; this model must not duplicate them. The corpus's quantity forms are sourced from UnitsDB (`source.corpus = "unitsdb"`) and carry provenance; numeric plural/case patterns come from the provider.

## Audit

- Every CLDR id has a disposition in the units domain: 234 rows — 121 expressions, 95 aliases, 3 explicit decisions, 15 not-units (`mapping/cldr-units.tsv`, `reports/coverage.md`). Alias and decision rationale is recorded in `mapping/DECISIONS.md`.
- Every unitsdb unit/prefix/quantity has a localization strategy: CLDR-mapped, en/fr/ja from unitsdb, symbol-only, or missing.
- No duplicate identity with conflicting forms; semantic ambiguities are explicit decisions, never silent.

## Licensing

Code is MIT (`LICENSE`). The conformance corpus derives from CLDR data and carries the Unicode License v3 (`LICENSE-UNICODE`); that notice must accompany redistributed corpus data. UnitsDB-derived quantity names carry their own provenance in the corpus.

## Releases

A `v*` tag runs `.github/workflows/release.yml`: every runtime is tested, the gem, npm tarball, Python distribution and crate are built, and a GitHub Release is published with the artifacts. Registry publication is a maintainer action with the registry credentials.
