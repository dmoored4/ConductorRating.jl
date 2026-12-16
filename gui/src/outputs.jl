# The results as text: the results table, the summary of a line, a weather case and a
# scenario, and the method. The GUI and the report show the same.

fmt(x) = format_number(round(x; sigdigits = 4))

# A value in the display unit `unit` (text) from a plain number in `si` (a Unitful unit).
in_unit(x, si, unit) = ustrip(parse_unit(unit), x * si)
shown(x, si, unit) = string(fmt(in_unit(x, si, unit)), " ", pretty_unit(unit))
shown_range(lo, hi, si, unit) =
    string(fmt(in_unit(lo, si, unit)), "–", fmt(in_unit(hi, si, unit)), " ",
        pretty_unit(unit))

amps(x, d) = shown(x, u"A", d.current)
degrees(x, d) = shown(x, u"°C", d.temperature)
meters(x, d) = shown(x, u"m", d.height)
power(line, I, d) = string(fmt(ustrip(parse_unit(d.power), mva(line, I))), " ",
    pretty_unit(d.power))
percent(x) = string(fmt(100x), "%")

# Ratings and currents as the display's `ratings` asks: the line's three-phase apparent
# power (also when not chosen, as in studies saved before the choice), or the current
# per conductor. `I` is a current per conductor (A).
in_power(d) = d.ratings != "Current"
rating_unit(d) = pretty_unit(in_power(d) ? d.power : d.current)
rating_value(line, I, d) = in_power(d) ? ustrip(parse_unit(d.power), mva(line, I)) :
    in_unit(I, u"A", d.current)
rating_text(line, I, d) = string(fmt(rating_value(line, I, d)), " ", rating_unit(d))
rating_range_text(line, lo, hi, d) = string(fmt(rating_value(line, lo, d)), "–",
    fmt(rating_value(line, hi, d)), " ", rating_unit(d))
# The other of the two, to go beside it.
other_text(line, I, d) = in_power(d) ? string(amps(I, d), " per conductor") :
    power(line, I, d)
rating_axis(d) = in_power(d) ? "Three-phase power ($(rating_unit(d)))" :
    "Rating per conductor ($(rating_unit(d)))"
function quantity_text(q)
    unit = unit_text(Unitful.unit(q))
    return string(fmt(ustrip(q)), unit == "°" ? "" : " ", unit)
end

# A unit as people write it: "m/s" and "J/(kg·K)" rather than "m s⁻¹" and "J kg⁻¹ K⁻¹".
function unit_text(unit)
    parts = split(string(unit))
    over = [replace(p, "⁻¹" => "") for p in parts if endswith(p, "⁻¹")]
    up = [p for p in parts if !endswith(p, "⁻¹")]
    top = isempty(up) ? "1" : join(up, "·")
    isempty(over) && return top
    return string(top, "/", length(over) == 1 ? only(over) : "(" * join(over, "·") * ")")
end

"""
    results_table(scenarios, display) -> (; header, rows)

One row of text per scenario: its rating at the entered weather and the 95% range over
the uncertain inputs, the power at that rating, the operating current and the 95%
ranges of the conductor's temperature and lowest height at it, the fraction of draws
below the required clearance, and the emergency ratings.
"""
function results_table(scenarios, display)
    p = in_power(display)
    header = ["Scenario", "Rating", "Rating 95%", p ? "Per conductor" : "Power",
        p ? "Operating" : "Current", "Temperature 95%", "Lowest point 95%",
        "Below clearance", "STE", "LTE"]
    rows = map(scenarios) do s
        r, t, h = s.rating_range, s.temperature_range, s.height_range
        d, line = s.dynamic, s.line
        [s.name, rating_text(line, s.rating, display),
         rating_range_text(line, r.low, r.high, display),
         p ? amps(s.rating, display) : power(line, s.rating, display),
         rating_text(line, s.current, display),
         shown_range(t.low, t.high, u"°C", display.temperature),
         shown_range(h.low, h.high, u"m", display.height), percent(s.exceedance),
         d isa String ? "—" : rating_text(line, d.short_term, display),
         d isa String ? "—" : rating_text(line, d.long_term, display)]
    end
    return (; header, rows)
end

