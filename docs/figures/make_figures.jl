# Draws the figures on the docs' Plotting, Conductor data and Examples pages with the
# package's Makie extension, so the docs build does not need Makie. Run from the
# repository root after changing the recipe, the data or the ratings:
#
#     julia --project=docs/figures docs/figures/make_figures.jl
#
# Writes SVG files to docs/src/assets.

using ConductorRating, CairoMakie, Unitful

const ASSETS = joinpath(@__DIR__, "..", "src", "assets")

# The surface properties do not affect the drawing.
conductor(code_word) =
    Conductor(TransPowrACSR(code_word); emissivity = 0.5, absorptivity = 0.5)

# Representative strandings from the data sheet, each to its own scale, labeled with
# code word, size, stranding and outside diameter.
function cross_sections()
    code_words = ["Penguin", "Grouse", "Waxwing", "Drake",
                  "Mallard", "Tern", "Cardinal", "Chukar"]
    fig = Figure(size = (880, 540))
    plt = nothing
    for (i, code_word) in enumerate(code_words)
        c = conductor(code_word)
        size_and_stranding = match(r"\((.*) ACSR\)", c.name)[1]
        D0 = round(ustrip(u"mm", c.diameter); digits = 1)
        ax = Axis(fig[cld(i, 4), mod1(i, 4)]; aspect = DataAspect(), title = code_word,
                  subtitle = "$size_and_stranding, Ø $D0 mm")
        hidedecorations!(ax)
        hidespines!(ax)
        plt = crosssection!(ax, c)
    end
    markers = [MarkerElement(marker = Circle, markersize = 16, color = color,
                             strokecolor = :black, strokewidth = 0.5)
               for color in (plt.aluminumcolor[], plt.steelcolor[])]
    Legend(fig[3, 1:4], markers, ["Aluminum", "Steel"]; orientation = :horizontal,
           framevisible = false)
    return fig
end

# One conductor from each data sheet, to one scale: AAC Arbutus; AAAC Greeley and
# 927.2 kcmil 24/13 ACAR, both with Drake's outside diameter; ACSR Drake; and ACCC/TW
# Drake, drawn from the data-sheet entries.
function families()
    entries = [("AAC", TransPowrAAC("Arbutus")), ("AAAC", TransPowrAAAC("Greeley")),
               ("ACAR", TransPowrACAR(size = "927.2", stranding = "24/13")),
               ("ACSR", TransPowrACSR("Drake")), ("ACCC/TW", TransPowrACCC("Drake"))]
    fig = Figure(size = (1100, 370))
    axes = Axis[]
    plt = nothing
    for (i, (family, entry)) in enumerate(entries)
        name = Conductor(entry; emissivity = 0.5, absorptivity = 0.5).name
        # "Drake (795.0 kcmil 26/7 ACSR)" becomes "Drake, 795.0 kcmil 26/7"; ACAR has no
        # code word.
        m = match(r"^(.*) \((.*) \S+\)$", name)
        label = m === nothing ? replace(name, " $family" => "") : "$(m[1]), $(m[2])"
        D0 = round(ustrip(u"mm", entry.outside_diameter); digits = 1)
        ax = Axis(fig[1, i]; aspect = DataAspect(), title = family,
                  subtitle = "$label\nØ $D0 mm")
        hidedecorations!(ax)
        hidespines!(ax)
        plt = crosssection!(ax, entry)
        push!(axes, ax)
    end
    linkaxes!(axes...)
    markers = [MarkerElement(marker = Circle, markersize = 16, color = color,
                             strokecolor = :black, strokewidth = 0.5)
               for color in (plt.aluminumcolor[], plt.alloycolor[], plt.steelcolor[],
                             plt.compositecolor[])]
    Legend(fig[2, 1:5], markers, ["Aluminum", "Aluminum alloy", "Steel", "Composite"];
           orientation = :horizontal, framevisible = false)
    return fig
end

