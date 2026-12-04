# CLDR → UnitsDB coverage

Generated from `mapping/cldr-units.tsv` (234 CLDR long unit ids).

| Disposition | Count |
|---|---|
| expression | 121 |
| alias | 32 |
| gap | 35 |
| review | 16 |
| decision | 15 |
| not-unit | 15 |

## By category

| Category | Total | expression | alias | gap | review | decision | not-unit |
|---|---|---|---|---|---|---|---|
| acceleration | 2 | 1 | 0 | 0 | 0 | 1 | 0 |
| angle | 6 | 2 | 3 | 1 | 0 | 0 | 0 |
| area | 13 | 8 | 0 | 4 | 1 | 0 | 0 |
| concentr | 13 | 3 | 1 | 0 | 0 | 5 | 4 |
| consumption | 4 | 4 | 0 | 0 | 0 | 0 | 0 |
| digital | 11 | 11 | 0 | 0 | 0 | 0 | 0 |
| duration | 15 | 8 | 0 | 3 | 1 | 2 | 1 |
| electric | 8 | 8 | 0 | 0 | 0 | 0 | 0 |
| energy | 14 | 6 | 4 | 0 | 4 | 0 | 0 |
| force | 6 | 2 | 4 | 0 | 0 | 0 | 0 |
| frequency | 4 | 4 | 0 | 0 | 0 | 0 | 0 |
| graphics | 8 | 0 | 0 | 1 | 0 | 0 | 7 |
| length | 32 | 16 | 4 | 8 | 2 | 2 | 0 |
| light | 4 | 3 | 0 | 0 | 0 | 1 | 0 |
| magnetic | 2 | 2 | 0 | 0 | 0 | 0 | 0 |
| mass | 17 | 8 | 4 | 2 | 1 | 2 | 0 |
| power | 6 | 5 | 0 | 0 | 1 | 0 | 0 |
| pressure | 12 | 6 | 3 | 0 | 1 | 0 | 2 |
| speed | 6 | 3 | 1 | 0 | 0 | 2 | 0 |
| temperature | 5 | 1 | 3 | 0 | 0 | 0 | 1 |
| torque | 2 | 1 | 1 | 0 | 0 | 0 | 0 |
| volume | 44 | 19 | 4 | 16 | 5 | 0 | 0 |

## Verified gaps

- `angle-revolution` — revolutions
- `area-dunam` — dunams
- `duration-century` — centuries
- `duration-week` — weeks
- `graphics-em` — typographic ems
- `length-mile-scandinavian` — miles-scandinavian
- `mass-stone` — stones
- `volume-pint-metric` — metric pints
- `volume-cup-metric` — metric cups
- `volume-fluid-ounce-metric` — metric fluid ounces
- `volume-cup-imperial` — cups Imperial
- `volume-dessert-spoon` — dessert spoons
- `volume-dessert-spoon-imperial` — Imp. dessert spoons
- `volume-drop` — drops
- `volume-jigger` — jiggers
- `volume-pinch` — pinches
- `duration-fortnight` — fortnights
- `length-rin` — rin [JP]
- `length-sun` — sun [JP]
- `length-shaku-length` — shaku [JP]
- `length-shaku-cloth` — shaku [cloth, JP]
- `length-ken` — ken [JP]
- `length-jo-jp` — jo [JP]
- `length-ri-jp` — ri [JP]
- `area-bu-jp` — bu [JP]
- `area-se-jp` — se [JP]
- `area-cho` — cho [JP]
- `volume-kosaji` — kosaji [JP]
- `volume-osaji` — osaji [JP]
- `volume-cup-jp` — cup [JP]
- `volume-shaku` — shaku [volume, JP]
- `volume-sai` — sai [JP]
- `volume-to-jp` — to [JP]
- `volume-koku` — koku [JP]
- `mass-fun` — fun [JP]

## Semantic reviews

- `area-acre` — us_acre (survey) vs international acre
- `duration-year` — year_365/tropical/sidereal
- `energy-kilocalorie` — thermo_kg_calorie vs table_kg_calorie
- `energy-calorie` — thermo_calorie vs table_calorie
- `energy-foodcalorie` — kcal: thermo_kg_calorie vs table_kg_calorie
- `energy-british-thermal-unit` — thermo_btu/table_btu/mean/39F/59F/60F
- `length-light-year` — light_year; year definition
- `length-point` — computer_point vs printers_point
- `mass-ton` — short_ton proposed; aliases collide
- `power-horsepower` — horsepower(mechanical) vs metric/electric/boiler/water/uk
- `pressure-inch-ofhg` — in_Hg vs 32F_in_Hg vs 60F_in_Hg
- `volume-gallon` — US vs imperial
- `volume-quart` — US liquid/dry vs imperial
- `volume-pint` — US liquid/dry vs imperial vs metric
- `volume-cup` — US vs FDA vs imperial vs metric
- `volume-fluid-ounce` — US vs FDA vs imperial

## Model decisions

- `acceleration-g-force` — g-force
- `concentr-karat` — karats
- `concentr-percent` — percent
- `concentr-permille` — permille
- `concentr-permyriad` — permyriad
- `duration-quarter` — quarters
- `duration-month` — months
- `length-earth-radius` — earth radius
- `length-solar-radius` — solar radii
- `light-solar-luminosity` — solar luminosities
- `mass-earth-mass` — Earth masses
- `mass-solar-mass` — solar masses
- `speed-beaufort` — Beaufort
- `speed-light-speed` — light
- `concentr-part-per-1e9` — parts per billion
