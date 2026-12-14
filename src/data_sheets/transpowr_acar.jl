# ACAR conductors from one manufacturer's data sheet, with its values as published. The
# values are in transpowr_acar.csv, next to this file; see README.md there.

"""
    TransPowrACAR(; size, stranding)

An aluminum conductor, alloy-reinforced (ACAR: aluminum 1350-H19 wires around aluminum
alloy 6201-T81 wires) from General Cable's (now Prysmian's) *TransPowr ACAR Bare Overhead
Conductor (US)* data sheet. The sheet gives no code words, so a conductor is found by its
size in kcmil and its stranding, the numbers of aluminum and alloy wires, both as
printed:

```julia
acar = Conductor(TransPowrACAR(size = "1024.5", stranding = "24/13");
                 emissivity = 0.5, absorptivity = 0.5)
crosssection(TransPowrACAR(size = "1024.5", stranding = "24/13"))  # with Makie loaded
```

The sheet's 29 conductors run from 503.6 kcmil (15/4) to 2493 kcmil (54/37 and 72/19);
most sizes come in two strandings. All wires of a conductor have one diameter.

Fields, with the sheet's values and units:

- `size` in kcmil, as printed.
- `aluminum_wires`, `alloy_wires`: `count => wire diameter`.
- `area`, `aluminum_area`: cross-section, total and of the aluminum.
- `outside_diameter`.
- `mass`: per unit length (the sheet's "weight"); `aluminum_mass_percent`,
  `alloy_mass_percent`: each metal's share of it.
- `rated_strength`.
- `dc_resistance_20`: dc at 20 °C. `ac_resistance_25`, `ac_resistance_75`: 60 Hz, at
  25 °C and 75 °C. All for conductivities of 61.2% IACS for the aluminum and 52.5% IACS
  for the alloy (note 2).
- `ampacity`, `ampacity_e3x`: at 75 °C under the conditions of note 3, for a standard
  and an E3X-coated surface.
- `gmr`: geometric mean radius.
- `inductive_reactance`, `capacitive_reactance`: 60 Hz, at 1 ft radius (note 4). The sheet
  labels capacitive reactance in MΩ/kft; it is inversely proportional to length, so it is
  given here in MΩ⋅kft.

The tables do not say where the alloy wires lie. [`Stranding`](@ref) puts them in the
center, filling the layers from the center out, as the sheet says is typical. Where they
fill half a layer (15/4, 24/13, 48/13), they alternate with aluminum wires in it, as the
sheet's drawings of 15/4 and 24/13 show; 48/13 is not drawn.

!!! warning "Not verified"
    Nominal values transcribed from the data sheet, which states that they are subject to
    manufacturing tolerances. They are not verified for any particular line. Use the line
    owner's data where available.

Source: General Cable (Prysmian), "TransPowr ACAR Bare Overhead Conductor (US)", data
sheet, construction drawings, mechanical and electrical properties tables and notes 1–4,
tables dated 6/2018, PDF of September 2020,
<https://na.prysmian.com/sites/na.prysmian.com/files/media/documents/TransPowr%C2%AE%20ACAR%20Bare%20Overhead%20Conductor%20%28US%29.pdf>,
accessed 8 December 2026.
"""
struct TransPowrACAR{L,A,M,P,F,R,I,G,X,C}
    size::String
    aluminum_wires::Pair{Int,L}
    alloy_wires::Pair{Int,L}
    area::A
    aluminum_area::A
    outside_diameter::L
    mass::M
    aluminum_mass_percent::P
    alloy_mass_percent::P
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

Base.broadcastable(entry::TransPowrACAR) = Ref(entry)

"""
    TransPowrACAR(name)

The conductor named by its size and stranding as one string, such as `"1024.5 24/13"`, as
[`listed_conductors`](@ref) gives them.
"""
function TransPowrACAR(name::AbstractString)
    parts = split(strip(name))
    length(parts) == 2 || throw(ArgumentError("an ACAR conductor is named by its size " *
        "and stranding, such as \"1024.5 24/13\"; got $(repr(name))"))
    return TransPowrACAR(; size = String(parts[1]), stranding = String(parts[2]))
end

function TransPowrACAR(; size, stranding)
    if !(size isa AbstractString && stranding isa AbstractString)
        throw(ArgumentError("`size` and `stranding` must be strings as printed, such as " *
                            "`size = \"1024.5\", stranding = \"24/13\"`; got " *
                            "$(repr(size)) and $(repr(stranding))"))
    end
    label(row) = "$(row.aluminum_wires)/$(row.alloy_wires)"
    i = findfirst(row -> row.size == size && label(row) == stranding, TRANSPOWR_ACAR)
    if i === nothing
        conductors = join(("$(row.size) $(label(row))" for row in TRANSPOWR_ACAR), ", ")
        throw(ArgumentError("no ACAR of size $(repr(size)) with stranding " *
                            "$(repr(stranding)) in the TransPowr ACAR data sheet; it has " *
                            conductors))
    end
    return data_sheet_entry(TransPowrACAR, TRANSPOWR_ACAR[i])
end

