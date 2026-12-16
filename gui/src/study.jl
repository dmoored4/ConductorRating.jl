# A study: lines (the elements) and weather cases (the load cases); every line is rated
# under every weather case. Its inputs are a TOML table (a Dict, as in the report), read
# and checked by `read_study`, and run by `run_study`.

const LINE_GROUPS = [
    "Conductor" => [
        choice_field("family", "Family", FAMILIES;
            note = "TransPowr data sheets, as in ConductorRating."),
        conductor_field("conductor", "Conductor"),
        number_field("emissivity", "Emissivity ε";
            info = "0 to 1. Depends on the surface's age and environment, not on the " *
                "conductor type (IEEE 738 §5.4). New bare aluminum starts at about 0.2 " *
                "to 0.4 and rises gradually; testing does not support values above 0.6 " *
                "for aged conductors. Historical North American practice used 0.5, or " *
                "0.7 to 0.9."),
        number_field("absorptivity", "Absorptivity α";
            info = "Solar absorptivity, 0 to 1 (IEEE 738 §5.4, §5.5). Like emissivity, " *
                "it depends on the surface, not the conductor type."),
        certainty_field("surface_certainty", "Certainty";
            info = "Of the surface: emissivity and absorptivity are drawn together, " *
                "each logit-normal with the value entered as median (log-odds standard " *
                "deviation 1.5 at 0, none at 10), correlated by the Settings' " *
                "correlation: both rise as a conductor weathers."),
        quantity_field("specific_heat", "Specific heat", SPECIFIC_HEAT_UNITS;
            optional = true, more = true,
            note = "AAAC: the alloy; ACAR: the alloy wires; ACCC/TW: the core. Empty " *
                "for AAC and ACSR (IEEE 738 Table 7). Needed for emergency ratings."),
        quantity_field("resistance_200", "Resistance at 200 °C", RESISTANCE_UNITS;
            optional = true, more = true,
            note = "ac, from the manufacturer. Empty: the sheet's 25–75 °C line " *
                "extended (not on the sheet)."),
    ],
    "Operation" => [
        quantity_field("voltage", "Voltage", VOLTAGE_UNITS; note = "Line to line."),
        number_field("conductors_per_phase", "Conductors per phase"; more = true),
        quantity_field("maximum_temperature", "Maximum temperature", TEMPERATURE_UNITS;
            note = "The normal rating's limit (from sag and clearance, or the conductor)."),
        quantity_field("emergency_temperature", "Emergency temperature", TEMPERATURE_UNITS),
        quantity_field("current", "Operating current", CURRENT_UNITS; optional = true,
            more = true,
            note = "Per conductor. Empty: the median rating of each weather case."),
    ],
    "Location" => [
        quantity_field("latitude", "Latitude", ANGLE_UNITS),
        quantity_field("elevation", "Elevation", LENGTH_UNITS;
            note = "Above sea level."),
        quantity_field("azimuth", "Line azimuth", ANGLE_UNITS;
            note = "Clockwise from North. Sets the sun's angle to the line."),
    ],
    "Structure and sag" => [
        choice_field("structure", "Structure", Sag.structure_names();
            note = "Choosing one fills in its illustrative span, height and clearance."),
        quantity_field("span_length", "Span length", LENGTH_UNITS),
        quantity_field("attachment_height", "Attachment height", LENGTH_UNITS;
            note = "Of the conductor, at both structures, above flat ground."),
        quantity_field("ground_clearance", "Required clearance", LENGTH_UNITS;
            note = "Lowest conductor height allowed (in the US, from the NESC)."),
        quantity_field("elastic_modulus", "Elastic modulus", MODULUS_UNITS; more = true,
            note = "Of the whole conductor, from the manufacturer."),
        number_field("thermal_expansion", "Thermal expansion (10⁻⁶/K)"; more = true,
            note = "Of the whole conductor, from the manufacturer."),
        number_field("reference_tension", "Tension (% of rated strength)"; more = true,
            note = "Horizontal tension at the reference temperature."),
        quantity_field("reference_temperature", "Reference temperature",
            TEMPERATURE_UNITS; more = true),
    ],
]

