# The conductors offered by the menus: every conductor on ConductorRating's data sheets,
# by family. The lists come from the sheets' rows as the package reads them.

const FAMILIES = ["AAC", "AAAC", "ACAR", "ACSR", "ACCC/TW"]

const SHEET_ROWS = Dict(
    "AAC" => ConductorRating.TRANSPOWR_AAC, "AAAC" => ConductorRating.TRANSPOWR_AAAC,
    "ACAR" => ConductorRating.TRANSPOWR_ACAR, "ACSR" => ConductorRating.TRANSPOWR_ACSR,
    "ACCC/TW" => ConductorRating.TRANSPOWR_ACCC)

# ACAR rows have no code word: they are named by size and stranding, "1024.5 24/13".
acar_name(row) = "$(row.size) $(row.aluminum_wires)/$(row.alloy_wires)"

"""
    conductor_names(family)

The conductors of a family's data sheet, as the menu lists them: code words, or size and
stranding for ACAR. The ACSR sheet's row without a code word cannot be chosen.
"""
function conductor_names(family)
    haskey(SHEET_ROWS, family) || throw(ArgumentError("unknown conductor family " *
        "$(repr(family)); expected one of $(join(FAMILIES, ", "))"))
    rows = SHEET_ROWS[family]
    family == "ACAR" && return [acar_name(r) for r in rows]
    return [r.code_word for r in rows if lowercase(r.code_word) != "-none-"]
end

function data_sheet_entry(family, name)
    family == "AAC" && return TransPowrAAC(name)
    family == "AAAC" && return TransPowrAAAC(name)
    family == "ACSR" && return TransPowrACSR(name)
    family == "ACCC/TW" && return TransPowrACCC(name)
    if family == "ACAR"
        parts = split(strip(name))
        length(parts) == 2 || throw(ArgumentError(
            "an ACAR conductor is named by size and stranding, such as \"1024.5 24/13\"; " *
            "got $(repr(name))"))
        return TransPowrACAR(; size = String(parts[1]), stranding = String(parts[2]))
    end
    throw(ArgumentError("unknown conductor family $(repr(family))"))
end

# The data sheet's rated strength. ACSR: the sheet's standard core, Class A galvanized
# steel (/GA2), as for the rest of its values.
rated_strength(entry::TransPowrACSR) = entry.rated_strength_ga2
rated_strength(entry) = entry.rated_strength

# Families whose heat capacity needs a specific heat the sheet does not give, and the
# keyword each `Conductor` method takes it by.
const SPECIFIC_HEAT_KEYWORD = Dict(
    "AAAC" => :specific_heat, "ACAR" => :alloy_specific_heat,
    "ACCC/TW" => :core_specific_heat)

"""
    line_conductor(family, name; emissivity, absorptivity, specific_heat, resistance_200)
        -> (; entry, conductor, notes)

The data-sheet conductor, with the resistance points IEEE 738 needs up to 200 °C. Above
100 °C, IEEE 738 interpolates between 25 °C and 200 °C (§4.4.6). The AAC, AAAC, ACAR and
ACSR sheets print 25 °C and 75 °C only, so when `resistance_200` is not given the
sheet's 25–75 °C line is extended to 200 °C, as ConductorRating does for ACCC/TW, and a
note says so. `notes` lists every value not printed on the sheet.
"""
function line_conductor(family, name; emissivity, absorptivity, specific_heat = nothing,
        resistance_200 = nothing)
    entry = data_sheet_entry(family, name)
    notes = String[]
    if specific_heat !== nothing && !haskey(SPECIFIC_HEAT_KEYWORD, family)
        throw(ArgumentError("$family takes its specific heat from IEEE 738 Table 7: " *
            "leave Specific heat empty"))
    end
    extra = haskey(SPECIFIC_HEAT_KEYWORD, family) && specific_heat !== nothing ?
        (SPECIFIC_HEAT_KEYWORD[family] => specific_heat,) : ()
    base = Conductor(entry; emissivity, absorptivity, extra...)
    points = Dict(ustrip(u"°C", T) => R for (T, R) in base.resistance)
    R25, R75 = points[25], points[75]
    if resistance_200 !== nothing
        R200 = resistance_200
        push!(notes, "Resistance at 200 °C: " *
            "$(format_number(ustrip(u"Ω/km", R200))) Ω/km, as entered (not on the " *
            "data sheet).")
    elseif haskey(points, 200)
        R200 = points[200]
        push!(notes, "Resistance at 200 °C: the sheet's 25–75 °C line extended, as " *
            "ConductorRating does for ACCC/TW (not printed on the sheet).")
    else
        R200 = R25 + (200 - 25) / (75 - 25) * (R75 - R25)
        push!(notes, "Resistance at 200 °C: the sheet's 25–75 °C line extended " *
            "($(format_number(ustrip(u"Ω/km", R200))) Ω/km); not printed on the sheet. " *
            "Give the manufacturer's value to replace it.")
    end
    base.heat_capacity === nothing && push!(notes, haskey(SPECIFIC_HEAT_KEYWORD, family) ?
        "No specific heat given: the emergency ratings are not computed." :
        "No heat capacity: the emergency ratings are not computed.")
    conductor = Conductor(; diameter = base.diameter, emissivity, absorptivity,
        resistance = (25u"°C" => R25, 75u"°C" => R75, 200u"°C" => R200),
        heat_capacity = base.heat_capacity, stranding = base.stranding, name = base.name)
    return (; entry, conductor, notes)
end
