# AAAC conductors from one manufacturer's data sheet, with its values as published. The
# values are in transpowr_aaac.csv, next to this file; see README.md there.

"""
    TransPowrAAAC(code_word)

An all-aluminum-alloy conductor (AAAC, alloy 6201-T81) from General Cable's (now
Prysmian's) *TransPowr AAAC Bare Overhead Conductor (US)* data sheet, found by its code
word, such as `"Greeley"`, without regard to case. Pass it to [`Conductor`](@ref), which
needs the surface properties the sheet does not give, or to [`Stranding`](@ref) or
[`crosssection`](@ref):

```julia
greeley = Conductor(TransPowrAAAC("Greeley"); emissivity = 0.5, absorptivity = 0.5)
crosssection(TransPowrAAAC("Greeley"))  # with a Makie backend loaded
```

The sheet's 14 code words run from Akron (30.6 kcmil, 7 wires) to Greeley (927.2 kcmil,
37 wires). Each has the outside diameter of an ACSR conductor (note 2), and its alloy
meets both 6101-T81 and 6201-T81 (note 1).

Fields, with the sheet's values and units:

- `code_word`; `size` in kcmil, as printed; `equivalent_acsr_size`, the ACSR of equal
  diameter, as printed (such as `"795.0 (Drake)"`); `equivalent_aac_size`, the AAC of
  about equal resistance (note 3); `class`, the stranding class: `"A"`, `"AA"` or
  `"A, AA"`.
- `wires`: `count => wire diameter`.
- `area`: cross-section.
- `outside_diameter`.
- `mass`: per unit length (the sheet's "weight").
- `rated_strength`.
- `dc_resistance_20`: dc at 20 °C. `ac_resistance_25`, `ac_resistance_75`: 60 Hz, at
  25 °C and 75 °C. All for a conductivity of 52.5% IACS (note 4).
- `ampacity`, `ampacity_e3x`: at 75 °C under the conditions of note 5, for a standard
  and an E3X-coated surface.
- `gmr`: geometric mean radius.
- `inductive_reactance`, `capacitive_reactance`: 60 Hz, at 1 ft radius (note 6). The sheet
  labels capacitive reactance in MΩ/kft; it is inversely proportional to length, so it is
  given here in MΩ⋅kft.

!!! warning "Not verified"
    Nominal values transcribed from the data sheet, which states that they are subject to
    manufacturing tolerances. They are not verified for any particular line. Use the line
    owner's data where available.

Source: General Cable (Prysmian), "TransPowr AAAC Bare Overhead Conductor (US)", data
sheet, mechanical and electrical properties tables and notes 1–6, PDF of September 2020,
<https://na.prysmian.com/sites/na.prysmian.com/files/media/documents/TransPowr%C2%AE%20AAAC%20Bare%20Overhead%20Conductor%20%28US%29.pdf>,
accessed 7 December 2026.
"""
struct TransPowrAAAC{L,A,M,F,R,I,G,X,C}
    code_word::String
    size::String
    equivalent_acsr_size::String
    equivalent_aac_size::String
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

Base.broadcastable(entry::TransPowrAAAC) = Ref(entry)

function TransPowrAAAC(code_word::AbstractString)
    row = find_code_word(TRANSPOWR_AAAC, code_word, "TransPowr AAAC")
    return data_sheet_entry(TransPowrAAAC, row)
end

# The entry for one row of the CSV, with units attached.
function data_sheet_entry(::Type{TransPowrAAAC}, row)
    number(column, unit) = quantity(row, column, unit)
    inch, kft = u"inch", 1000u"ft"
    return TransPowrAAAC(
        row.code_word, row.size, row.equivalent_acsr_size, row.equivalent_aac_size,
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

Stranding(entry::TransPowrAAAC) = Stranding(wires = (
    (material = :aluminum_alloy, count = first(entry.wires), diameter = last(entry.wires)),
))

"""
    Conductor(entry::TransPowrAAAC; emissivity, absorptivity, specific_heat = nothing)

The [`Conductor`](@ref) described by an AAAC data-sheet entry: its outside diameter; its
60 Hz ac resistance at 25 °C and 75 °C; its [`Stranding`](@ref); and a name such as
`"Greeley (927.2 kcmil 37-wire AAAC)"`.

Emissivity and absorptivity depend on the surface (IEEE 738 §5.4), so they must be given;
the sheet's ampacities assume 0.5 for both. The sheet gives no resistance at 200 °C, so
ratings and temperatures above 100 °C throw (IEEE 738 §4.4.6).

IEEE 738 Table 7 gives no specific heat for aluminum alloy, and the data sheet gives none,
so the conductor has a heat capacity only if `specific_heat` (e.g. J/(kg⋅°C)) is given,
from the conductor manufacturer as §4.4.7 directs. It is multiplied by the sheet's mass.
Without it, [`transient_temperature`](@ref) and [`transient_rating`](@ref) throw.
"""
function Conductor(entry::TransPowrAAAC; emissivity, absorptivity, specific_heat = nothing)
    heat_capacity = nothing
    if specific_heat !== nothing
        require_dimension("specific_heat", specific_heat, u"J/(kg*K)")
        heat_capacity = IEEE738Equations.heat_capacity((entry.mass => specific_heat,))
    end
    return Conductor(;
        diameter = entry.outside_diameter,
        emissivity,
        absorptivity,
        resistance = (25u"°C" => entry.ac_resistance_25,
                      75u"°C" => entry.ac_resistance_75),
        heat_capacity,
        stranding = Stranding(entry),
        name = "$(entry.code_word) ($(size_label(entry.size)) " *
               "$(first(entry.wires))-wire AAAC)",
    )
end

# Read when the package is precompiled; a change to the file triggers recompilation.
const TRANSPOWR_AAAC_FILE = joinpath(@__DIR__, "transpowr_aaac.csv")
include_dependency(TRANSPOWR_AAAC_FILE)
const TRANSPOWR_AAAC = read_data_sheet(TRANSPOWR_AAAC_FILE)

listed_conductors(::Type{TransPowrAAAC}) = listed_codes(TRANSPOWR_AAAC)