# Resistance against conductor temperature as IEEE 738 takes it (§4.4.6, Eq. 33): the
# line through the values at 25 °C and 75 °C up to 100 °C, and the line through those
# at 25 °C and 200 °C above. Three cases: ACSR Drake, whose data sheet gives no 200 °C
# value; ACCC/TW Drake, whose 200 °C value extends its 25–75 °C line; and ACSR Drake
# with an invented 200 °C value well above that line, to show the step at 100 °C.
function resistance_curves()
    acsr, accc = TransPowrACSR("Drake"), TransPowrACCC("Drake")
    R25, R75 = acsr.ac_resistance_25, acsr.ac_resistance_75
    invented = 1.10 * (R25 + (200 - 25) / (75 - 25) * (R75 - R25))
    surface = (emissivity = 0.5, absorptivity = 0.5)  # no effect on resistance
    cases = [
        ("ACSR Drake", "data sheet: 25 °C and 75 °C", Conductor(acsr; surface...)),
        ("ACCC/TW Drake", "data sheet; 200 °C on the 25–75 °C line",
         Conductor(accc; surface...)),
        ("Illustrative", "ACSR Drake, invented 200 °C value 10% above the line",
         Conductor(; diameter = acsr.outside_diameter, surface...,
                   resistance = (25u"°C" => R25, 75u"°C" => R75,
                                 200u"°C" => invented))),
    ]
    T = 0:1:200
    Ωkm(R) = ustrip(u"Ω/km", R)
    blue, orange = Makie.wong_colors()[1], Makie.wong_colors()[2]
    fig = Figure(size = (1000, 400))
    axes = Axis[]
    for (i, (title, subtitle, c)) in enumerate(cases)
        ax = Axis(fig[1, i]; title, subtitle, xlabel = "Conductor temperature (°C)",
                  ylabel = i == 1 ? "AC resistance (Ω/km)" : "",
                  xticks = 0:50:200)
        push!(axes, ax)
        points = Dict(ustrip(u"°C", t) => R for (t, R) in c.resistance)
        line(Tlow, Thigh) = [Ωkm(ConductorRating.IEEE738Equations.interpolated_resistance(;
            temperature = t * u"°C", low_temperature = Tlow * u"°C",
            low_resistance = points[Tlow], high_temperature = Thigh * u"°C",
            high_resistance = points[Thigh])) for t in T]
        # NaN where the package throws: above 100 °C without a 200 °C value.
        used = [haskey(points, 200) || t <= 100 ?
                Ωkm(conductor_resistance(IEEE738(), c, t * u"°C")) : NaN for t in T]
        vlines!(ax, 100; color = :gray60, linestyle = :dot)
        lines!(ax, T, used; color = (:black, 0.2), linewidth = 8)
        lines!(ax, T, line(25, 75); color = blue, linestyle = :dash, linewidth = 1.5)
        if haskey(points, 200)
            lines!(ax, T, line(25, 200); color = orange, linestyle = :dash, linewidth = 1.5)
        else
            text!(ax, 150, Ωkm(points[75]); text = "no 200 °C value:\nthrows above 100 °C",
                  align = (:center, :center), fontsize = 12, color = :gray40)
        end
        printed = [t for t in (25, 75) if haskey(points, t)]
        scatter!(ax, printed, [Ωkm(points[t]) for t in printed]; color = :black,
                 markersize = 10)
        if haskey(points, 200)
            scatter!(ax, [200], [Ωkm(points[200])]; color = :white, strokecolor = :black,
                     strokewidth = 1.5, markersize = 10)
        end
    end
    linkyaxes!(axes[1], axes[3])
    elements = [LineElement(color = (:black, 0.2), linewidth = 8),
                LineElement(color = blue, linestyle = :dash, linewidth = 1.5),
                LineElement(color = orange, linestyle = :dash, linewidth = 1.5),
                MarkerElement(marker = :circle, color = :black, markersize = 10),
                MarkerElement(marker = :circle, color = :white, strokecolor = :black,
                              strokewidth = 1.5, markersize = 10)]
    labels = ["used (Eq. 33)", "line through 25 °C and 75 °C",
              "line through 25 °C and 200 °C", "printed on the data sheet",
              "not printed"]
    Legend(fig[2, 1:3], elements, labels; orientation = :horizontal, framevisible = false)
    return fig
end

