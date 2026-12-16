# What fills inputs in on request: the worked example (the report template's study), the
# weather presets, and what a new line or weather case starts with. Every value is written
# into the inputs, shown, saved and changeable; reading a study still assumes nothing.

# A new line's inputs seldom changed. Its conductor, surface, limits, location, modulus,
# expansion and tension are the line's own, and start empty.
const STARTING_LINE = Dict{String,Any}("surface_certainty" => 7,
    "conductors_per_phase" => 1, "reference_temperature" => "15 °C")

# A new weather case's certainties, the template's.
const STARTING_WEATHER = Dict{String,Any}("air_temperature_certainty" => 7,
    "wind_speed_certainty" => 4, "wind_angle_certainty" => 3)

weather_preset(temperature, day, hour) = merge(STARTING_WEATHER, Dict{String,Any}(
    "air_temperature" => temperature, "wind_speed" => "0.61 m/s", "wind_angle" => "90 °",
    "day_of_year" => day, "solar_time" => hour))

"""
    WEATHER_PRESETS

Weather cases to start from, by name. Illustrative, not from a standard or a climate
record. All have the same wind (0.61 m/s across the line), so that ratings under two of
them differ by the air temperature and the sun only. Days are for northern latitudes.
"""
const WEATHER_PRESETS = [
    "Summer day" => weather_preset("35 °C", 196, "14 hr"),
    "Summer night" => weather_preset("25 °C", 196, "22 hr"),
    "Spring or fall day" => weather_preset("20 °C", 80, "14 hr"),
    "Winter day" => weather_preset("0 °C", 15, "14 hr"),
    "Winter night" => weather_preset("-10 °C", 15, "22 hr"),
]

const PRESET_INFO = "Fills in every field below, to be changed as needed. Illustrative " *
    "values, not from a standard or a climate record. All have the same wind (0.61 m/s " *
    "across the line), so two of them differ by air temperature and sun only. Days are " *
    "for northern latitudes."

# The preset whose values a weather case has, or "" once one is changed.
function preset_of(case)
    i = findfirst(((_, values),) -> all(get(case, k, nothing) == v for (k, v) in values),
        WEATHER_PRESETS)
    return i === nothing ? "" : first(WEATHER_PRESETS[i])
end

"""
    starting_inputs()

A new session's study: no line and no weather case, with the template's settings.
"""
function starting_inputs()
    inputs = report_inputs(report_template())
    inputs["lines"], inputs["weather"] = Any[], Any[]
    delete!(inputs, "report")
    return inputs
end

# The example's line or weather case: the report template's.
example_item(list) = deepcopy(first(report_inputs(report_template())[list]))