const WEATHER_GROUPS = [
    "Weather (clear day)" => [
        quantity_field("air_temperature", "Air temperature", TEMPERATURE_UNITS),
        certainty_field("air_temperature_certainty", "Certainty";
            info = "Normal distribution about the air temperature; standard deviation " *
                "8 K at 0 (low), none at 10 (exact)."),
        quantity_field("wind_speed", "Wind speed", SPEED_UNITS),
        certainty_field("wind_speed_certainty", "Certainty";
            info = "Lognormal distribution with the wind speed as median; log standard " *
                "deviation 0.8 at 0 (low), none at 10 (exact)."),
        quantity_field("wind_angle", "Wind angle to line", ANGLE_UNITS;
            note = "90° blows across the line, 0° along it."),
        certainty_field("wind_angle_certainty", "Certainty";
            info = "Wrapped normal distribution about the angle; standard deviation " *
                "120° at 0 (low, close to any direction), none at 10 (exact)."),
    ],
    "Sun" => [
        number_field("day_of_year", "Day of year"; note = "1 to 366; 172 is June 21."),
        quantity_field("solar_time", "Solar time", HOUR_UNITS;
            note = "Local solar time; 12 hr is solar noon (not clock time)."),
    ],
]

const ANALYSIS_FIELDS = [
    number_field("samples", "Samples"; more = true,
        note = "Draws of the uncertain weather and surface."),
    number_field("seed", "Random seed"; more = true,
        note = "The same seed gives the same draws."),
    number_field("surface_correlation", "Correlation of ε and α"; more = true,
        note = "−1 to 1, of their log-odds. Both rise as a conductor weathers; 0.9 is " *
            "a judgment, not a published value."),
    quantity_field("short_term_duration", "Short-term emergency", DURATION_UNITS),
    quantity_field("long_term_duration", "Long-term emergency", DURATION_UNITS),
    quantity_field("post_emergency_duration", "Post-emergency shown", DURATION_UNITS;
        more = true),
    quantity_field("time_step", "IEEE 738 time step", DURATION_UNITS; more = true),
]

const DISPLAY_FIELDS = [
    choice_field("ratings", "Ratings in", ["Power", "Current"]; optional = true,
        note = "The line's three-phase power, or the current per conductor. " * POWER_NOTE),
    unit_field("current", "Current", CURRENT_UNITS),
    unit_field("power", "Power", POWER_UNITS),
    unit_field("temperature", "Temperature", TEMPERATURE_UNITS),
    unit_field("height", "Height", LENGTH_UNITS),
    unit_field("distance", "Distance along line", DISTANCE_UNITS),
]

line_fields() = reduce(vcat, last.(LINE_GROUPS))
weather_fields() = reduce(vcat, last.(WEATHER_GROUPS))

# The field declared for a key, wherever it is (the form looks fields up by key).
function find_field(table, key)
    fields = table == "lines" ? line_fields() : table == "weather" ? weather_fields() :
        table == "analysis" ? ANALYSIS_FIELDS : table == "display" ? DISPLAY_FIELDS :
        nothing
    fields === nothing && return nothing
    i = findfirst(f -> f.key == key, fields)
    return i === nothing ? nothing : fields[i]
end

whole_number(x, name, place; minimum = 1) =
    isinteger(x) && x >= minimum ? Int(x) : throw(ArgumentError(
        "$place: $name must be a whole number of at least $minimum; got $x"))

