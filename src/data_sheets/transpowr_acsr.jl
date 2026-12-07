# ACSR conductors from one manufacturer's data sheet, with its values as published. The
# values are in transpowr_acsr.csv, next to this file; see README.md there.

"""
    TransPowrACSR(code_word)

An ACSR conductor from General Cable's (now Prysmian's) *TransPowr ACSR Bare Overhead
Conductor (US)* data sheet, found by its code word, such as `"Drake"`, without regard to
case. Pass it to [`Conductor`](@ref), which needs the surface properties the sheet does
not give:

```julia
drake = Conductor(TransPowrACSR("Drake"); emissivity = 0.5, absorptivity = 0.5)
```

The sheet's 124 code words run from Turkey (#6 AWG, 6/1) to Joree (2515 kcmil, 76/19) and
denote a regular-strength Class A galvanized steel core (/GA2). Its one row without a code
word (1351.5 kcmil 48/7) is in the data but cannot be looked up.

Fields, with the sheet's values and units:

- `code_word`; `size`, as printed (AWG, such as `"#6"` or `"4/0"`, or kcmil);
  `high_strength_stranding`, true for the rows of the sheet's high-strength-stranding
  tables.
- `aluminum_wires`, `steel_wires`: each `count => wire diameter`.
- `area`, `aluminum_area`: cross-section, total and of the aluminum.
- `outside_diameter`.
- `mass`, `aluminum_mass`, `steel_mass`: per unit length (the sheet's "weight").
- `aluminum_mass_percent`, `steel_mass_percent`.
- `rated_strength_ga2`, `rated_strength_ga3`, `rated_strength_ga5`: with regular-, high-
  and ultra-high-strength steel cores.
- `dc_resistance_20`: dc at 20 °C. `ac_resistance_25`, `ac_resistance_75`: 60 Hz, at
  25 °C and 75 °C; for one- and three-layer designs they approximate the core's
  magnetization (note 3).
- `ampacity`, `ampacity_e3x`: at 75 °C under the conditions of note 4, for a standard
  and an E3X-coated surface.
- `gmr`: geometric mean radius.
- `inductive_reactance`, `capacitive_reactance`: 60 Hz, at 1 ft radius (note 5). The sheet
  labels capacitive reactance in MΩ/kft; it is inversely proportional to length, so it is
  given here in MΩ⋅kft.

!!! warning "Not verified"
    Nominal values transcribed from the data sheet, which states that they are subject to
    manufacturing tolerances. They are not verified for any particular line. Use the line
    owner's data where available.

Source: General Cable (Prysmian), "TransPowr ACSR Bare Overhead Conductor (US)", data
sheet, mechanical and electrical properties tables and notes 1–5, PDF of September 2020,
<https://na.prysmian.com/sites/na.prysmian.com/files/media/documents/TransPowr%C2%AE%20ACSR%20Bare%20Overhead%20Conductor%20%28US%29.pdf>,
accessed 6 December 2026.
"""
struct TransPowrACSR{L,A,M,P,F,R,I,G,X,C}
    code_word::String
    size::String
    high_strength_stranding::Bool
    aluminum_wires::Pair{Int,L}
    steel_wires::Pair{Int,L}
    area::A
    aluminum_area::A
    outside_diameter::L
    mass::M
    aluminum_mass::M
    steel_mass::M
    aluminum_mass_percent::P
    steel_mass_percent::P
    rated_strength_ga2::F
    rated_strength_ga3::F
    rated_strength_ga5::F
    dc_resistance_20::R
    ac_resistance_25::R
    ac_resistance_75::R
    ampacity::I
    ampacity_e3x::I
    gmr::G
    inductive_reactance::X
    capacitive_reactance::C
end

Base.broadcastable(entry::TransPowrACSR) = Ref(entry)

function TransPowrACSR(code_word::AbstractString)
    if lowercase(code_word) == "-none-"
        throw(ArgumentError("the TransPowr ACSR data sheet's row \"-None-\" " *
                            "(1351.5 kcmil 48/7) has no code word to look up"))
    end
    i = findfirst(row -> lowercase(row.code_word) == lowercase(code_word), TRANSPOWR_ACSR)
    if i === nothing
        code_words = join((row.code_word for row in TRANSPOWR_ACSR
                           if row.code_word != "-None-"), ", ")
        throw(ArgumentError("no code word $(repr(code_word)) in the TransPowr ACSR data " *
                            "sheet; it has $code_words"))
    end
    return data_sheet_entry(TRANSPOWR_ACSR[i])
end