"""
    line_summary(line, display) -> [title => lines]

A line as entered, and the values it takes that are not printed on the data sheet.
"""
function line_summary(line, display)
    s = line.structure
    return ["Line $(line.name)" => [
            "Conductor: $(line.conductor.name), $(line.family) (TransPowr data sheet)",
            "Rated strength: $(quantity_text(uconvert(u"kN", line.strength)))",
            "Surface: emissivity $(line.emissivity), absorptivity " *
                "$(line.absorptivity), certainty $(line.surface_certainty)/10 (" *
                certainty_range("surface_certainty", (line.emissivity,
                    line.absorptivity), line.surface_certainty) * ")",
            "Voltage: $(quantity_text(line.voltage)), $(line.bundle) conductor" *
                "$(line.bundle == 1 ? "" : "s") per phase",
            "Maximum temperature: $(degrees(ustrip(u"°C", line.maximum_temperature),
                display)); emergency: $(degrees(ustrip(u"°C",
                line.emergency_temperature), display))",
            "Location: latitude $(quantity_text(line.latitude)), elevation " *
                "$(quantity_text(line.elevation)), line azimuth " *
                "$(quantity_text(line.azimuth))"],
        "Structure and sag" => [
            "$(s.name) (illustrative; typical of $(s.voltages))",
            "Span $(quantity_text(line.span_length)), attachment height " *
                "$(quantity_text(line.attachment_height)), required clearance " *
                "$(quantity_text(line.ground_clearance))",
            "Tension $(fmt(line.reference_tension))% of rated strength at " *
                "$(quantity_text(line.reference_temperature)); modulus " *
                "$(quantity_text(line.elastic_modulus)), expansion " *
                "$(fmt(line.thermal_expansion))×10⁻⁶/K",
            "Lowest point at the maximum temperature: " *
                meters(Sag.lowest_height(line.sag, line.maximum_temperature), display)],
        "Not on the data sheet" => line.notes]
end

function weather_summary(case)
    stored(q) = quantity_text(q)
    range(key, q) = certainty_range(key, q, getfield(case, Symbol(key)))
    return ["Weather $(case.name) (clear day)" => [
        "Air temperature $(stored(case.air_temperature)), certainty " *
            "$(case.air_temperature_certainty)/10 " *
            "($(range("air_temperature_certainty", case.air_temperature)))",
        "Wind speed $(stored(case.wind_speed)), certainty " *
            "$(case.wind_speed_certainty)/10 " *
            "($(range("wind_speed_certainty", case.wind_speed)))",
        "Wind angle to the line $(stored(case.wind_angle)), certainty " *
            "$(case.wind_angle_certainty)/10 " *
            "($(range("wind_angle_certainty", case.wind_angle)))",
        "Day $(case.day_of_year) of the year, solar time $(stored(case.solar_time))"]]
end

"""
    scenario_summary(s, display) -> [title => lines]

The results of one scenario, as the GUI's right panel and the report give them.
"""
function scenario_summary(s, display)
    r, t, h = s.rating_range, s.temperature_range, s.height_range
    line = s.line
    Tmax = ustrip(u"°C", line.maximum_temperature)
    source = line.current === nothing ? " (the median rating)" : ""
    sections = [
        "Rating" => [
            "At the entered weather: " * (in_power(display) ?
                "$(power(line, s.rating, display)), $(amps(s.rating, display)) per " *
                "conductor" : "$(amps(s.rating, display)) per conductor, " *
                power(line, s.rating, display)),
            "Over the uncertain inputs: median " *
                "$(rating_text(line, r.median, display)), 95% " *
                rating_range_text(line, r.low, r.high, display),
            in_power(display) ? "Per conductor, 95%: " *
                shown_range(r.low, r.high, u"A", display.current) :
                "Power, 95%: $(power(line, r.low, display)) to " *
                power(line, r.high, display)],
        "At the operating current" => [
            "Current: $(rating_text(line, s.current, display))$source, " *
                other_text(line, s.current, display),
            "Conductor temperature: median $(degrees(t.median, display)), 95% " *
                shown_range(t.low, t.high, u"°C", display.temperature),
            "Above the maximum temperature: " *
                percent(count(>(Tmax + 1e-9), s.temperatures) / length(s.temperatures)),
            "Lowest point: median $(meters(h.median, display)), 95% " *
                shown_range(h.low, h.high, u"m", display.height),
            "Below the required clearance " *
                "($(meters(ustrip(u"m", line.ground_clearance), display))): " *
                percent(s.exceedance)],
    ]
    d = s.dynamic
    push!(sections, "Emergency (at the entered weather)" => d isa String ?
        ["Not computed: $d"] : [
        "Operating: $(rating_text(line, d.operating, display)), at " *
            degrees(d.operating_temperature, display),
        "Normal: $(rating_text(line, d.normal, display)), " *
            other_text(line, d.normal, display),
        "Long-term emergency: $(rating_text(line, d.long_term, display)), " *
            other_text(line, d.long_term, display),
        "Short-term emergency: $(rating_text(line, d.short_term, display)), " *
            other_text(line, d.short_term, display),
        "IEEE 738 steps and the ODE solver differ by at most $(fmt(d.difference)) K"])
    return sections