function read_line(inputs, i)
    name = strip(string(get(inputs, "name", "")))
    place = isempty(name) ? "Line $i" : name
    isempty(name) && throw(ArgumentError("$place: give the line a name"))
    v = parse_fields(line_fields(), inputs, place)
    v.conductor in conductor_names(v.family) || throw(ArgumentError(
        "$place: there is no $(v.family) conductor $(repr(v.conductor)); choose one " *
        "from the menu"))
    (; entry, conductor, notes) = line_conductor(v.family, v.conductor;
        emissivity = v.emissivity, absorptivity = v.absorptivity,
        specific_heat = v.specific_heat, resistance_200 = v.resistance_200)
    span = Span(; conductor, azimuth = v.azimuth, latitude = v.latitude,
        elevation = v.elevation)
    bundle = whole_number(v.conductors_per_phase, "Conductors per phase", place)
    0 < v.reference_tension < 100 || throw(ArgumentError(
        "$place: Tension must be between 0 and 100% of the rated strength; got " *
        "$(v.reference_tension)"))
    strength = rated_strength(entry)
    sag = Sag.SpanSag(; weight = uconvert(u"N/m", entry.mass * Unitful.gn),
        area = entry.area, elastic_modulus = v.elastic_modulus,
        thermal_expansion = v.thermal_expansion * 1e-6u"K^-1",
        span_length = v.span_length, attachment_height = v.attachment_height,
        reference_tension = v.reference_tension / 100 * strength,
        reference_temperature = v.reference_temperature)
    ustrip(u"m", v.ground_clearance) < ustrip(u"m", v.attachment_height) ||
        throw(ArgumentError("$place: the required clearance must be below the " *
            "attachment height"))
    structure = Sag.find_structure(v.structure)
    # The code word and the structure's name are kept under other keys, beside the
    # Conductor and the structure they name.
    rest = Base.structdiff(v, NamedTuple{(:conductor, :structure)})
    return (; name, rest..., code_word = v.conductor, bundle, entry, conductor, span,
        sag, structure, strength, notes)
end

function read_weather(inputs, i)
    name = strip(string(get(inputs, "name", "")))
    place = isempty(name) ? "Weather case $i" : name
    isempty(name) && throw(ArgumentError("$place: give the weather case a name"))
    v = parse_fields(weather_fields(), inputs, place)
    day = whole_number(v.day_of_year, "Day of year", place)
    time = SolarTime(; day_of_year = day, solar_time = v.solar_time)
    return (; name, merge(v, (; day_of_year = day))..., time)
end

# Every table of inputs with fields: its path, the table, its groups of fields, and its
# name in messages, as `read_line` and the others give it.
function input_tables(inputs)
    place(x, label, i) = (name = strip(string(get(x, "name", "")));
        isempty(name) ? "$label $i" : String(name))
    return [
        [(; path = Any["lines", i], table = x, groups = LINE_GROUPS,
            place = place(x, "Line", i)) for (i, x) in enumerate(inputs["lines"])];
        [(; path = Any["weather", i], table = x, groups = WEATHER_GROUPS,
            place = place(x, "Weather case", i))
            for (i, x) in enumerate(inputs["weather"])];
        (; path = Any["analysis"], table = get(inputs, "analysis", Dict()),
            groups = ["" => ANALYSIS_FIELDS], place = "Analysis");
        (; path = Any["display"], table = get(inputs, "display", Dict()),
            groups = ["" => DISPLAY_FIELDS], place = "Display units")]
end

"""
    check_inputs(inputs) -> (; invalid, missing)

What keeps a study from being read, told apart: `invalid`, the path and the message of
the first value entered that cannot be used (or `nothing`), and `missing`, the labels of
the required inputs not given yet, by line, weather case or table.
"""
function check_inputs(inputs)
    missing = Pair{String,Vector{String}}[]
    for (; path, table, groups, place) in input_tables(inputs)
        labels = String[]
        for (_, fields) in groups, f in fields
            value = get(table, f.key, nothing)
            if is_blank(f, value)
                f.optional || push!(labels, f.label)
                continue
            end
            try
                parse_field(f, value, place)
            catch err
                err isa ArgumentError || rethrow()
                return (; invalid = (; path = Any[path; f.key],
                    message = error_message(err)), missing)
            end
        end
        isempty(labels) || push!(missing, place => labels)
    end
    return (; invalid = nothing, missing)
