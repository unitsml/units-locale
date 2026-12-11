# Working plan — unitsdb-locale

## Ownership and boundaries

| Layer | Owner | Responsibility |
|---|---|---|
| unitsdb | unitsml/unitsdb | unit/prefix/quantity/dimension identity; symbols; lexical names (en/fr/ja); conversion; data gaps (tracked in unitsdb#147) |
| unitsdb-locale | this repo | localized form schema; composition rules; fallback policy; provenance/status; conformance corpus; four runtime formatters and the provider contract |
| Provider implementations (any locale-data source) | implementation-defined | supply localized forms, plural categories, and the locale chain through the provider contract |
| Consumers (plurimath, l10n engines) | implementation-defined | use the model; plurimath owns number rendering and substitution |

CLDR is an absorbed translation corpus, never the identity or the model.

UnitsDB carries lexical names (`value` + `lang`): units en 555 entries / fr 62 / ja 18, quantities en 227 / fr 78; prefixes, currencies, dimensions, scales, and unit systems are English-only. The model reuses them rather than duplicating: the corpus quantity forms are UnitsDB names with provenance, and numeric plural/case patterns come from the provider.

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

1. **M0 — Boundary and schema (landed, schema 1.1.0).** `LocalizedUnitForm`, `LocalizedQuantityForm`, `CompositionRules` (product, quotient, power, number-unit spacing), feature semantics, provenance and status, and the vector definitions live in `schema/unitsdb-locale.schema.json`.
2. **M1 — Conformance corpus (landed, corpus 2026.12.1).** `conformance/index.json` is generated from the pinned CLDR 49 bake and UnitsDB data: 1,949 unit forms, 10 quantity forms, 1,976 vectors across eight locales, three widths and all six plural categories. `conformance/manifest.json` seals it; CI regenerates and diffs it.
3. **M2 — Ruby reference formatter (landed).** `lib/unitsdb_locale` selects forms by feature, composes powers and quotients, applies the locale-chain and symbol fallbacks, and replays the corpus.
4. **M3 — Provider integration (landed).** All four runtimes implement `plural_category`, `locale_chain`, `localized_unit_forms`, and `localized_quantity_forms`; contract tests cover data, missing data and errors.
5. **M4 — Additional runtimes (landed).** TypeScript (`ts/`), Python (`python/`) and Rust (`src/`) replay the same corpus byte-identically; CI runs all four.
6. **M5 — Release path (landed; first registry release pending the owner's version).** `v*` tags build the gem, npm tarball, Python distribution and crate and publish a GitHub Release with the artifacts. Registry publication is a maintainer action.

## Data flow

```
unitsdb identity/symbols/lexical names ──┐
provider forms + plural categories ──────┼─> unitsdb-locale model ──> localized string / pattern
plurimath rendered number ───────────────┘
```

- unitsdb is never asked to store 96-locale strings; it owns identity, lexical names, and gaps.
- Many unitsdb units have no source translation; their strategy is symbol-only or en/fr/ja from unitsdb, recorded in the coverage report.
- Every form carries provenance and status; ambiguity is an explicit decision, never a silent choice.

## Audit

1. `mapping/cldr-units.tsv` — the 234-row CLDR disposition (121 expressions, 95 aliases, 3 explicit decisions, 15 not-units); rationale in `mapping/DECISIONS.md`.
2. `reports/coverage.md` — generated mapping and corpus coverage (per locale: forms, widths, plural categories, quantity forms).
3. `conformance/manifest.json` — corpus checksum, schema/corpus versions, source pins, vector counts.

## CI and releases

- CI: Ruby replay + schema + checksum + corpus regeneration diff, TypeScript tests + typecheck, Python tests, Rust tests + fmt.
- Release workflow on `v*` tags builds every runtime and publishes a GitHub Release with all artifacts.
- Release notes record the schema version, the unitsdb data version, and the CLDR release used by the provider.
