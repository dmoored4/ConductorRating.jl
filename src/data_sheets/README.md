# Data sheets

Conductor data read by the package, one CSV per manufacturer's data sheet, each with the
sheet's values as printed. The Julia file of the same name reads it and cites the source;
`data_sheets.jl` holds what the readers share.

## transpowr_aac.csv

General Cable (Prysmian), "TransPowr AAC Bare Overhead Conductor (US)", data sheet, tables
dated 6/2018, PDF of September 2020, accessed 7 December 2026; the link is in the
`TransPowrAAC` docstring.

One row per row of the sheet, in its order: 50 concentric-lay-stranded AAC conductors,
#6 AWG to 3500 kcmil. Each row joins the sheet's mechanical and electrical tables, which
agree on the columns they share. Values are as printed, trailing zeros included, except
that the stranding class `A, AA` is written `A AA`, as the file has no commas inside
fields. The column names give the units:

| Column | Sheet's column |
|:--|:--|
| `code_word` | code word |
| `size` | size, AWG (`#6`, `1/0`, ...) or kcmil |
| `wires`, `wire_diameter_in` | stranding: number x diameter |
| `class` | class (ASTM B231 stranding class) |
| `area_in2` | cross-section |
| `outside_diameter_in` | O.D. |
| `weight_lb_per_kft` | approximate weight |
| `rated_strength_lb` | rated strength |
| `resistance_dc_20c_ohm_per_kft` | resistance, dc at 20 °C (note 1) |
| `resistance_ac_25c_ohm_per_kft`, `resistance_ac_75c_ohm_per_kft` | resistance, ac at 25 °C and 75 °C (note 1) |
| `ampacity_75c_a`, `ampacity_75c_e3x_a` | ampacity at 75 °C, standard and E3X (note 2) |
| `gmr_ft` | geometric mean radius |
| `inductive_reactance_ohm_per_kft` | inductive reactance (note 3) |
| `capacitive_reactance_megaohm_kft` | capacitive reactance (note 3); the sheet labels it MΩ/kft |

## transpowr_aaac.csv

General Cable (Prysmian), "TransPowr AAAC Bare Overhead Conductor (US)", data sheet, PDF
of September 2020, accessed 7 December 2026; the link is in the `TransPowrAAAC`
docstring.

One row per row of the sheet, in its order: 14 AAAC conductors, 30.6 kcmil to
927.2 kcmil, each sized to the outside diameter of an ACSR conductor. Joined, written and
named as for `transpowr_aac.csv`, with these columns in addition, and the notes numbered
as on this sheet (resistance note 4, ampacity note 5, reactances note 6):

| Column | Sheet's column |
|:--|:--|
| `equivalent_acsr_size` | equivalent ACSR size (note 2), such as `795.0 (Drake)` |
| `equivalent_aac_size` | equivalent AAC size (note 3) |

## transpowr_acar.csv

General Cable (Prysmian), "TransPowr ACAR Bare Overhead Conductor (US)", data sheet,
tables dated 6/2018, PDF of September 2020, accessed 8 December 2026; the link is in the
`TransPowrACAR` docstring.

One row per row of the sheet, in its order: 29 ACAR conductors, 503.6 kcmil to
2493 kcmil, with no code words; most sizes come in two strandings. Each row joins the
sheet's mechanical and electrical tables, which agree on the columns they share. Values
are as printed, trailing zeros included; the percent signs and the standard-package
columns (reel, package weight and length) are left out. Where the alloy wires lie is not
in the tables; `transpowr_acar.jl` places them as the sheet's text and drawings describe.

| Column | Sheet's column |
|:--|:--|
| `size` | size, kcmil |
| `aluminum_wires`, `aluminum_wire_diameter_in` | stranding, aluminum: number x diameter |
| `alloy_wires`, `alloy_wire_diameter_in` | stranding, alloy: number x diameter |
| `area_total_in2`, `area_aluminum_in2` | cross-section, total and aluminum |
| `outside_diameter_in` | O.D. |
| `weight_total_lb_per_kft` | approximate weight (note 1) |
| `weight_aluminum_percent`, `weight_alloy_percent` | percent by weight |
| `rated_strength_lb` | rated strength |
| `resistance_dc_20c_ohm_per_kft` | resistance, dc at 20 °C (note 2) |
| `resistance_ac_25c_ohm_per_kft`, `resistance_ac_75c_ohm_per_kft` | resistance, ac at 25 °C and 75 °C (note 2) |
| `ampacity_75c_a`, `ampacity_75c_e3x_a` | ampacity at 75 °C, standard and E3X (note 3) |
| `gmr_ft` | geometric mean radius |
| `inductive_reactance_ohm_per_kft` | inductive reactance (note 4) |
| `capacitive_reactance_megaohm_kft` | capacitive reactance (note 4); the sheet labels it MΩ/kft |

## transpowr_accc.csv