end

function read_list(inputs, key, read_item, label)
    items = get(inputs, key, nothing)
    items isa AbstractVector && !isempty(items) ||
        throw(ArgumentError("a study needs at least one $label"))
    list = [read_item(x, i) for (i, x) in enumerate(items)]
    names = [x.name for x in list]
    allunique(names) || throw(ArgumentError("each $label needs a name of its own; " *
        "$(repr(first(n for n in names if count(==(n), names) > 1))) is used twice"))
    return list
end

"""
    read_study(inputs) -> study

The study's inputs (a Dict, or the TOML text of a report's inputs cell), checked and
built: its
`lines` and `weather` cases, its `analysis` settings and `display` units, and the rating
`method`, IEEE 738 with a clear atmosphere. Throws an `ArgumentError` that names the
input at fault.
"""
read_study(text::AbstractString) = read_study(TOML.parse(text))

function read_study(inputs)
    lines = read_list(inputs, "lines", read_line, "line")
    weather = read_list(inputs, "weather", read_weather, "weather case")
    analysis = parse_fields(ANALYSIS_FIELDS, get(inputs, "analysis", Dict()), "Analysis")
    samples = whole_number(analysis.samples, "Samples", "Analysis")
    samples <= 100_000 || throw(ArgumentError("Analysis: at most 100000 samples; got " *
        "$samples"))
    seed = whole_number(analysis.seed, "Random seed", "Analysis"; minimum = 0)
    -1 <= analysis.surface_correlation <= 1 || throw(ArgumentError("Analysis: the " *
        "correlation of ε and α must be from −1 to 1; got $(analysis.surface_correlation)"))
    display = parse_fields(DISPLAY_FIELDS, get(inputs, "display", Dict()), "Display units")
    title = string(get(inputs, "title", ""))
    return (; title, lines, weather, analysis = merge(analysis, (; samples, seed)),
        display, method = IEEE738(; atmosphere = :clear))
end

wind_direction(line, angle) = mod(ustrip(u"°", line.azimuth) + angle, 360) * u"°"

weather_at(line, Ta, V, φ) = Weather(; air_temperature = Ta * u"°C",
    wind_speed = V * u"m/s", wind_direction = wind_direction(line, φ))

# The line's span with another emissivity and absorptivity (a draw of its surface).
function surface_span(line, ε, α)
    ε == line.emissivity && α == line.absorptivity && return line.span
    c, s = line.span.conductor, line.span
    conductor = Conductor(; diameter = c.diameter, emissivity = ε, absorptivity = α,
        resistance = c.resistance, heat_capacity = c.heat_capacity,
        stranding = c.stranding, name = c.name)
    return Span(; conductor, azimuth = s.azimuth, latitude = s.latitude,
        elevation = s.elevation)
end

# The rating (A) at plain inputs: °C, m/s, degrees to the line, ε and α.
rating_at(study, line, case, Ta, V, φ, ε, α) = ustrip(u"A",
    steady_state_rating(study.method, surface_span(line, ε, α), weather_at(line, Ta, V, φ),
        case.time, line.maximum_temperature))

# The weather case at its entered values: the center of its distributions.
central_weather(line, case) = Weather(; air_temperature = case.air_temperature,
    wind_speed = case.wind_speed,
    wind_direction = wind_direction(line, ustrip(u"°", case.wind_angle)))

percentiles(x) = (; low = quantile(x, 0.025), median = quantile(x, 0.5),
    high = quantile(x, 0.975))