# Thermal rating of one three-phase circuit, in MW at unity power factor, for the
# configurations of the Conductor data page's "Conductors by voltage" table, under the
# data sheets' ampacity conditions (see that page's "Ratings by voltage"): ACSR at 75 °C,
# and ACCC/TW of the same code word, where the ACCC/TW sheet has one, at 180 °C.
function ratings_by_voltage()
    configurations = [(69, "Drake", 1), (69, "Curlew", 1), (115, "Drake", 1),
                      (138, "Hawk", 1), (138, "Drake", 1), (230, "Curlew", 1),
                      (345, "Cardinal", 2), (500, "Chukar", 3), (765, "Tern", 6)]
    weather = Weather(air_temperature = 25u"°C", wind_speed = 2u"ft/s",
                      wind_direction = 0u"°")
    time = SolarTime(day_of_year = 182, solar_time = 12u"hr")
    function megawatts(entry, kV, n, temperature)
        conductor = Conductor(entry; emissivity = 0.5, absorptivity = 0.5)
        span = Span(; conductor, azimuth = 90u"°", latitude = 30u"°", elevation = 0u"m")
        I = steady_state_rating(IEEE738(), span, weather, time, temperature)
        return ustrip(u"MW", sqrt(3) * kV * u"kV" * n * I)
    end
    accc_code_words = [row.code_word for row in ConductorRating.TRANSPOWR_ACCC]
    # One row per configuration, the lowest voltage at the bottom, with a gap between
    # voltages.
    ys = Float64[]
    for (i, (kV, _, _)) in enumerate(configurations)
        same_voltage = i > 1 && kV == configurations[i - 1][1]
        push!(ys, i == 1 ? 0.0 : last(ys) + (same_voltage ? 1.0 : 1.6))
    end
    fig = Figure(size = (820, 480))
    ax = Axis(fig[1, 1]; xscale = log10,
              xlabel = "Thermal rating of one circuit (MW at unity power factor)",
              xticks = [100, 200, 500, 1000, 2000, 5000, 10000],
              xminorticksvisible = true, xminorticks = IntervalsBetween(9),
              yticks = (ys, ["$kV kV   $(n > 1 ? "$n × " : "")$code_word"
                             for (kV, code_word, n) in configurations]),
              ygridvisible = false)
    blue, orange = Makie.wong_colors()[1], Makie.wong_colors()[2]
    for ((kV, code_word, n), y) in zip(configurations, ys)
        acsr = megawatts(TransPowrACSR(code_word), kV, n, 75u"°C")
        scatter!(ax, [acsr], [y]; color = blue, markersize = 12)
        text!(ax, acsr, y; text = string(round(Int, acsr)), align = (:right, :center),
              offset = (-10, 0), fontsize = 11)
        code_word in accc_code_words || continue
        accc = megawatts(TransPowrACCC(code_word), kV, n, 180u"°C")
        lines!(ax, [acsr, accc], [y, y]; color = :gray70)
        scatter!(ax, [accc], [y]; color = orange, markersize = 12)
        text!(ax, accc, y; text = string(round(Int, accc)), align = (:left, :center),
              offset = (10, 0), fontsize = 11)
    end
    xlims!(ax, 50, 15000)
    elements = [MarkerElement(marker = :circle, color = blue, markersize = 12),
                MarkerElement(marker = :circle, color = orange, markersize = 12)]
    labels = ["ACSR at 75 °C", "ACCC/TW of the same code word at 180 °C"]
    Legend(fig[2, 1], elements, labels; orientation = :horizontal, framevisible = false)
    return fig
end

# Drake's wires numbered in the order `ConductorRating.strands` gives them.
function wire_order()
    drake = conductor("Drake")
    wires = ConductorRating.strands(drake.stranding)
    centers = [Point2f(ustrip(u"mm", w.x), ustrip(u"mm", w.y)) for w in wires]
    fig = Figure(size = (420, 440))
    ax = Axis(fig[1, 1]; aspect = DataAspect(), title = "Wire order, Drake",
              xlabel = "mm", ylabel = "mm")
    crosssection!(ax, drake)
    text!(ax, centers; text = string.(eachindex(wires)), align = (:center, :center),
          fontsize = 11, color = [w.material === :steel ? :white : :black for w in wires])
    return fig
end

# Values per layer and per wire. The values are illustrative.
function color_by_value()
    drake = conductor("Drake")
    wires = ConductorRating.strands(drake.stranding)
    fig = Figure(size = (880, 420))
    ax = Axis(fig[1, 1]; aspect = DataAspect(), title = "One value per layer")
    hidedecorations!(ax)
    plt = crosssection!(ax, drake; color = [92.0, 91.6, 90.4, 88.0], colormap = :inferno)
    Colorbar(fig[1, 2], plt; label = "Temperature (°C)")
    ax = Axis(fig[1, 3]; aspect = DataAspect(), title = "One value per wire")
    hidedecorations!(ax)
    height = [w.material === :aluminum ? ustrip(u"mm", w.y) : NaN for w in wires]
    plt = crosssection!(ax, drake; color = height, colormap = :balance,
                        colorrange = (-15, 15), nan_color = :gray80)
    Colorbar(fig[1, 4], plt; label = "Height above center (mm)")
    return fig
end

# The Examples page's figures, drawn by the page's own code: its `@example golden` blocks
# and its plotting block, run in order in a fresh module, so the two cannot drift apart.
# Lines marked `# hide` only display results on the page, so they are left out.
function examples_page()
    page = read(joinpath(@__DIR__, "..", "src", "examples.md"), String)
    page_module = Module(:ExamplesPage)
    for block in eachmatch(r"```(?:@example golden|julia)\n(.*?)```"s, page)
        code = join(filter(!endswith("# hide"), split(block[1], '\n')), '\n')
        include_string(page_module, code)
    end
    # The page defined these after this function started, hence `invokelatest`.
    return Base.invokelatest(getproperty, page_module, :amps_figure),
           Base.invokelatest(getproperty, page_module, :mva_figure)
end

if abspath(PROGRAM_FILE) == @__FILE__
    mkpath(ASSETS)
    for (name, figure) in (("cross_sections", cross_sections), ("families", families),
                           ("wire_order", wire_order), ("color_by_value", color_by_value),
                           ("resistance_curves", resistance_curves),
                           ("ratings_by_voltage", ratings_by_voltage))
        save(joinpath(ASSETS, "$name.svg"), figure())
    end
    amps_figure, mva_figure = examples_page()
    save(joinpath(ASSETS, "golden_vs_new_jersey.svg"), amps_figure)
    save(joinpath(ASSETS, "golden_vs_new_jersey_mva.svg"), mva_figure)
end
