# The GUI driven as the page drives it: each event is the Dict the page sends to
# `handle!`. The page itself (view.jl, style.css) is checked by building the app; the
# computations below it (sag, uncertainty, the emergency timeline) are checked directly.

using ConductorRatingGUI, ConductorRating, Test, Unitful, Statistics
using ConductorRatingGUI: new_state, handle!, split_value, convert_value, shown_labels,
    app, new_tabs, tab_changed!, GRACE, Sag, weather_samples, certainty_range,
    emergency_timeline, conductor_names, line_conductor, standard_draws, surface_samples,
    logit, variance_share

event(action; kwargs...) = Dict{String,Any}("action" => action,
    (string(k) => v for (k, v) in kwargs)...)

@testset "ConductorRatingGUI" begin
    @testset "Sag" begin
        # Drake's weight and area, from the data sheet, in a 300 m span at 20% of its
        # rated strength at 15 °C.
        drake = TransPowrACSR("Drake")
        w = uconvert(u"N/m", drake.mass * Unitful.gn)
        H0 = 0.2 * drake.rated_strength_ga2
        s = Sag.SpanSag(; weight = w, area = drake.area, elastic_modulus = 74u"GPa",
            thermal_expansion = 18.9e-6u"K^-1", span_length = 300u"m",
            attachment_height = 18u"m", reference_tension = H0,
            reference_temperature = 15u"°C")
        # At the reference temperature, the tension is the one entered, and the sag is
        # close to the parabola's w S² / 8H.
        @test Sag.horizontal_tension(s, 15u"°C") ≈ ustrip(u"N", H0) rtol = 1e-9
        parabola = ustrip(u"N/m", w) * 300^2 / (8 * ustrip(u"N", H0))
        @test Sag.sag(s, 15u"°C") ≈ parabola rtol = 0.01
        # Hotter conductor: lower tension, more sag; the profile meets the attachments.
        @test Sag.sag(s, 100u"°C") > Sag.sag(s, 50u"°C") > Sag.sag(s, 15u"°C")
        x, y = Sag.catenary_profile(s, 100u"°C")
        @test first(y) ≈ 18 && last(y) ≈ 18 && minimum(y) ≈ Sag.lowest_height(s, 100u"°C")
        @test_throws ArgumentError Sag.find_structure("Pagoda")
        @test_throws DomainError Sag.SpanSag(; weight = w, area = drake.area,
            elastic_modulus = 74u"GPa", thermal_expansion = 18.9e-6u"K^-1",
            span_length = -300u"m", attachment_height = 18u"m", reference_tension = H0,
            reference_temperature = 15u"°C")
    end

    @testset "Conductors" begin
        @test "Drake" in conductor_names("ACSR") && !("-None-" in conductor_names("ACSR"))
        @test "1024.5 24/13" in conductor_names("ACAR")
        @test_throws ArgumentError conductor_names("ACSS")
        # No 200 °C resistance on the ACSR sheet: the 25–75 °C line extended, and said so.
        c = line_conductor("ACSR", "Drake"; emissivity = 0.8, absorptivity = 0.8)
        R = Dict(ustrip(u"°C", T) => ustrip(u"Ω/km", R)
                 for (T, R) in c.conductor.resistance)
        @test R[200] ≈ R[25] + 175 / 50 * (R[75] - R[25])
        @test any(occursin("not printed on the sheet", n) for n in c.notes)
        # A specific heat for AAC or ACSR is refused: IEEE 738 Table 7 gives it.
        @test_throws ArgumentError line_conductor("ACSR", "Drake"; emissivity = 0.8,
            absorptivity = 0.8, specific_heat = 900u"J/(kg*K)")
    end

    @testset "Uncertainty" begin
        case = (; name = "Case", air_temperature = 35u"°C", wind_speed = 0.61u"m/s",
            wind_angle = 90u"°", air_temperature_certainty = 10,
            wind_speed_certainty = 10, wind_angle_certainty = 10)
        exact = weather_samples(case, standard_draws(100, 1))
        @test all(==(35), exact.air_temperature) && all(≈(0.61), exact.wind_speed)
        z = standard_draws(20_000, 1)
        loose = weather_samples(merge(case, (; air_temperature_certainty = 0,
            wind_speed_certainty = 0, wind_angle_certainty = 0)), z)
        @test std(loose.air_temperature) ≈ 8 rtol = 0.05
        @test median(loose.wind_speed) ≈ 0.61 rtol = 0.05
        @test all(>(0), loose.wind_speed)
        @test all(x -> 0 <= x < 360, loose.wind_angle)
        @test standard_draws(10, 7) == standard_draws(10, 7)
        # A zero wind speed cannot be spread by a factor.
        @test_throws ArgumentError weather_samples(merge(case,
            (; wind_speed = 0u"m/s", wind_speed_certainty = 5)), z)

        # The surface: ε and α about their medians, their log-odds correlated, and
        # independent of the weather (other rows of the same draws).
        line = (; name = "Line", emissivity = 0.5, absorptivity = 0.8,
            surface_certainty = 10)
        @test surface_samples(line, z, 0.9) ==
            (; emissivity = fill(0.5, 20_000), absorptivity = fill(0.8, 20_000))
        drawn = surface_samples(merge(line, (; surface_certainty = 0)), z, 0.9)
        @test all(x -> 0 < x < 1, [drawn.emissivity; drawn.absorptivity])
        @test median(drawn.emissivity) ≈ 0.5 atol = 0.02
        @test median(drawn.absorptivity) ≈ 0.8 atol = 0.02
        @test std(logit.(drawn.emissivity)) ≈ 1.5 rtol = 0.05
        @test cor(logit.(drawn.emissivity), logit.(drawn.absorptivity)) ≈ 0.9 atol = 0.02
        @test abs(cor(drawn.emissivity, loose.air_temperature)) < 0.03
        @test_throws ArgumentError surface_samples(merge(line,
            (; emissivity = 1.0, surface_certainty = 5)), z, 0.9)
        @test certainty_range("surface_certainty", (0.5, 0.8), 0) ==
            "95%: ε 0.0502 to 0.95, α 0.175 to 0.987"

        # The variance share: all of a function of x alone, even a curved one; half of
        # x plus as much noise; none of noise alone.
        x, noise = z[1, :], z[2, :]
        @test variance_share(x, exp.(x)) > 0.97
        @test variance_share(x, sin.(2 .* x)) > 0.97
        @test variance_share(x, x .+ noise) ≈ 0.5 atol = 0.02
        @test variance_share(noise, x) < 0.01
        @test certainty_range("air_temperature_certainty", 35u"°C", 10) == "exact"
        @test certainty_range("air_temperature_certainty", 35u"°C", 5) ==
            "95%: 27.2 to 42.8 °C"
        @test certainty_range("wind_angle_certainty", 90u"°", 0) == "95%: any direction"
    end

    s = new_state()
    @test length(s.scenarios[]) == 4 && !s.error[]
    @test startswith(s.message[], "Rated 4 scenarios")
    names = ["Drake 230 kV / Summer afternoon", "Drake 230 kV / Winter night",
        "Arbutus 138 kV / Summer afternoon", "Arbutus 138 kV / Winter night"]
    @test [x.name for x in s.scenarios[]] == names

    @testset "Results" begin
        for x in s.scenarios[]
            r = x.rating_range
            @test r.low < r.median < r.high
            @test length(x.ratings) == length(x.heights) == 2000
            d = x.dynamic
            # Emergency ratings exceed the normal rating, the short-term most; the
            # timeline reaches the emergency temperature and cools to the maximum.
            @test d.short_term > d.long_term > d.normal > d.operating
            Te = ustrip(u"°C", x.line.emergency_temperature)
            @test maximum(d.ieee.temperature) ≈ Te atol = 0.1
            Tmax = ustrip(u"°C", x.line.maximum_temperature)
            @test last(d.ieee.temperature) ≈ Tmax atol = 0.5
            # IEEE 738's 10 s steps against the adaptive solver of the same equation.
            @test d.difference < 0.5
        end
        # At the median rating as current, half the draws are above the maximum
        # temperature: the median temperature is the maximum temperature.
        x = s.scenarios[][1]
        @test x.temperature_range.median ≈ 100 atol = 0.5
        @test x.design_height ≈ Sag.lowest_height(x.line.sag, 100u"°C")
    end

    @testset "Editing" begin
        # A quantity keeps its unit; every change runs again.
        handle!(s, event("set"; path = Any["weather", 0x01, "air_temperature"],
            value = "40"))
        @test s.inputs[]["weather"][1]["air_temperature"] == "40 °C"
        @test s.study[].weather[1].air_temperature == 40u"°C" && !s.error[]
        handle!(s, event("unit"; path = Any["weather", 1, "air_temperature"], unit = "°F"))
        @test s.inputs[]["weather"][1]["air_temperature"] == "104 °F"
        @test convert_value("2 m/s", "km/hr") == "7.2 km/hr"

        # The certainty slider sends text; it is kept as a whole number.
        handle!(s, event("set"; path = Any["weather", 1, "wind_speed_certainty"],
            value = "2"))
        @test s.inputs[]["weather"][1]["wind_speed_certainty"] === 2

        # A wrong input clears the results and says which input is at fault.
        handle!(s, event("set"; path = Any["lines", 1, "emissivity"], value = "2"))
        @test s.error[] && s.scenarios[] === nothing
        handle!(s, event("set"; path = Any["lines", 1, "emissivity"], value = "0.8"))
        @test !s.error[] && s.scenarios[] !== nothing
        handle!(s, event("set"; path = Any["lines", 1, "span_length"], value = "abc"))
        @test s.error[] && occursin("Drake 230 kV: Span length", s.message[])
        handle!(s, event("set"; path = Any["lines", 1, "span_length"], value = "300"))

        # A new family empties the conductor, to be chosen from its sheet.
        handle!(s, event("set"; path = Any["lines", 2, "family"], value = "AAAC"))
        @test s.inputs[]["lines"][2]["conductor"] == ""
        handle!(s, event("set"; path = Any["lines", 2, "conductor"], value = "Darien"))
        @test !s.error[]
        # AAAC needs its alloy's specific heat for the emergency ratings.
        @test s.scenarios[][3].dynamic isa String
        handle!(s, event("set"; path = Any["lines", 2, "specific_heat"], value = "900"))
        @test s.inputs[]["lines"][2]["specific_heat"] == "900 J/(kg*K)"
        @test !(s.scenarios[][3].dynamic isa String)
        handle!(s, event("set"; path = Any["lines", 2, "specific_heat"], value = ""))
        @test !haskey(s.inputs[]["lines"][2], "specific_heat")

        # A structure fills in its illustrative span, height and clearance.
        handle!(s, event("set"; path = Any["lines", 2, "structure"],
            value = "Lattice tower"))
        @test s.inputs[]["lines"][2]["span_length"] == "400 m"
        @test s.inputs[]["lines"][2]["attachment_height"] ==
            Sag.find_structure("Lattice tower").attachment_height

        # The current slider sets a line's operating current; Median clears it.
        handle!(s, event("current"; line = 1, value = 900))
        @test s.inputs[]["lines"][1]["current"] == "900 A"
        @test s.scenarios[][1].current == 900
        handle!(s, event("current"; line = 1, value = nothing))
        @test !haskey(s.inputs[]["lines"][1], "current")

        # Display units redraw the results in another unit.
        handle!(s, event("set"; path = Any["display", "current"], value = "kA"))
        @test s.study[].display.current == "kA" && !s.error[]

        # Ratings in power, the template's choice: the table and the plots show MVA.
        @test s.study[].display.ratings == "Power"
        x = s.scenarios[][1]
        table = ConductorRatingGUI.results_table(s.scenarios[], s.study[].display)
        @test endswith(table.rows[1][2], "MV·A") && endswith(table.rows[1][4], "kA")
        mva = ustrip(u"MV*A", ConductorRatingGUI.mva(x.line, x.rating))
        @test ConductorRatingGUI.rating_value(x.line, x.rating, s.study[].display) ≈ mva
        for plot in ConductorRatingGUI.PLOTS
            handle!(s, event("plot"; name = plot))
            @test occursin("<svg", string(ConductorRatingGUI.outputs_drawing(s)))
        end
        # Ratings in current, per conductor.
        handle!(s, event("set"; path = Any["display", "ratings"], value = "Current"))
        @test s.study[].display.ratings == "Current" && !s.error[]
        table = ConductorRatingGUI.results_table(s.scenarios[], s.study[].display)
        @test endswith(table.rows[1][2], " kA") && endswith(table.rows[1][4], "MV·A")
        # A study saved before the choice shows power.
        delete!(s.inputs[]["display"], "ratings")
        handle!(s, event("set"; path = Any["display", "current"], value = "A"))
        @test !s.error[] && s.study[].display.ratings === nothing
        table = ConductorRatingGUI.results_table(s.scenarios[], s.study[].display)
        @test endswith(table.rows[1][2], "MV·A")
    end

    @testset "Selection" begin
        s = new_state()
        # The matrix and the table select one scenario at a time.
        handle!(s, event("select"; index = 4))
        @test s.selected[] == 4 && !s.error[]
        handle!(s, event("select"; index = 9))
        @test s.error[] && s.selected[] == 4
        # The detail plots draw the selected scenario with its line's other weather cases.
        @test [x.name for (_, x) in ConductorRatingGUI.line_scenarios(s)] == names[3:4]
        for plot in ConductorRatingGUI.PLOTS
            handle!(s, event("plot"; name = plot))
            @test occursin("<svg", string(ConductorRatingGUI.outputs_drawing(s)))
        end
        @test_throws ArgumentError plot_rating_and_sag(s.scenarios[][2:3];
            units = s.study[].display)
        handle!(s, event("plot"; name = "Pie"))
        @test s.error[]
        # Renaming, adding and removing keep the report's choice of scenarios.
        s.inputs[]["report"]["scenarios"] = names[1:2]
        handle!(s, event("set"; path = Any["lines", 1, "name"], value = "Drake"))
        @test shown_labels(s.inputs[]) ==
            ["Drake / Summer afternoon", "Drake / Winter night"]
        handle!(s, event("add"; list = "weather"))
        @test [w["name"] for w in s.inputs[]["weather"]] ==
            ["Summer afternoon", "Winter night", "Weather case 3"]
        @test "Drake / Weather case 3" in shown_labels(s.inputs[])
        @test length(s.scenarios[]) == 6
        handle!(s, event("remove"; list = "weather", index = 3))
        @test length(s.scenarios[]) == 4
        handle!(s, event("remove"; list = "lines", index = 2))
        handle!(s, event("remove"; list = "lines", index = 1))
        @test s.error[] && occursin("at least one line", s.message[])
    end

    @testset "Surface and sensitivity" begin
        s = new_state()
        drake = s.scenarios[][1:2]          # Drake: Summer afternoon, Winter night
        for x in drake
            sens = x.sensitivity
            # Every sweep passes through the rating at the entered values.
            for input in sens.inputs
                i = findfirst(≈(input.entered), input.xs)
                i === nothing || @test input.ratings[i] ≈ x.rating rtol = 1e-6
            end
            slope = Dict(input.key => input.slope for input in sens.inputs)
            @test slope[:air_temperature] < 0 && slope[:wind_speed] > 0
            @test slope[:emissivity] > 0
            @test all(v -> 0 <= v <= 1, values(sens.shares)) && sens.spread
        end
        # Absorbed sun lowers the rating by day; at night it does nothing.
        @test drake[1].sensitivity.inputs[5].slope < 0
        @test drake[2].sensitivity.inputs[5].slope == 0
        # The surface widens the rating's spread; exact inputs have no share.
        surface = s.inputs[]["lines"][1]["surface_certainty"]
        spread(x) = x.rating_range.high - x.rating_range.low
        before = spread(s.scenarios[][2])
        handle!(s, event("set"; path = Any["lines", 1, "surface_certainty"], value = "0"))
        @test spread(s.scenarios[][2]) > before
        handle!(s, event("set"; path = Any["lines", 1, "surface_certainty"], value = "10"))
        @test s.scenarios[][1].sensitivity.shares.surface == 0
        handle!(s, event("set"; path = Any["lines", 1, "surface_certainty"],
            value = string(surface)))
        @test_throws ArgumentError plot_sensitivity(s.scenarios[][2:3];
            units = s.study[].display)
        # Reports draw one scenario at a time.
        figure = plot_sensitivity(s.scenarios[][1]; units = s.study[].display)
        @test !isempty(figure.content)
        handle!(s, event("set"; path = Any["analysis", "surface_correlation"],
            value = "1.5"))
        @test s.error[] && occursin("correlation", s.message[])
    end

    @testset "Reports" begin
        s = new_state()
        inputs = s.inputs[]
        text = report(inputs)
        @test report_inputs(text) == inputs
        # The report's cells read the inputs from their TOML text.
        toml = match(r"inputs = raw\"\"\"\n(.*?)\n\"\"\""s, text)[1]
        @test [l.name for l in read_study(toml).lines] == ["Drake 230 kV", "Arbutus 138 kV"]
        @test occursin("### Drake 230 kV / Winter night", text)
        @test occursin("print_scenario(stdout, scenarios[\"Drake 230 kV / Winter night\"]",
            text)
        # Saving writes the scenarios shown and the outputs chosen into the report; it
        # opens again as it was saved.
        handle!(s, event("dialog"; open = true))
        @test s.dialog[]
        handle!(s, event("save"; name = "my study", scenarios = Any[],
            outputs = ["Results table"]))
        @test s.error[] && occursin("at least one scenario", s.message[])
        handle!(s, event("save"; name = "my study", scenarios = names[1:2],
            outputs = ["Results table", "Ratings"]))
        saved = s.download[]
        @test saved["name"] == "my study.qmd" && !s.dialog[]
        @test !occursin("Arbutus 138 kV / Summer afternoon\n", saved["text"])
        @test !occursin("plot_timeline", saved["text"])
        t = new_state()
        handle!(t, event("open"; name = "my study.qmd", text = saved["text"]))
        @test t.inputs[] == s.inputs[] && !t.error[]
        @test shown_labels(t.inputs[]) == names[1:2]
        handle!(t, event("open"; name = "x.qmd", text = "no inputs here"))
        @test t.error[] && occursin("no inputs cell", t.message[])
    end

    @test split_value("35 °C") == ("35", "°C")
    @test split_value("abc m") == ("abc m", "")
    @test app() isa ConductorRatingGUI.App

    # Served locally, the server stops GRACE seconds after its last tab closed, unless a
    # tab opened meanwhile; served with a public link (stop = false), never by itself.
    # Channels stand in for the servers: `tab_changed!` only closes them.
    tabs, server = new_tabs(), Channel(1)
    shared_tabs, shared = new_tabs(), Channel(1)
    for change in (+1, -1, +1)
        tab_changed!(tabs, change, server, true)
        tab_changed!(shared_tabs, change, shared, false)
    end
    tab_changed!(shared_tabs, -1, shared, false)
    sleep(GRACE + 1)
    @test isopen(server) && isopen(shared)
    tab_changed!(tabs, -1, server, true)
    sleep(GRACE + 1)
    @test !isopen(server) && isopen(shared)

    # With its port taken, the GUI uses another, but not behind a public link, which
    # would lead to whatever holds the port.
    first_gui = ConductorRatingGUI.serve(; port = 18080, open_browser = false)
    taken = first_gui.port
    second_gui = ConductorRatingGUI.serve(; port = taken, open_browser = false)
    @test second_gui.port != taken
    @test_throws "port $taken is in use" ConductorRatingGUI.serve(; port = taken,
        public_url = "https://example.com")
    close(second_gui)
    close(first_gui)

    # The Inputs tab is an SVG drawing, or says why the inputs cannot be drawn.
    fresh = new_state()
    drawing = string(ConductorRatingGUI.inputs_drawing(fresh))
    @test occursin("<svg", drawing) && !occursin("<?xml", drawing)
    handle!(fresh, event("set"; path = Any["lines", 1, "span_length"], value = "abc"))
    @test occursin("Cannot draw the inputs",
        string(ConductorRatingGUI.inputs_drawing(fresh)))
end
