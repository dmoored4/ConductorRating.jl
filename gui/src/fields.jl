# The study's inputs, declared once: each field's key, label, type, units and notes.
# The form (view.jl), the checks (`read_study`) and the report are all built from these.
# Inputs are stored as text, as in the report's TOML: a quantity is "35 °C".

# `note` and `info` explain the field, behind the ⓘ by its label. A field with `more` is
# seldom changed: the form folds it under its group's "More", which states its value.
field(key, label, type; options = String[], note = "", optional = false, info = "",
    more = false) = (; key, label, type, options, note, optional, info, more)

text_field(key, label; kw...) = field(key, label, :text; kw...)
number_field(key, label; kw...) = field(key, label, :number; kw...)
quantity_field(key, label, units; kw...) =
    field(key, label, :quantity; options = units, kw...)
choice_field(key, label, choices; kw...) =
    field(key, label, :choice; options = choices, kw...)
unit_field(key, label, units; kw...) = field(key, label, :unit; options = units, kw...)
# A slider from 0 (low certainty, the widest spread) to 10 (the value is exact).
certainty_field(key, label; kw...) = field(key, label, :certainty; kw...)
# A code word (or ACAR size and stranding) from the data sheet of the line's family.
conductor_field(key, label; kw...) = field(key, label, :conductor; kw...)

const TEMPERATURE_UNITS = ["°C", "°F"]
const SPEED_UNITS = ["m/s", "km/hr", "mi/hr", "ft/s"]
const ANGLE_UNITS = ["°"]
const HOUR_UNITS = ["hr"]
const DURATION_UNITS = ["minute", "hr", "s"]
const LENGTH_UNITS = ["m", "ft"]
const DISTANCE_UNITS = ["km", "m", "mi", "ft"]
const VOLTAGE_UNITS = ["kV"]
const CURRENT_UNITS = ["A", "kA"]
const POWER_UNITS = ["MV*A", "kV*A"]
const MODULUS_UNITS = ["GPa", "psi"]
const SPECIFIC_HEAT_UNITS = ["J/(kg*K)"]
const RESISTANCE_UNITS = ["Ω/km", "Ω/mi", "Ω/ft"]

# Shown with the choice of ratings in current or power, and under the results table.
const POWER_NOTE = "Power is three-phase apparent power (MVA): √3 × voltage × current × " *
    "conductors per phase. Real power is MW = MVA × power factor (at 0.95, 100 MVA " *
    "carries 95 MW); the power factor is the system's, not the conductor's."

const NUMBER = raw"[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?"
const NUMBER_AND_UNIT = Regex("^\\s*($NUMBER)\\s*(.*?)\\s*\$")

"""
    split_value(text) -> (number, unit)

The number and the unit of a stored quantity ("35 °C" gives "35" and "°C"). Text that is
not a number and a unit is returned whole as the number, with no unit.
"""
function split_value(text)
    m = match(NUMBER_AND_UNIT, text)
    m !== nothing && return (String(m[1]), String(m[2]))
    return (String(strip(text)), "")
end

"""
    split_quantity(field, text) -> (number, unit)

The number and the unit in a quantity's box and menu. Unlike `split_value`, it also finds
the unit beside text that is no number: "abc ft" gives "abc" and "ft", and " ft", a unit
chosen before its number is typed, gives "" and "ft".
"""
function split_quantity(field, text)
    number, unit = split_value(text)
    isempty(unit) || return (number, unit)
    i = findfirst(u -> endswith(text, " " * u), field.options)
    i === nothing && return (number, "")
    return (String(strip(chopsuffix(text, " " * field.options[i]))), field.options[i])
end

# Whether an input is not given: no text, or a quantity with a unit only.
is_blank(field, value) = value === nothing || value isa AbstractString &&
    isempty(strip(field.type === :quantity ? first(split_quantity(field, value)) : value))

join_value(number, unit) = isempty(unit) ? String(strip(number)) :
    string(strip(number), " ", unit)

parse_unit(text) = try
    Unitful.uparse(text)
catch
    throw(ArgumentError("unknown unit $(repr(text))"))
end

error_message(err) = err isa ArgumentError ? err.msg :
    err isa DomainError ? string(err.msg, " (got ", err.val, ")") : sprint(showerror, err)

format_number(x) = replace(string(round(Float64(x); sigdigits = 6)), r"\.0(?=e|$)" => "")

pretty_unit(code) = replace(code, "*" => "·", "^2" => "²", "^3" => "³")

# A quantity typed as text, in a unit of the field's dimension.
function parse_quantity(text, field, place)
    number, unit = split_value(text)
    value = tryparse(Float64, number)
    value === nothing && throw(ArgumentError(
        "$place: $(field.label) must be a number and a unit, such as " *
        "\"1 $(first(field.options))\"; got $(repr(text))"))
    isempty(unit) && throw(ArgumentError(
        "$place: $(field.label) needs a unit, such as $(first(field.options)); " *
        "got $(repr(text))"))
    u = parse_unit(unit)
    dimension(u) == dimension(parse_unit(first(field.options))) || throw(ArgumentError(
        "$place: $(field.label) must be in a unit like $(first(field.options)); got $unit"))
    return value * u
end

"""
    convert_value(text, unit)

A stored quantity in another unit: `convert_value("35 °C", "°F")` gives "95 °F".
"""
function convert_value(text, unit)
    number, from = split_value(text)
    value = tryparse(Float64, number)
    (value === nothing || isempty(from)) && return join_value(number, unit)
    converted = ustrip(parse_unit(unit), value * parse_unit(from))
    return join_value(format_number(converted), unit)
end

"""
    parse_field(field, value, place)

The value of one input, checked: a quantity, a number, a choice or text, or `nothing`
for an optional input not given. `place` names where it is, for the error message.
"""
function parse_field(field, value, place)
    if is_blank(field, value)
        field.optional && return nothing
        throw(ArgumentError("$place: $(field.label) is missing"))
    end
    type = field.type
    if type === :quantity
        return parse_quantity(string(value), field, place)
    elseif type === :number
        x = value isa Real ? value : tryparse(Float64, strip(string(value)))
        x === nothing && throw(ArgumentError(
            "$place: $(field.label) must be a number; got $(repr(value))"))
        return Float64(x)
    elseif type === :certainty
        x = value isa Real ? value : tryparse(Float64, strip(string(value)))
        (x === nothing || !isinteger(x) || !(0 <= x <= 10)) && throw(ArgumentError(
            "$place: $(field.label) must be a whole number from 0 (low) to 10 (exact); " *
            "got $(repr(value))"))
        return Int(x)
    elseif type in (:choice, :unit)
        text = string(value)
        text in field.options || throw(ArgumentError(
            "$place: $(field.label) must be one of $(join(field.options, ", ")); " *
            "got $(repr(text))"))
        return text
    else
        return String(strip(string(value)))
    end
end

# Every field of `fields` read from `inputs`, as a named tuple by key.
function parse_fields(fields, inputs, place)
    values = [Symbol(f.key) => parse_field(f, get(inputs, f.key, nothing), place)
              for f in fields]
    return (; values...)
end
