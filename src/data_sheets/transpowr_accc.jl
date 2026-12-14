# ACCC/TW conductors from one manufacturer's data sheet, with its values as published. The
# values are in transpowr_accc.csv, next to this file; see README.md there.

"""
    TransPowrACCC(code_word)

An aluminum conductor, composite core, with trapezoidal wires (ACCC/TW) from General
Cable's (now Prysmian's) *TransPowr ACCC/TW Bare Overhead Conductor (Canada)* data sheet,
found by its code word without the sheet's "/ACCC/TW", such as `"Drake"` for
Drake/ACCC/TW, without regard to case. Pass it to [`Conductor`](@ref), which needs the
surface properties the sheet does not give, or to [`Stranding`](@ref) or
[`crosssection`](@ref):

```julia
drake = Conductor(TransPowrACCC("Drake"); emissivity = 0.5, absorptivity = 0.5)
crosssection(TransPowrACCC("Drake"))  # with a Makie backend loaded
```

The sheet's 29 code words run from Oceanside (383 kcmil, 18 wires; formerly
Ostrich/ACCC/TW) to Bluebird (2741 kcmil, 33 wires). Each has two or three layers of
trapezoidal wires of annealed aluminum 1350 around one rod of carbon and glass fiber
composite. ACCC is a registered trademark of CTC Global.

Fields, with the sheet's values and units:

- `code_word`; `former_code_word`, or `nothing`; `size` in kcmil, as printed;
  `equivalent_acsr_size` in kcmil, as printed, or `nothing` where the sheet gives none.
- `aluminum_wires`: the number of trapezoidal aluminum wires.
- `core_diameter`: outside diameter of the composite core.
- `area`, `aluminum_area`: cross-section, total and of the aluminum.
- `outside_diameter`: as printed in the electrical table, to 0.001 in up to 0.990 in and
  to 0.01 in above.
- `mass`, `aluminum_mass`, `core_mass`: per unit length (the sheet's "weight"; note 2).
- `rated_strength`, `rated_strength_uls`: with the standard core and with the
  extra-high-strength ULS core, or `nothing` where the sheet gives none.
- `dc_resistance_20`: dc at 20 °C. `ac_resistance_25`, `ac_resistance_75`: 60 Hz, at
  25 °C and 75 °C. All for a conductivity of 63.0% IACS, ignoring the core (note 3).
- `ampacity`, `ampacity_e3x`: at 75 °C; `ampacity_180`, `ampacity_180_e3x`: at 180 °C;
  under the conditions of note 4, for a standard and an E3X-coated surface.
- `gmr`: geometric mean radius.
- `inductive_reactance`, `capacitive_reactance`: 60 Hz, at 1 ft radius (note 5). The sheet
  labels capacitive reactance in MΩ/kft; it is inversely proportional to length, so it is
  given here in MΩ⋅kft.

The tables do not give the wires in each layer. [`Stranding`](@ref) takes them from the
sheet's drawings of each construction: 6 and 10 wires for 16/1, 7 and 11 for 18/1, 8 and
12 for 20/1, 6, 10 and 14 for 30/1, and 7, 11 and 15 for 33/1. The drawing of the 36/1
construction, used only by Falcon, does not show its layers consistently, so Falcon has
no stranding. The sheet gives no layer thicknesses; its drawings show the layers equally
thick, so they share the space between the core and the outside diameter equally.

!!! warning "Not verified"
    Nominal values transcribed from the data sheet, which states that they are subject to
    manufacturing tolerances. They are not verified for any particular line. Use the line
    owner's data where available.

Source: General Cable (Prysmian), "TransPowr ACCC/TW Bare Overhead Conductor (Canada)",
data sheet, construction drawings, mechanical and electrical properties tables and notes
1–5, tables dated 6/2018, PDF of September 2020,
<https://na.prysmian.com/sites/na.prysmian.com/files/media/documents/TransPowr%C2%AE%20ACCC%C2%AE-TW%20Bare%20Overhead%20Conductor%20%28Canada%29.pdf>,
accessed 7 December 2026.
"""
struct TransPowrACCC{N,E,L,A,M,F,U,R,I,G,X,C}
    code_word::String
    former_code_word::N
    size::String
    equivalent_acsr_size::E
    aluminum_wires::Int
    core_diameter::L
    area::A
    aluminum_area::A
    outside_diameter::L
    mass::M
    aluminum_mass::M
    core_mass::M
    rated_strength::F
    rated_strength_uls::U
    dc_resistance_20::R
    ac_resistance_25::R
    ac_resistance_75::R
    ampacity::I
    ampacity_e3x::I
    ampacity_180::I
    ampacity_180_e3x::I
    gmr::G
    inductive_reactance::X
    capacitive_reactance::C
