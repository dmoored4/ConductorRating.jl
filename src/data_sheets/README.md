# Data sheets

Conductor data read by the package, one CSV per manufacturer's data sheet, each with the
sheet's values as printed. The Julia file of the same name reads it and cites the source.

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

The test suite checks every row against itself (stranding against outside diameter and
areas, component weights against totals, resistances and ampacity against each other),
which catches most transcription errors.

Edit these files in a text editor. Spreadsheet programs can rewrite values when saving,
for example `1/0` as a date or `0.1360` as `0.136`.
