# Working plan — units-locale

## Ownership and boundaries

| Layer | Owner | Responsibility |
|---|---|---|
| unitsdb | unitsml/unitsdb | unit/prefix/quantity/dimension identity; symbols; lexical names (en/fr; prefixes/currencies/dimensions/scales/systems en-only); conversion; data gaps (tracked in unitsdb#147) |
| units-locale | this repo | localized form schema; composition rules; fallback policy; provenance/status; conformance corpus; runtime formatters |
| Provider implementations (any locale-data source) | implementation-defined | supply localized forms, plural categories, and the locale chain through the provider contract |
| Consumers (plurimath, l10n engines) | implementation-defined | use the model; plurimath owns number rendering and substitution |

CLDR is an absorbed translation corpus, never the identity or the model.

UnitsDB already carries lexical names (`value` + `lang`): units en 519 entries / fr 44, quantities en 227 / fr 78; prefixes, currencies, dimensions, scales, and unit systems are en-only. The model reuses them rather than duplicating: a bare display label in a UnitsDB-curated language reuses the UnitsDB name; numeric plural/case patterns come from the provider. UnitsDB needs a primary/preferred-name flag, BCP 47 tags (its schema allows only `xx`/`xx-YY`), and broader language coverage — tracked as a follow-up to unitsdb#147.

Team access mirrors the sibling repos: `admin` and `staff` admin; `developers`, `editors`, and `ci` push.

## Workflow

- Everything through PRs; no direct pushes except release tooling.
- Branch names: `schema/<area>`, `runtime/<lang>`, `conformance/<area>`, `fix/<area>`, `docs/<area>`.
- Every schema change lands with a conformance case; every provider or runtime change replays the corpus.
- One maintainer review from `developers` or `editors`; CI must be green.
- Labels: the standard set plus `task`; use `enhancement` for model/API work and `bug` for conformance failures.
- Releases are semver; the schema version and each runtime version are tracked independently but released together when the schema changes.
- No branch protection by default (matching unitsdb/unitsml-ruby); the PR + review + green-CI rules are policy.

## Milestones

1. **M0 — Boundary and schema (schema and reference formatter landed).** Finalize `LocalizedUnitForm`, `LocalizedQuantityForm`, `CompositionRules`, the provider contract, and the open decisions (case/gender representation, bare display names, symbol variants).
2. **M1 — Conformance corpus.** JSON Schema + a frozen corpus covering fr, ru, en, ar, ja, and zh: widths, plural categories, per/times/power composition, bare labels, and fallback. CI validates the schema and replays the corpus.
3. **M2 — Ruby model (reference formatter landed).** lutaml-model classes and the formatter (selection by plural category, composition, fallback) over the corpus. First runtime; mirrors unitsdb-ruby/unitsml-ruby conventions.
4. **M3 — Provider integration (contract + reference provider landed).** Any locale-data provider implements `plural_category`, `locale_chain`, `localized_unit_forms`, and `localized_quantity_forms`. Where a provider uses CLDR, its units bake is re-keyed by unitsdb identity using the 234-row mapping; provenance is recorded. The model does not depend on a specific provider.
5. **M4 — Additional runtimes (TypeScript landed; Python/Rust next).** TypeScript, Python, and Rust formatters replay the same corpus; generated typed models from the schema.
6. **M5 — Release and consumption.** Release order: unitsdb data gaps → units-locale schema + Ruby runtime → provider data → plurimath consumption. Pin versions in consumers.

## Data flow

```
unitsdb identity/symbols/lexical names ──┐
provider forms + plural categories ──────┼─> units-locale model ──> localized string / pattern
plurimath rendered number ───────────────┘
```

- unitsdb is never asked to store 96-locale strings; it owns identity, lexical names, and gaps.
- Many unitsdb units have no source translation; their strategy is symbol-only or en/fr from unitsdb, recorded in the coverage report.
- Every form carries provenance and status; ambiguity is an explicit decision, never a silent choice.

## First issues

1. Finalize the schema and publish the JSON Schema.
2. Seed the conformance corpus and the runner.
3. Ruby formatter over the corpus.
4. Provider contract adapter (implementation-defined; the provider and consumer agree).
5. CLDR→unitsdb identity mapping and audit (234 rows; 35 gaps, 16 reviews, 15 model decisions).
6. Gap intake from unitsdb#147 (Japanese units, stone, week/fortnight/century, karat/percent family, Beaufort, astrophysical, cooking).

## CI and releases

- CI: schema validation, conformance replay, per-runtime tests; release workflow on `v*` tags.
- First release: Ruby gem (the sibling convention); npm/PyPI/crates follow once a runtime exists.
- Release notes record the schema version, the unitsdb data version, and the CLDR release used by the provider.