end

Base.broadcastable(entry::TransPowrACCC) = Ref(entry)

function TransPowrACCC(code_word::AbstractString)
    row = find_code_word(TRANSPOWR_ACCC, code_word, "TransPowr ACCC/TW")
    return data_sheet_entry(TransPowrACCC, row)
end

# The entry for one row of the CSV, with units attached. The sheet prints "—" where it
# gives no value, and most rows have no former code word.
function data_sheet_entry(::Type{TransPowrACCC}, row)
    number(column, unit) = quantity(row, column, unit)
    given(column) = row[column] in ("", "—") ? nothing : row[column]
    inch, kft = u"inch", 1000u"ft"
    uls = given(:rated_strength_uls_lb)
    return TransPowrACCC(
        row.code_word, given(:former_code_word), row.size, given(:equivalent_acsr_size),
        parse(Int, row.aluminum_wires), number(:core_diameter_in, inch),
        number(:area_total_in2, inch^2), number(:area_aluminum_in2, inch^2),
        number(:outside_diameter_in, inch),
        number(:weight_total_lb_per_kft, u"lb") / kft,
        number(:weight_aluminum_lb_per_kft, u"lb") / kft,
        number(:weight_core_lb_per_kft, u"lb") / kft,
        number(:rated_strength_lb, u"lbf"),
        uls === nothing ? nothing : parse(Float64, uls) * u"lbf",
        number(:resistance_dc_20c_ohm_per_kft, u"Ω") / kft,
        number(:resistance_ac_25c_ohm_per_kft, u"Ω") / kft,
        number(:resistance_ac_75c_ohm_per_kft, u"Ω") / kft,
        number(:ampacity_75c_a, u"A"), number(:ampacity_75c_e3x_a, u"A"),
        number(:ampacity_180c_a, u"A"), number(:ampacity_180c_e3x_a, u"A"),
        number(:gmr_ft, u"ft"),
        number(:inductive_reactance_ohm_per_kft, u"Ω") / kft,
        number(:capacitive_reactance_megaohm_kft, u"MΩ") * kft,
    )
end

# Wires in each aluminum layer, center out, by the number of aluminum wires, from the
# sheet's construction drawings. Its drawing of the 36/1 construction does not show the
# layers consistently, so it is left out.
const TRANSPOWR_ACCC_LAYERS = Dict(16 => (6, 10), 18 => (7, 11), 20 => (8, 12),
                                   30 => (6, 10, 14), 33 => (7, 11, 15))

function Stranding(entry::TransPowrACCC)
    n = entry.aluminum_wires
    if !haskey(TRANSPOWR_ACCC_LAYERS, n)
        throw(ArgumentError("the data sheet's drawing of the $n/1 ACCC/TW construction " *
                            "does not show its layers consistently, so " *
                            "$(entry.code_word) has no stranding"))
    end
    counts = TRANSPOWR_ACCC_LAYERS[n]
    # The sheet gives no layer thicknesses; its drawings show the layers equally thick.
    t = (entry.outside_diameter - entry.core_diameter) / 2 / length(counts)
    return Stranding(wires = (
        (material = :composite, count = 1, diameter = entry.core_diameter),
        (material = :aluminum, count = counts, thickness = t),
    ))