# The entry for one row of the CSV, with units attached.
function data_sheet_entry(row)
    number(column, unit) = parse(Float64, row[column]) * unit
    inch, kft = u"inch", 1000u"ft"
    return TransPowrACSR(
        row.code_word, row.size, parse(Bool, row.high_strength_stranding),
        parse(Int, row.aluminum_wires) => number(:aluminum_wire_diameter_in, inch),
        parse(Int, row.steel_wires) => number(:steel_wire_diameter_in, inch),
        number(:area_total_in2, inch^2), number(:area_aluminum_in2, inch^2),
        number(:outside_diameter_in, inch),
        number(:weight_total_lb_per_kft, u"lb") / kft,
        number(:weight_aluminum_lb_per_kft, u"lb") / kft,
        number(:weight_steel_lb_per_kft, u"lb") / kft,
        number(:weight_aluminum_percent, u"percent"),
        number(:weight_steel_percent, u"percent"),
        number(:rated_strength_ga2_lb, u"lbf"), number(:rated_strength_ga3_lb, u"lbf"),
        number(:rated_strength_ga5_lb, u"lbf"),
        number(:resistance_dc_20c_ohm_per_kft, u"Ω") / kft,
        number(:resistance_ac_25c_ohm_per_kft, u"Ω") / kft,
        number(:resistance_ac_75c_ohm_per_kft, u"Ω") / kft,
        number(:ampacity_75c_a, u"A"), number(:ampacity_75c_e3x_a, u"A"),
        number(:gmr_ft, u"ft"),
        number(:inductive_reactance_ohm_per_kft, u"Ω") / kft,
        number(:capacitive_reactance_megaohm_kft, u"MΩ") * kft,
    )
end

"""
    Conductor(entry::TransPowrACSR; emissivity, absorptivity)

The [`Conductor`](@ref) described by a data-sheet entry: its outside diameter; its 60 Hz
ac resistance at 25 °C and 75 °C; its heat capacity, from the masses of aluminum and of
steel and their specific heats in IEEE 738 Table 7 (955 J/(kg⋅°C) for aluminum, 476 for
galvanized steel, as the sheet's note 1 gives a galvanized core); its [`Stranding`](@ref);
and a name such as `"Drake (795.0 kcmil 26/7 ACSR)"`.

Emissivity and absorptivity depend on the surface (IEEE 738 §5.4), so they must be given;
the sheet's ampacities assume 0.5 for both. The sheet gives no resistance at 200 °C, so
ratings and temperatures above 100 °C throw (IEEE 738 §4.4.6).
"""
function Conductor(entry::TransPowrACSR; emissivity, absorptivity)
    nAl, dAl = entry.aluminum_wires
    nSt, dSt = entry.steel_wires
    size = startswith(entry.size, "#") || occursin('/', entry.size) ?
        "$(entry.size) AWG" : "$(entry.size) kcmil"
    return Conductor(;
        diameter = entry.outside_diameter,
        emissivity,
        absorptivity,
        resistance = (25u"°C" => entry.ac_resistance_25, 75u"°C" => entry.ac_resistance_75),
        heat_capacity = IEEE738Equations.heat_capacity((
            entry.aluminum_mass => 955u"J/(kg*K)",  # IEEE 738 Table 7, aluminum
            entry.steel_mass => 476u"J/(kg*K)",     # Table 7, galvanized steel
        )),
        stranding = Stranding(wires = (
            (material = :steel, count = nSt, diameter = dSt),
            (material = :aluminum, count = nAl, diameter = dAl),
        )),
        name = "$(entry.code_word) ($size $nAl/$nSt ACSR)",
    )
end

# Rows of a data-sheet CSV as named tuples of strings, keyed by its header. The files are
# written for this package, without quoted fields, so splitting at commas suffices.
function read_data_sheet(path)
    lines = filter(!isempty, readlines(path))
    header = Tuple(Symbol.(split(first(lines), ',')))
    return map(lines[2:end]) do line
        fields = String.(split(line, ','))
        if length(fields) != length(header)
            throw(ArgumentError("$path: expected $(length(header)) fields, got " *
                                "$(length(fields)) in $(repr(line))"))
        end
        NamedTuple{header}(Tuple(fields))
    end
end

# Read when the package is precompiled; a change to the file triggers recompilation.
const TRANSPOWR_ACSR_FILE = joinpath(@__DIR__, "transpowr_acsr.csv")
include_dependency(TRANSPOWR_ACSR_FILE)
const TRANSPOWR_ACSR = read_data_sheet(TRANSPOWR_ACSR_FILE)
