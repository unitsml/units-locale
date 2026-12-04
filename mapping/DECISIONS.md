# UnitsDB decisions for the CLDR corpus

Every row of `cldr-units.tsv` now has a disposition: 121 expressions, 95 aliases, 15 not-units, and 3 explicit decisions. This file records the rationale for the alias and decision families (unitsdb#154, unitsdb#155). CLDR ids are provenance; UnitsDB identities are canonical.

## Aliases

| CLDR family | UnitsDB identity | Rationale |
|---|---|---|
| `mass-ton` | `u:short_ton` | CLDR `mass-ton` is the US short ton (907.18474 kg), not the long or metric ton. |
| `energy-calorie`, `energy-kilocalorie`, `energy-foodcalorie` | `u:thermo_calorie`, `u:thermo_kg_calorie`, `u:thermo_kg_calorie` | CLDR's calorie values are thermochemical (4.184 J); the food Calorie is the thermochemical kilogram-calorie. |
| `energy-british-thermal-unit` | `u:thermo_btu` | CLDR uses the thermochemical BTU; the table/mean/39F/59F/60F variants are separate records. |
| `power-horsepower` | `u:horsepower` | CLDR horsepower is mechanical (745.6998715822702 W); metric, electric, boiler, water and UK variants remain distinct. |
| `duration-year`, `length-light-year` | `u:julian_year`, `u:light_year` | The light-year is defined with the Julian year (365.25 d = 31,557,600 s); a separate `u:julian_year` carries the definition for `duration-year`. |
| `length-point` | `u:computer_point` | CLDR typographic points are desktop-publishing points (1/72 in); the printer's point remains separate. |
| `pressure-inch-ofhg` | `u:in_Hg` | The conventional inch of mercury (3386.389 Pa, 0 °C) is the CLDR value; the 32 °F and 60 °F variants remain separate. |
| `volume-fluid-ounce`, `volume-cup`, `volume-pint`, `volume-quart`, `volume-gallon` | `u:us_fluid_ounce`, `u:us_cup`, `u:us_pint`, `u:us_quart`, `u:us_gallon` | Unqualified CLDR volume ids are US customary, not FDA-label and not imperial; `*-imperial` ids map to the imperial records. |
| `area-acre` | `u:acre` | CLDR acres are international acres (4046.8564224 m²); `u:us_acre` is the US survey acre and stays distinct. |
| Japanese units (`bu`, `cho`, `se`, `jo`, `ken`, `ri`, `rin`, `shaku`, `sun`, `fun`, `koku`, `to`, `sai`, `kosaji`, `osaji`, `cup-jp`, …) | the matching `u:` identities added from CLDR | Each id names a distinct traditional Japanese unit; no alias collapses them. |
| Gaps closed by unitsdb#147 | the 35 added `u:` identities | Every previously missing CLDR unit now has an identity with a canonical conversion and CLDR provenance. |

## Decisions

- **Percent, permille, permyriad, parts per billion, karat** are dimensionless ratio units with exact factors (`1/100`, `1/1000`, `1/10000`, `1/1000000000`, `1/24`). They reference the dimensionless `NISTd85` mass/mole-fraction dimension through `NISTq186`, not a unitless "one".
- **Earth/Solar radius and mass, solar luminosity, speed of light, standard gravity, g-force** are units carrying nominal constants: Earth radius 6,371,000 m; solar radius 695,700,000 m; Earth mass 5.9722×10²⁴ kg; solar mass 1.98847×10³⁰ kg; solar luminosity 3.828×10²⁶ W; speed of light 299,792,458 m/s; standard gravity and g-force 9.80665 m/s². These are the IAU/CLDR nominal values used for localization, not a CODATA measurement registry; the conversions are exact decimal strings and each record records its CLDR provenance.
- **Beaufort** is an ordinal scale, not a ratio unit: it has no multiplicative conversion to m/s. It stays a mapping `decision` and is not added to the unit register; a future scale-instance model is the right home.
- **Calendar month and quarter** have variable durations and are not fixed units; they stay mapping `decision`s. `duration-year` is a fixed Julian year and is aliased.

## Verification

`ruby tools/coverage.rb` regenerates `reports/coverage.md` from the mapping; the counts there (121/95/0/0/3/15) are the audit of this file. Every UnitsDB identity referenced above exists in `units.yaml` and passes the schema validation.
