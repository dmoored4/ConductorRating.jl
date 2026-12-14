# AAC conductors from one manufacturer's data sheet, with its values as published. The
# values are in transpowr_aac.csv, next to this file; see README.md there.

"""
    TransPowrAAC(code_word)

An all-aluminum conductor (AAC, aluminum 1350-H19) from General Cable's (now Prysmian's)
*TransPowr AAC Bare Overhead Conductor (US)* data sheet, found by its code word, such as
`"Arbutus"`, without regard to case. Pass it to [`Conductor`](@ref), which needs the
surface properties the sheet does not give, or to [`Stranding`](@ref) or
[`crosssection`](@ref):

```julia
arbutus = Conductor(TransPowrAAC("Arbutus"); emissivity = 0.5, absorptivity = 0.5)
crosssection(TransPowrAAC("Arbutus"))  # with a Makie backend loaded
```

The sheet's 50 code words run from Peachbell (#6 AWG, 7 wires) to Bluebonnet (3500 kcmil,
127 wires).

Fields, with the sheet's values and units:

- `code_word`; `size`, as printed (AWG, such as `"#6"` or `"4/0"`, or kcmil); `class`,
  the ASTM B231 stranding class: `"AA"` for bare overhead lines, `"A"` for conductors to
  be covered or that need more flexibility, or `"A, AA"`.
- `wires`: `count => wire diameter`.
- `area`: cross-section.
- `outside_diameter`.
- `mass`: per unit length (the sheet's "weight").
- `rated_strength`.
- `dc_resistance_20`: dc at 20 °C. `ac_resistance_25`, `ac_resistance_75`: 60 Hz, at
  25 °C and 75 °C. All for a conductivity of 61.2% IACS (note 1).
- `ampacity`, `ampacity_e3x`: at 75 °C under the conditions of note 2, for a standard
  and an E3X-coated surface.
- `gmr`: geometric mean radius.
- `inductive_reactance`, `capacitive_reactance`: 60 Hz, at 1 ft radius (note 3). The sheet
  labels capacitive reactance in MΩ/kft; it is inversely proportional to length, so it is
  given here in MΩ⋅kft.

!!! warning "Not verified"
    Nominal values transcribed from the data sheet, which states that they are subject to
    manufacturing tolerances. They are not verified for any particular line. Use the line
    owner's data where available.

Source: General Cable (Prysmian), "TransPowr AAC Bare Overhead Conductor (US)", data
sheet, mechanical and electrical properties tables and notes 1–3, tables dated 6/2018,
PDF of September 2020,
<https://na.prysmian.com/sites/na.prysmian.com/files/media/documents/TransPowr%C2%AE%20AAC%20Bare%20Overhead%20Conductor%20%28US%29.pdf>,
accessed 7 December 2026.
"""
struct TransPowrAAC{L,A,M,F,R,I,G,X,C}
    code_word::String
    size::String
    class::String
    wires::Pair{Int,L}
    area::A
    outside_diameter::L
    mass::M
    rated_strength::F
    dc_resistance_20::R
    ac_resistance_25::R
    ac_resistance_75::R
    ampacity::I
    ampacity_e3x::I
    gmr::G
    inductive_reactance::X
    capacitive_reactance::C
end

Base.broadcastable(entry::TransPowrAAC) = Ref(entry)

function TransPowrAAC(code_word::AbstractString)
    row = find_code_word(TRANSPOWR_AAC, code_word, "TransPowr AAC")
    return data_sheet_entry(TransPowrAAC, row)
end

# The entry for one row of the CSV, with units attached.
function data_sheet_entry(::Type{TransPowrAAC}, row)
    number(column, unit) = quantity(row, column, unit)
    inch, kft = u"inch", 1000u"ft"
    return TransPowrAAC(
        row.code_word, row.size,
        replace(row.class, " " => ", "),  # the CSV has no commas inside fields
        parse(Int, row.wires) => number(:wire_diameter_in, inch),
        number(:area_in2, inch^2), number(:outside_diameter_in, inch),
        number(:weight_lb_per_kft, u"lb") / kft, number(:rated_strength_lb, u"lbf"),
        number(:resistance_dc_20c_ohm_per_kft, u"Ω") / kft,
        number(:resistance_ac_25c_ohm_per_kft, u"Ω") / kft,
        number(:resistance_ac_75c_ohm_per_kft, u"Ω") / kft,
        number(:ampacity_75c_a, u"A"), number(:ampacity_75c_e3x_a, u"A"),
        number(:gmr_ft, u"ft"),
        number(:inductive_reactance_ohm_per_kft, u"Ω") / kft,
        number(:capacitive_reactance_megaohm_kft, u"MΩ") * kft,
    )
end

Stranding(entry::TransPowrAAC) = Stranding(wires = (
    (material = :aluminum, count = first(entry.wires), diameter = last(entry.wires)),
))

"""
    Conductor(entry::TransPowrAAC; emissivity, absorptivity)

The [`Conductor`](@ref) described by an AAC data-sheet entry: its outside diameter; its
60 Hz ac resistance at 25 °C and 75 °C; its heat capacity, from its mass and the specific
heat of aluminum in IEEE 738 Table 7 (955 J/(kg⋅°C)); its [`Stranding`](@ref); and a name
such as `"Arbutus (795.0 kcmil 37-wire AAC)"`.

Emissivity and absorptivity depend on the surface (IEEE 738 §5.4), so they must be given;
the sheet's ampacities assume 0.5 for both. The sheet gives no resistance at 200 °C, so
ratings and temperatures above 100 °C throw (IEEE 738 §4.4.6).
"""
function Conductor(entry::TransPowrAAC; emissivity, absorptivity)
    return Conductor(;
        diameter = entry.outside_diameter,
        emissivity,
        absorptivity,
        resistance = (25u"°C" => entry.ac_resistance_25,
                      75u"°C" => entry.ac_resistance_75),
        heat_capacity = IEEE738Equations.heat_capacity((
            entry.mass => 955u"J/(kg*K)",  # IEEE 738 Table 7, aluminum
        )),
        stranding = Stranding(entry),
        name = "$(entry.code_word) ($(size_label(entry.size)) " *
               "$(first(entry.wires))-wire AAC)",
    )
end

# Read when the package is precompiled; a change to the file triggers recompilation.
const TRANSPOWR_AAC_FILE = joinpath(@__DIR__, "transpowr_aac.csv")
include_dependency(TRANSPOWR_AAC_FILE)
const TRANSPOWR_AAC = read_data_sheet(TRANSPOWR_AAC_FILE)

listed_conductors(::Type{TransPowrAAC}) = listed_codes(TRANSPOWR_AAC)