"""
    run_scenario(study, line, case) -> scenario

One line under one weather case:

- `rating`: the steady-state rating (A, per conductor) at the entered weather, IEEE 738.
- `ratings`: the rating for each draw of the uncertain weather and surface (A), and
  `rating_range`, their 2.5%, 50% and 97.5% points; `draws`, the inputs of each draw.
- `current`: the operating current (A), the line's or the median rating; `temperatures`
  (°C) and `heights` (m, of the lowest point of the conductor) for each draw at it, with
  their ranges, and `exceedance`, the fraction of draws below the required clearance.
- `design_height`: the lowest point at the maximum temperature (m).
- `dynamic`: the emergency timeline at the entered weather, or a String saying why
  there is none.
- `sensitivity`: how the rating changes with each uncertain input (see `sensitivity`).
"""
function run_scenario(study, line, case, draws)
    method, span, time = study.method, line.span, case.time
    Tmax = line.maximum_temperature
    weather = central_weather(line, case)
    name = "$(line.name) / $(case.name)"
    rating = ustrip(u"A", steady_state_rating(method, span, weather, time, Tmax))
    samples = collect(zip(draws.air_temperature, draws.wind_speed, draws.wind_angle,
        draws.emissivity, draws.absorptivity))
    ratings = [rating_at(study, line, case, s...) for s in samples]
    current = line.current === nothing ? quantile(ratings, 0.5) :
        ustrip(u"A", line.current)
    temperatures = map(samples) do (Ta, V, φ, ε, α)
        try
            ustrip(u"°C", steady_state_temperature(method, surface_span(line, ε, α),
                weather_at(line, Ta, V, φ), time, current * u"A"))
        catch err
            err isa DomainError || rethrow()
            throw(ArgumentError("$name: at $(round(Int, current)) A, a draw of the " *
                "weather has no steady temperature below 1000 °C; lower the current"))
        end
    end
    heights = [Sag.lowest_height(line.sag, T * u"°C") for T in temperatures]
    clearance = ustrip(u"m", line.ground_clearance)
    dynamic = if span.conductor.heat_capacity === nothing
        "no heat capacity (give the specific heat)"
    else
        try
            emergency_timeline(method, span, weather, time;
                operating_current = current * u"A", maximum_temperature = Tmax,
                emergency_temperature = line.emergency_temperature,
                short_term = study.analysis.short_term_duration,
                long_term = study.analysis.long_term_duration,
                post_emergency = study.analysis.post_emergency_duration,
                time_step = study.analysis.time_step)
        catch err
            err isa ArgumentError || err isa DomainError || rethrow()
            error_message(err)
        end
    end
    return (; name, line, weather = case, rating, ratings, draws,
        rating_range = percentiles(ratings), current, temperatures,
        temperature_range = percentiles(temperatures), heights,
        height_range = percentiles(heights),
        exceedance = count(<(clearance), heights) / length(heights),
        design_height = Sag.lowest_height(line.sag, Tmax), dynamic,
        sensitivity = sensitivity(study, line, case, draws, ratings))
end

"""
    run_study(study; progress = (i, n, name) -> nothing) -> scenarios

Every line under every weather case, in that order (line by line). `progress` is called
before each scenario runs.
"""
function run_study(study; progress = (i, n, name) -> nothing)
    z = standard_draws(study.analysis.samples, study.analysis.seed)
    weather = Dict(case.name => weather_samples(case, z) for case in study.weather)
    surface = Dict(line.name => surface_samples(line, z,
        study.analysis.surface_correlation) for line in study.lines)
    pairs = [(l, w) for l in study.lines for w in study.weather]
    return map(enumerate(pairs)) do (i, (line, case))
        progress(i, length(pairs), "$(line.name) / $(case.name)")
        run_scenario(study, line, case, merge(weather[case.name], surface[line.name]))
    end
end

"""
    mva(scenario_or_line, current)

Three-phase power at a current per conductor (A): ``\\sqrt{3} \\, V I n``, with the
line's voltage and its conductors per phase.
"""
mva(line, current) = sqrt(3) * line.voltage * current * u"A" * line.bundle