end

function print_lists(io, sections)
    for (title, lines) in sections
        isempty(lines) && continue
        println(io, "**", title, "**\n")
        foreach(l -> println(io, "- ", l), lines)
        println(io)
    end
end

"""
    print_line(io, line, display)
    print_weather(io, case)
    print_scenario(io, scenario, display)

A line, a weather case or a scenario's results as Markdown lists, for a report.
"""
print_line(io::IO, line, display) = print_lists(io, line_summary(line, display))
print_weather(io::IO, case) = print_lists(io, weather_summary(case))
print_scenario(io::IO, s, display) = print_lists(io, scenario_summary(s, display))

"""
    print_results(io, scenarios, display)

The results table as a Markdown table.
"""
function print_results(io::IO, scenarios, display)
    table = results_table(scenarios, display)
    println(io, "| ", join(table.header, " | "), " |")
    println(io, "|", join(fill("---", length(table.header)), "|"), "|")
    foreach(row -> println(io, "| ", join(row, " | "), " |"), table.rows)
    println(io)
end

"""
    print_method(io, study)

What was computed, and how, in Markdown: for the report's Method section.
"""
function print_method(io::IO, study)
    a = study.analysis
    print(io, """
    **Rating.** Steady-state thermal ratings by IEEE 738-2023 (ConductorRating.jl),
    with its clear atmosphere: every weather case is a clear day. Conductors are from
    the TransPowr data sheets. Above 100 °C, IEEE 738 interpolates resistance between
    25 °C and 200 °C; where the data sheet gives no 200 °C value and none is entered,
    the sheet's 25–75 °C line is extended (each line lists the values not on its
    sheet). Ratings are per conductor; power is ``\\sqrt{3}`` times the voltage, the
    current and the conductors per phase, with no allowance for bundle effects. This is
    apparent power (MVA); real power (MW) is MVA times the power factor, which the study
    does not take.

    **Uncertain weather.** Each weather case's air temperature, wind speed and wind
    angle are drawn $(a.samples) times (seed $(a.seed)), independently: the air
    temperature from a normal distribution about the value entered (standard deviation
    8 K at certainty 0, falling linearly to none at 10), the wind speed from a lognormal
    distribution with the value entered as median (log standard deviation 0.8 at 0),
    and the wind angle from a wrapped normal distribution about the value entered
    (standard deviation 120° at 0). Every line is rated with the same draws of a weather
    case. These distributions are this study's assumptions, not part of IEEE 738.

    **Uncertain surface.** Each line's emissivity and absorptivity are drawn with the
    weather, independently of it: each from a logit-normal distribution (normal in
    ``\\log(x / (1 - x))``, so between 0 and 1) with the value entered as median, log-odds
    standard deviation 1.5 at certainty 0 falling linearly to none at 10, their log-odds
    correlated by $(a.surface_correlation). IEEE 738 §5.4 says the two are generally
    correlated, with absorptivity slightly higher, and that both gradually rise as a
    surface ages. The spread and the correlation's size are judgments, not published
    values. Every weather case of a line
    uses the same draws of its surface.

    **Sensitivity.** Each input is swept over the 95% range of its widest distribution
    (emissivity and absorptivity from 0 to 1), the others as entered; the slope is a
    central difference at the entered value. The shares of the rating's variance are
    first-order Sobol indices estimated from the draws: the variance of the rating's
    mean given each input (a straight line fitted within each of $(SHARE_BINS) bins of
    equal count along it), over the rating's variance; emissivity and absorptivity are
    binned together on their least-squares combination. The share left over is
    interaction and sampling noise.

    **Sag.** A single level span over flat ground. The conductor hangs as a catenary,
    and its tension at a temperature follows from the tension entered at the reference
    temperature, with linear thermal expansion and linear elastic strain. Not modeled:
    creep, the nonlinear stress-strain curve, the ACSR knee point, ice and wind loads,
    inclined and ruling spans, insulator swing and terrain. The structures' spans,
    heights and clearances are illustrative. The sags are indicative, not for design.

    **Emergency.** At the entered weather, from the operating current's steady
    temperature: the short-term emergency rating ($(quantity_text(a.short_term_duration)))
    and the long-term emergency rating ($(quantity_text(a.long_term_duration))) bring
    the conductor to the emergency temperature at the end of their durations (IEEE 738
    §4.2.2). The timeline applies the short-term rating, then the long-term rating
    until its end, then the normal rating. Temperatures are stepped by IEEE 738's
    explicit method ($(quantity_text(a.time_step)) steps), and integrated with an
    adaptive ODE solver (OrdinaryDiffEq.jl, Tsit5) from the same heat balance, for
    comparison.
    """)
end