General Cable (Prysmian), "TransPowr ACCC/TW Bare Overhead Conductor (Canada)", data
sheet, tables dated 6/2018, PDF of September 2020, accessed 7 December 2026; the link is
in the `TransPowrACCC` docstring.

One row per row of the sheet, in its order: 29 ACCC/TW conductors, 383 kcmil to
2741 kcmil. Each row joins the sheet's mechanical and electrical tables, which agree on
the columns they share except the outside diameter: the mechanical table prints it to
0.01 in, the electrical table to 0.001 in up to 0.990 in, and the file takes the
electrical table's. Code words are written without the sheet's `/ACCC/TW`; `—` is kept
where the sheet prints it. The wires in each layer are not in the tables; they are in
`transpowr_accc.jl`, from the sheet's construction drawings.

| Column | Sheet's column |
|:--|:--|
| `code_word` | code word, without `/ACCC/TW` (note 1) |
| `former_code_word` | former code word, in parentheses under the code word; empty where there is none |
| `size` | size, kcmil |
| `equivalent_acsr_size` | equivalent ACSR size, kcmil |
| `aluminum_wires` | number of aluminum wires |
| `core_diameter_in` | core diameter |
| `area_total_in2`, `area_aluminum_in2` | cross-section, total and aluminum |
| `outside_diameter_in` | O.D., from the electrical table |
| `weight_total_lb_per_kft`, `weight_aluminum_lb_per_kft`, `weight_core_lb_per_kft` | approximate weight (note 2) |
| `rated_strength_lb`, `rated_strength_uls_lb` | rated strength, standard and ULS core |
| `resistance_dc_20c_ohm_per_kft` | resistance, dc at 20 °C (note 3) |
| `resistance_ac_25c_ohm_per_kft`, `resistance_ac_75c_ohm_per_kft` | resistance, ac at 25 °C and 75 °C (note 3) |
| `ampacity_75c_a`, `ampacity_75c_e3x_a` | ampacity at 75 °C, standard and E3X (note 4) |
| `ampacity_180c_a`, `ampacity_180c_e3x_a` | ampacity at 180 °C, standard and E3X (note 4) |
| `gmr_ft` | geometric mean radius |
| `inductive_reactance_ohm_per_kft` | inductive reactance (note 5) |
| `capacitive_reactance_megaohm_kft` | capacitive reactance (note 5); the sheet labels it MΩ/kft |

## transpowr_acsr.csv

General Cable (Prysmian), "TransPowr ACSR Bare Overhead Conductor (US)", data sheet, PDF
of September 2020, accessed 6 December 2026; the link is in the `TransPowrACSR`
docstring.

One row per row of the sheet, in its order: its tables of concentric-lay-stranded ACSR
(#6 AWG to 2515 kcmil) and of high-strength stranding. The sheet prints mechanical and
electrical properties in separate tables; each row here joins the two, which agree on the
columns they share. Values are as printed, trailing zeros included; only the percent
signs are dropped. The column names give the units:

| Column | Sheet's column |
|:--|:--|
| `code_word` | code word; `-None-` where the sheet gives none |
| `size` | size, AWG (`#6`, `1/0`, ...) or kcmil |
| `high_strength_stranding` | `true` for rows of the high-strength-stranding tables |
| `aluminum_wires`, `aluminum_wire_diameter_in` | stranding, aluminum: number x diameter |
| `steel_wires`, `steel_wire_diameter_in` | stranding, steel: number x diameter |
| `area_total_in2`, `area_aluminum_in2` | cross-section, total and aluminum |
| `outside_diameter_in` | O.D. |
| `weight_total_lb_per_kft`, `weight_aluminum_lb_per_kft`, `weight_steel_lb_per_kft` | approximate weight (note 2) |
| `weight_aluminum_percent`, `weight_steel_percent` | percent by weight |
| `rated_strength_ga2_lb`, `rated_strength_ga3_lb`, `rated_strength_ga5_lb` | rated strength, GA2, GA3 (HS) and GA5 (UHS) cores |
| `resistance_dc_20c_ohm_per_kft` | resistance, dc at 20 °C (note 3) |
| `resistance_ac_25c_ohm_per_kft`, `resistance_ac_75c_ohm_per_kft` | resistance, ac at 25 °C and 75 °C (note 3) |
| `ampacity_75c_a`, `ampacity_75c_e3x_a` | ampacity at 75 °C, standard and E3X (note 4) |
| `gmr_ft` | geometric mean radius |
| `inductive_reactance_ohm_per_kft` | inductive reactance (note 5) |
| `capacitive_reactance_megaohm_kft` | capacitive reactance (note 5); the sheet labels it MΩ/kft |

The test suite checks every row of every sheet against itself (stranding against outside
diameter and areas, component weights against totals, resistances and ampacity against
each other), which catches most transcription errors. The ACAR sheet's ampacities run
0.2% to 4.2% above those computed from its own diameters and resistances; the tests
allow for this and say why.

Edit these files in a text editor. Spreadsheet programs can rewrite values when saving,
for example `1/0` as a date or `0.1360` as `0.136`.