end

"""
    Conductor(entry::TransPowrACCC; emissivity, absorptivity, core_specific_heat = nothing)

The [`Conductor`](@ref) described by an ACCC/TW data-sheet entry: its outside diameter;
its 60 Hz ac resistance at 25 °C, 75 °C and 200 °C; its [`Stranding`](@ref), except for
Falcon (see [`TransPowrACCC`](@ref)); and a name such as
`"Drake (1026 kcmil 18/1 ACCC/TW)"`.

Emissivity and absorptivity depend on the surface (IEEE 738 §5.4), so they must be given;
the sheet's ampacities assume 0.5 for both.

The sheet rates ACCC/TW at up to 180 °C but prints resistance at 25 °C and 75 °C only,
and IEEE 738 interpolates between 25 °C and 200 °C above 100 °C (§4.4.6). The
resistance at 200 °C is therefore not from the sheet: it extends the line through the
sheet's two values, with ``R_T`` the resistance at ``T`` °C:

```math
R_{200} = R_{25} + \\frac{200 - 25}{75 - 25} \\left(R_{75} - R_{25}\\right)
```

IEEE 738's own §4.6.3 example makes the same assumption for Drake ACSR. With it, the
package reproduces the sheet's 180 °C ampacities, standard and E3X, to within 0.8% for
every conductor. Resistance rises a little faster than linearly with
temperature (IEEE 738 §4.4.6.1), so an extended line slightly understates resistance
above 75 °C and slightly overstates the rating. Where the manufacturer gives a resistance
at 200 °C, build a [`Conductor`](@ref) from the entry's fields with that value instead.

IEEE 738 Table 7 gives the specific heat of aluminum (955 J/(kg⋅°C)) but none for the
composite core, and the data sheet gives none, so the conductor has a heat capacity only
if `core_specific_heat` (e.g. J/(kg⋅°C)) is given, from the conductor manufacturer as
§4.4.7 directs. The heat capacity is then the aluminum mass times 955 J/(kg⋅°C) plus the
core mass times `core_specific_heat`. Without it, [`transient_temperature`](@ref) and
[`transient_rating`](@ref) throw.
"""
function Conductor(entry::TransPowrACCC; emissivity, absorptivity,
                   core_specific_heat = nothing)
    heat_capacity = nothing
    if core_specific_heat !== nothing
        require_dimension("core_specific_heat", core_specific_heat, u"J/(kg*K)")
        heat_capacity = IEEE738Equations.heat_capacity((
            entry.aluminum_mass => 955u"J/(kg*K)",  # IEEE 738 Table 7, aluminum
            entry.core_mass => core_specific_heat,
        ))
    end
    # Not printed on the sheet: its 25–75 °C line extended to 200 °C, which IEEE 738
    # §4.4.6 needs above 100 °C. The sheet's 180 °C ampacities agree with it.
    R25, R75 = entry.ac_resistance_25, entry.ac_resistance_75
    R200 = R25 + (200 - 25) / (75 - 25) * (R75 - R25)
    n = entry.aluminum_wires
    return Conductor(;
        diameter = entry.outside_diameter,
        emissivity,
        absorptivity,
        resistance = (25u"°C" => R25, 75u"°C" => R75, 200u"°C" => R200),
        heat_capacity,
        stranding = haskey(TRANSPOWR_ACCC_LAYERS, n) ? Stranding(entry) : nothing,
        name = "$(entry.code_word) ($(size_label(entry.size)) $n/1 ACCC/TW)",
    )
end

# Read when the package is precompiled; a change to the file triggers recompilation.
const TRANSPOWR_ACCC_FILE = joinpath(@__DIR__, "transpowr_accc.csv")
include_dependency(TRANSPOWR_ACCC_FILE)
const TRANSPOWR_ACCC = read_data_sheet(TRANSPOWR_ACCC_FILE)

listed_conductors(::Type{TransPowrACCC}) = listed_codes(TRANSPOWR_ACCC)