# The entry for one row of the CSV, with units attached.
function data_sheet_entry(::Type{TransPowrACAR}, row)
    number(column, unit) = quantity(row, column, unit)
    inch, kft = u"inch", 1000u"ft"
    return TransPowrACAR(
        row.size,
        parse(Int, row.aluminum_wires) => number(:aluminum_wire_diameter_in, inch),
        parse(Int, row.alloy_wires) => number(:alloy_wire_diameter_in, inch),
        number(:area_total_in2, inch^2), number(:area_aluminum_in2, inch^2),
        number(:outside_diameter_in, inch),
        number(:weight_total_lb_per_kft, u"lb") / kft,
        number(:weight_aluminum_percent, u"percent"),
        number(:weight_alloy_percent, u"percent"),
        number(:rated_strength_lb, u"lbf"),
        number(:resistance_dc_20c_ohm_per_kft, u"Ω") / kft,
        number(:resistance_ac_25c_ohm_per_kft, u"Ω") / kft,
        number(:resistance_ac_75c_ohm_per_kft, u"Ω") / kft,
        number(:ampacity_75c_a, u"A"), number(:ampacity_75c_e3x_a, u"A"),
        number(:gmr_ft, u"ft"),
        number(:inductive_reactance_ohm_per_kft, u"Ω") / kft,
        number(:capacitive_reactance_megaohm_kft, u"MΩ") * kft,
    )
end

# Layers of 1, 6, 12, ... wires of one size. The alloy wires fill them from the center
# out, as the sheet says is typical; where they fill half a layer, they alternate with
# aluminum wires in it, as its drawings of 15/4 and 24/13 show.
function Stranding(entry::TransPowrACAR)
    (nAl, d), (nAlloy, dAlloy) = entry.aluminum_wires, entry.alloy_wires
    if dAlloy != d
        throw(ArgumentError("aluminum and alloy wires of different diameters ($d and " *
                            "$dAlloy) cannot be laid in shared layers"))
    end
    cannot_lay = ArgumentError("cannot lay $nAl aluminum and $nAlloy alloy wires in " *
                               "layers of 1, 6, 12, ... wires, each all alloy, all " *
                               "aluminum or alternating")
    counts = [1]
    while sum(counts) < nAl + nAlloy
        push!(counts, 6 * length(counts))
    end
    sum(counts) == nAl + nAlloy || throw(cannot_lay)
    layers = []
    remaining = nAlloy  # alloy wires not yet laid
    for n in counts
        k = min(remaining, n)  # alloy wires in this layer
        remaining -= k
        material = k == n ? :aluminum_alloy : k == 0 ? :aluminum :
                   2k == n ? (:aluminum_alloy, :aluminum) : throw(cannot_lay)
        push!(layers, (material = material, count = (n,), diameter = d))
    end
    return Stranding(wires = layers)
end

"""
    Conductor(entry::TransPowrACAR; emissivity, absorptivity, alloy_specific_heat = nothing)

The [`Conductor`](@ref) described by an ACAR data-sheet entry: its outside diameter; its
60 Hz ac resistance at 25 °C and 75 °C; its [`Stranding`](@ref); and a name such as
`"1024.5 kcmil 24/13 ACAR"`.

Emissivity and absorptivity depend on the surface (IEEE 738 §5.4), so they must be given;
the sheet's ampacities assume 0.5 for both. The sheet gives no resistance at 200 °C, so
ratings and temperatures above 100 °C throw (IEEE 738 §4.4.6).

IEEE 738 Table 7 gives the specific heat of aluminum (955 J/(kg⋅°C)) but none for
aluminum alloy, and the data sheet gives none, so the conductor has a heat capacity only
if `alloy_specific_heat` (e.g. J/(kg⋅°C)) is given, from the conductor manufacturer as
§4.4.7 directs. The heat capacity is then the aluminum mass times 955 J/(kg⋅°C) plus the
alloy mass times `alloy_specific_heat`, with each mass the sheet's total mass times that
metal's percentage by weight. Without it, [`transient_temperature`](@ref) and
[`transient_rating`](@ref) throw.
"""
function Conductor(entry::TransPowrACAR; emissivity, absorptivity,
                   alloy_specific_heat = nothing)
    heat_capacity = nothing
    if alloy_specific_heat !== nothing
        require_dimension("alloy_specific_heat", alloy_specific_heat, u"J/(kg*K)")
        heat_capacity = IEEE738Equations.heat_capacity((
            entry.mass * entry.aluminum_mass_percent => 955u"J/(kg*K)",  # Table 7
            entry.mass * entry.alloy_mass_percent => alloy_specific_heat,
        ))
    end
    nAl, nAlloy = first(entry.aluminum_wires), first(entry.alloy_wires)
    return Conductor(;
        diameter = entry.outside_diameter,
        emissivity,
        absorptivity,
        resistance = (25u"°C" => entry.ac_resistance_25,
                      75u"°C" => entry.ac_resistance_75),
        heat_capacity,
        stranding = Stranding(entry),
        name = "$(size_label(entry.size)) $nAl/$nAlloy ACAR",
    )
end

# Read when the package is precompiled; a change to the file triggers recompilation.
const TRANSPOWR_ACAR_FILE = joinpath(@__DIR__, "transpowr_acar.csv")
include_dependency(TRANSPOWR_ACAR_FILE)
const TRANSPOWR_ACAR = read_data_sheet(TRANSPOWR_ACAR_FILE)

listed_conductors(::Type{TransPowrACAR}) = [string(row.size, " ", row.aluminum_wires,
    "/", row.alloy_wires) for row in TRANSPOWR_ACAR]
