# The plots, drawn with Makie (CairoMakie): as SVG images in the GUI, and in reports.
# Each `plot_...!` draws into a place in a figure (`figure[1, 1]`); each `plot_...`
# makes a figure of its own.

using Makie: Makie, Figure, Axis, GridLayout, Label, Legend, lines!, band!, hlines!,
    vlines!, vspan!, hist!, stairs!, poly!, linesegments!, scatter!, barplot!, axislegend,
    linkyaxes!, colsize!, rowsize!, Relative, Auto, Point2f, hidedecorations!,
    hidespines!, DataAspect, LineElement

const SCENARIO_COLORS = Makie.wong_colors()
scenario_color(k) = SCENARIO_COLORS[mod1(k, length(SCENARIO_COLORS))]

const GROUND = Makie.RGBf(0.55, 0.45, 0.33)
const CLEARANCE = Makie.RGBf(0.80, 0.13, 0.18)
const STEEL = Makie.RGBf(0.35, 0.38, 0.42)

# A structure in side view at x (in `scale`, the distance unit per m), its conductor
# attached at height h (m, shown in `hs` per m): a schematic, not to a design. Widths are
# drawn WIDEN times true, so that a structure shows beside a span of hundreds of meters.
const WIDEN = 3
function draw_structure!(ax, shape, x, h, scale, hs)
    p(dx, y) = Point2f(x + WIDEN * dx * scale, y * hs)
    arm = h + 2.5                                   # insulator length, schematic
    if shape === :lattice
        top, base, waist = arm + 8, 4.0, 1.5
        outline = [p(-base, 0), p(-waist, arm), p(-waist, top), p(waist, top),
                   p(waist, arm), p(base, 0)]
        lines!(ax, outline; color = STEEL, linewidth = 1.5)
        n = 5
        ys = range(0, arm; length = n + 1)
        halfwidth(y) = base + (waist - base) * y / arm
        segs = Point2f[]
        for k in 1:n
            y1, y2 = ys[k], ys[k+1]
            push!(segs, p(-halfwidth(y1), y1), p(halfwidth(y2), y2),
                p(halfwidth(y1), y1), p(-halfwidth(y2), y2))
        end
        linesegments!(ax, segs; color = STEEL, linewidth = 0.7)
        linesegments!(ax, [p(-7, arm), p(7, arm)]; color = STEEL, linewidth = 2)
    elseif shape === :hframe
        top = arm + 1.5
        linesegments!(ax, [p(-1, 0), p(-1, top), p(1, 0), p(1, top)];
            color = Makie.RGBf(0.45, 0.30, 0.15), linewidth = 2.5)
        linesegments!(ax, [p(-4, arm), p(4, arm)];
            color = Makie.RGBf(0.45, 0.30, 0.15), linewidth = 2.5)
    else                                             # :monopole
        top = arm + 6
        poly!(ax, [p(-0.9, 0), p(-0.4, top), p(0.4, top), p(0.9, 0)]; color = STEEL)
        linesegments!(ax, [p(0, arm), p(3.5, arm)]; color = STEEL, linewidth = 2)
    end
    linesegments!(ax, [p(0, h), p(0, arm)]; color = :black, linewidth = 1.5)
    return nothing
end

# The conductor at a temperature T (°C), in the display units: (x, y).
function conductor_profile(line, T, display)
    x, y = Sag.catenary_profile(line.sag, T * u"°C")
    return x .* in_unit(1, u"m", display.distance), y .* in_unit(1, u"m", display.height)
end

# The span in side view: ground, structures and the required clearance, and the
# conductor at each of `curves`, `(T, label, style)` with T in °C.
function draw_span!(ax, line, display; curves = ())
    S = ustrip(u"m", line.span_length)
    scale = in_unit(1, u"m", display.distance)
    hs = in_unit(1, u"m", display.height)
    h = ustrip(u"m", line.attachment_height)
    clearance = ustrip(u"m", line.ground_clearance)
    margin = 0.06S
    band!(ax, [-margin, S + margin] .* scale, [-0.06h, -0.06h] .* hs, [0, 0];
        color = (GROUND, 0.35))
    lines!(ax, [-margin, S + margin] .* scale, [0, 0]; color = GROUND, linewidth = 1.5)
    lines!(ax, [-margin, S + margin] .* scale, fill(clearance * hs, 2); color = CLEARANCE,
        linestyle = :dash, label = "Required clearance")
    for x in (0.0, S)
        draw_structure!(ax, line.structure.shape, x * scale, h, scale, hs)
    end
    for (T, label, style) in curves
        lines!(ax, conductor_profile(line, T, display)...; label, style...)
    end
    ax.xlabel = "Distance ($(pretty_unit(display.distance)))"
    ax.ylabel = "Height ($(pretty_unit(display.height)))"
    return nothing
end

# The others first, then the selected one, so that it is drawn on top; and how strongly
# each is drawn.
drawing_order(n, selected) = [setdiff(1:n, selected); selected]
strength(k, selected; strong = 1.0, faint = 0.4) = k == selected ? strong : faint

"""
    plot_rating_and_sag!(place, scenarios, display; colors, selected = 1)

Scenarios of one line (its weather cases), `scenarios[selected]` drawn strongest and
the others fainter: the span at each one's operating current, with the conductor at its
median temperature and the band its 95% range of temperatures covers; beside it, on the
same height axis, the distribution of the conductor's lowest point; below, the
distribution of the rating, with the rating at the entered weather (solid) and the
selected scenario's operating current (dashed).
"""
function plot_rating_and_sag!(place, scenarios, display;
        colors = scenario_color.(eachindex(scenarios)), selected = 1)
    allequal(x.line.name for x in scenarios) || throw(ArgumentError(
        "the scenarios drawn together must be of one line"))
    gl = GridLayout(place)
    s = scenarios[selected]
    line = s.line
    hs = in_unit(1, u"m", display.height)
    I(x) = rating_value(line, x, display)
    order = drawing_order(length(scenarios), selected)
    profile = Axis(gl[1, 1]; title = "$(line.name): span at the operating current")
    draw_span!(profile, line, display)
    for k in order
        x, c = scenarios[k], colors[k]
        t = x.temperature_range
        xs, ylow = conductor_profile(line, t.high, display)
        _, yhigh = conductor_profile(line, t.low, display)
        band!(profile, xs, ylow, yhigh; color = (c, strength(k, selected; strong = 0.3,
            faint = 0.12)))
        lines!(profile, conductor_profile(line, t.median, display)...;
            color = (c, strength(k, selected; faint = 0.6)),
            linewidth = k == selected ? 2.5 : 1.5,
            label = string(x.weather.name, ", ", rating_text(line, x.current, display),
                ": median, 95% band"))
    end
    lines!(profile, conductor_profile(line, ustrip(u"°C", line.maximum_temperature),
        display)...; color = :black, linestyle = :dot, linewidth = 1.5,
        label = "At the maximum temperature")
    axislegend(profile; position = :ct, framevisible = false, labelsize = 11)
    side = Axis(gl[1, 2]; title = "Lowest point", xlabel = "Share of draws")
    heights = reduce(vcat, [x.heights for x in scenarios]) .* hs
    edges = range(minimum(heights), maximum(heights) + 1e-9; length = 41)
    for k in order
        hist!(side, scenarios[k].heights .* hs; direction = :x, bins = edges,
            normalization = :probability,
            color = (colors[k], strength(k, selected; strong = 0.6, faint = 0.25)))
    end
    hlines!(side, [ustrip(u"m", line.ground_clearance) * hs]; color = CLEARANCE,
        linestyle = :dash)
    hlines!(side, [s.height_range.low, s.height_range.high] .* hs; color = colors[selected],
        linestyle = :dot)
    linkyaxes!(profile, side)
    side.yticklabelsvisible = false
    r = s.rating_range
    rating = Axis(gl[2, 1:2]; xlabel = rating_axis(display), ylabel = "Share of draws",
        title = "Rating over the uncertain inputs, $(s.weather.name): 95% " *
            rating_range_text(line, r.low, r.high, display))
    ratings = I.(reduce(vcat, [x.ratings for x in scenarios]))
    edges = range(minimum(ratings), maximum(ratings) + 1e-9; length = 61)
    vspan!(rating, [I(r.low)], [I(r.high)]; color = (colors[selected], 0.12))
    for k in order
        x, c = scenarios[k], colors[k]
        hist!(rating, I.(x.ratings); bins = edges, normalization = :probability,
            color = (c, strength(k, selected; strong = 0.6, faint = 0.25)))
        vlines!(rating, [I(x.rating)]; color = (c, strength(k, selected; faint = 0.7)),
            linewidth = k == selected ? 2.5 : 1.5)
    end
    vlines!(rating, [I(s.current)]; color = :black, linestyle = :dash,
        label = "Operating current, $(s.weather.name)")
    axislegend(rating; position = :rt, framevisible = false, labelsize = 11)
    colsize!(gl, 2, Relative(0.2))
    rowsize!(gl, 2, Relative(0.35))
    return gl
end

"""
    plot_ratings!(place, scenarios, display; colors)

The distribution of the rating of each scenario, with its rating at the entered
weather as a vertical line.
"""
function plot_ratings!(place, scenarios, display;
        colors = scenario_color.(eachindex(scenarios)))
    ax = Axis(place; xlabel = rating_axis(display), ylabel = "Share of draws",
        title = "Ratings over the uncertain inputs")
    # Each scenario's own line: power depends on its voltage and conductors per phase.
    I(s, x) = rating_value(s.line, x, display)
    all_ratings = reduce(vcat, [I.(Ref(s), s.ratings) for s in scenarios])
    edges = range(minimum(all_ratings), maximum(all_ratings); length = 61)
    for (s, c) in zip(scenarios, colors)
        hist!(ax, I.(Ref(s), s.ratings); bins = edges, normalization = :probability,
            color = (c, 0.35), strokecolor = c, strokewidth = 1, label = s.name)
        vlines!(ax, [I(s, s.rating)]; color = c, linewidth = 2)
    end
    axislegend(ax; position = :rt, framevisible = false, labelsize = 11)
    return ax
end

"""
    plot_timeline!(place, scenarios, display; colors, selected = 1)

The emergency timeline of scenarios of one line (its weather cases),
`scenarios[selected]` drawn strongest: the current, and the conductor temperature by
IEEE 738's steps, before and after the contingency at time 0; for the selected
scenario, also the temperature by the ODE solver.
"""
function plot_timeline!(place, scenarios, display;
        colors = scenario_color.(eachindex(scenarios)), selected = 1)
    gl = GridLayout(place)
    s = scenarios[selected]
    d = s.dynamic
    if d isa String
        Label(gl[1, 1], "$(s.name): no emergency timeline: $d"; tellwidth = false)
        return gl
    end
    minutes(t) = t / 60
    I(x) = rating_value(s.line, x, display)
    T(x) = in_unit(x, u"°C", display.temperature)
    edges = [-d.pre; [p.start for p in d.periods]; last(d.periods).stop]
    currents(d) = [d.operating; [p.current for p in d.periods]]
    order = [k for k in drawing_order(length(scenarios), selected)
             if !(scenarios[k].dynamic isa String)]
    top = Axis(gl[1, 1]; ylabel = in_power(display) ?
        "Power ($(rating_unit(display)))" : "Current ($(rating_unit(display)))",
        title = "$(s.line.name): operating, emergency, post-emergency")
    bottom = Axis(gl[2, 1]; xlabel = "Minutes after the contingency",
        ylabel = "Conductor temperature ($(pretty_unit(display.temperature)))")
    hlines!(bottom, [T(ustrip(u"°C", s.line.emergency_temperature))]; color = CLEARANCE,
        linestyle = :dash, label = "Emergency temperature")
    hlines!(bottom, [T(ustrip(u"°C", s.line.maximum_temperature))]; color = :black,
        linestyle = :dot, label = "Maximum temperature")
    for k in order
        x, c = scenarios[k], colors[k]
        dk = x.dynamic
        stairs!(top, minutes.(edges), I.([currents(dk); last(currents(dk))]);
            step = :post, color = (c, strength(k, selected; faint = 0.5)),
            linewidth = k == selected ? 2.5 : 1.5)
        lines!(bottom, minutes.(dk.ieee.time), T.(dk.ieee.temperature);
            color = (c, strength(k, selected; faint = 0.5)),
            linewidth = k == selected ? 2.5 : 1.5,
            label = "$(x.weather.name), IEEE 738 steps")
    end
    lines!(bottom, minutes.(d.ode.time), T.(d.ode.temperature); color = :black,
        linestyle = :dash, linewidth = 1.2, label = "$(s.weather.name), ODE solver (Tsit5)")
    all_currents = reduce(vcat, [currents(scenarios[k].dynamic) for k in order])
    Makie.ylims!(top, 0.9 * I(minimum(all_currents)), 1.12 * I(maximum(all_currents)))
    for (p, c) in zip(d.periods, currents(d)[2:end])
        Makie.text!(top, minutes((p.start + p.stop) / 2), I(c); text = p.name,
            align = (:center, :bottom), fontsize = 11, offset = (0, 4))
    end
    for ax in (top, bottom)
        vlines!(ax, minutes.(edges[2:end-1]); color = (:gray, 0.5), linewidth = 1)
    end
    Makie.linkxaxes!(top, bottom)
    top.xticklabelsvisible = false
    # below the axes: the curves of other lines would run into a legend inside them
    Legend(gl[3, 1], bottom; orientation = :horizontal, nbanks = 2, framevisible = false,
        labelsize = 11, tellheight = true)
    return gl
end

"""
    plot_sensitivity!(place, scenarios, display; colors, selected = 1)

How the rating changes with each uncertain input, for scenarios of one line (its
weather cases), `scenarios[selected]` drawn strongest: the rating as each input is swept,
the others as entered, with the selected scenario's entered value (a dot), its 95% range
(shaded) and the slope there; and the share of the selected scenario's rating variance
due to each input over the draws. See `sensitivity`.
"""
function plot_sensitivity!(place, scenarios, display;
        colors = scenario_color.(eachindex(scenarios)), selected = 1)
    allequal(x.line.name for x in scenarios) || throw(ArgumentError(
        "the scenarios drawn together must be of one line"))
    gl = GridLayout(place)
    s = scenarios[selected]
    I(x) = rating_value(s.line, x, display)
    current = rating_unit(display)
    order = drawing_order(length(scenarios), selected)
    temperature(x) = in_unit(x, u"°C", display.temperature)
    convert = Dict(:air_temperature => temperature)
    unit = Dict(:air_temperature => " ($(pretty_unit(display.temperature)))",
        :wind_speed => " (m/s)", :wind_angle => " (°)")
    log_speed = all(x -> ustrip(x.weather.wind_speed) > 0, scenarios)
    Label(gl[1, 1:3], "$(s.line.name): the rating as each input varies, the others " *
        "as entered"; tellwidth = false, font = :bold)
    places = [(2, 1), (2, 2), (2, 3), (3, 1), (3, 2)]
    axes = map(enumerate(s.sensitivity.inputs)) do (i, input)
        r, c = places[i]
        f = get(convert, input.key, identity)
        sign = input.slope > 0 ? "+" : ""
        ax = Axis(gl[r, c]; xlabel = input.label * get(unit, input.key, ""),
            ylabel = c == 1 ? rating_axis(display) : "",
            title = "Slope: $sign$(fmt(I(input.slope))) $current per $(input.per_text)",
            titlesize = 12, titlefont = :regular,
            xscale = input.key == :wind_speed && log_speed ? log10 : identity)
        input.key == :wind_angle && (ax.xticks = -360:90:720)
        input.key == :wind_speed && log_speed &&
            (ax.xticks = [0.05, 0.1, 0.2, 0.5, 1, 2, 5, 10, 20, 50])
        lo, hi = input.range95
        hi > lo && vspan!(ax, [f(lo)], [f(hi)]; color = (colors[selected], 0.15))
        for k in order
            x = scenarios[k].sensitivity.inputs[i]
            lines!(ax, f.(x.xs), I.(x.ratings);
                color = (colors[k], strength(k, selected; faint = 0.5)),
                linewidth = k == selected ? 2.5 : 1.5)
        end
        scatter!(ax, [f(input.entered)], [I(s.rating)]; color = colors[selected],
            markersize = 9, strokecolor = :black, strokewidth = 1)
        ax
    end
    linkyaxes!(axes...)
    for k in (2, 3, 5)
        axes[k].yticklabelsvisible = false
    end
    sh = s.sensitivity.shares
    values = 100 .* [sh.air_temperature, sh.wind_speed, sh.wind_angle, sh.surface]
    s.sensitivity.spread ? push!(values, max(0, 100 - sum(values))) : push!(values, 0)
    names = ["Air temperature", "Wind speed", "Wind angle", "Surface (ε, α)",
        "Interaction"]
    # Outside: the bars' labels stay in their cell, so the columns above keep in line.
    bars = Axis(gl[3, 3]; yticks = (1:5, names), yreversed = true,
        alignmode = Makie.Outside(),
        xlabel = "Share of the rating's variance (%)", xlabelsize = 12, titlesize = 12,
        titlefont = :regular, title = s.sensitivity.spread ? s.weather.name :
            "Every input is exact: no spread")
    barplot!(bars, 1:5, values; direction = :x,
        color = [fill((colors[selected], 0.7), 4); (:gray, 0.5)],
        bar_labels = string.(round.(Int, values), "%"), label_size = 11)
    Makie.xlims!(bars, 0, 115)
    key = GridLayout(gl[4, 1:3])
    if length(scenarios) > 1
        Legend(key[1, 1], [LineElement(; color = colors[k],
                linewidth = k == selected ? 2.5 : 1.5) for k in eachindex(scenarios)],
            [x.weather.name for x in scenarios]; orientation = :horizontal,
            framevisible = false, labelsize = 11, tellheight = true, halign = :right)
    end
    Label(key[1, 2], "Dot: $(s.weather.name) as entered; shaded: its 95% range";
        fontsize = 11, halign = :left)
    return gl
end

"""
    plot_inputs!(place, line, display)

A line as entered: its conductor's cross-section, to scale, and its span at the
reference, maximum and emergency temperatures.
"""
function plot_inputs!(place, line, display)
    gl = GridLayout(place)
    section = Axis(gl[1, 1]; aspect = DataAspect(), title = line.conductor.name,
        titlesize = 12)
    hidedecorations!(section)
    hidespines!(section)
    ConductorRating.crosssection!(section, line.conductor)
    span = Axis(gl[1, 2]; title = "$(line.name): $(line.structure.name)")
    temperature(T) = ustrip(u"°C", T)
    label(text, T) = "$text, $(degrees(temperature(T), display))"
    colors = Makie.wong_colors()
    draw_span!(span, line, display; curves = [
        (temperature(line.reference_temperature),
         label("Reference", line.reference_temperature), (; color = colors[1])),
        (temperature(line.maximum_temperature),
         label("Maximum", line.maximum_temperature), (; color = colors[2])),
        (temperature(line.emergency_temperature),
         label("Emergency", line.emergency_temperature), (; color = colors[6]))])
    axislegend(span; position = :ct, framevisible = false, labelsize = 11, nbanks = 2)
    colsize!(gl, 1, Relative(0.25))
    return gl
end

"""
    plot_rating_and_sag(scenario; units)
    plot_rating_and_sag(scenarios; units, colors, selected = 1)
    plot_ratings(scenarios; units)
    plot_timeline(scenario; units)
    plot_timeline(scenarios; units, colors, selected = 1)
    plot_sensitivity(scenario; units)
    plot_sensitivity(scenarios; units, colors, selected = 1)
    plot_inputs(line; units)

Each plot in a figure of its own; `units` is the study's `display`. Given a vector of
scenarios of one line, `plot_rating_and_sag`, `plot_timeline` and `plot_sensitivity`
draw them together, `scenarios[selected]` strongest, as the GUI does.
"""
function plot_rating_and_sag(scenarios::AbstractVector; units,
        colors = scenario_color.(eachindex(scenarios)), selected = 1)
    figure = Figure(; size = (900, 640))
    plot_rating_and_sag!(figure[1, 1], scenarios, units; colors, selected)
    return figure
end
plot_rating_and_sag(s; units, color = scenario_color(1)) =
    plot_rating_and_sag([s]; units, colors = [color])

function plot_ratings(scenarios; units, colors = scenario_color.(eachindex(scenarios)))
    figure = Figure(; size = (900, 420))
    plot_ratings!(figure[1, 1], scenarios, units; colors)
    return figure
end

function plot_timeline(scenarios::AbstractVector; units,
        colors = scenario_color.(eachindex(scenarios)), selected = 1)
    figure = Figure(; size = (900, 560))
    plot_timeline!(figure[1, 1], scenarios, units; colors, selected)
    return figure
end
plot_timeline(s; units, color = scenario_color(1)) =
    plot_timeline([s]; units, colors = [color])

function plot_sensitivity(scenarios::AbstractVector; units,
        colors = scenario_color.(eachindex(scenarios)), selected = 1)
    figure = Figure(; size = (900, 640))
    plot_sensitivity!(figure[1, 1], scenarios, units; colors, selected)
    return figure
end
plot_sensitivity(s; units, color = scenario_color(1)) =
    plot_sensitivity([s]; units, colors = [color])

function plot_inputs(line; units)
    figure = Figure(; size = (900, 380))
    plot_inputs!(figure[1, 1], line, units)
    return figure
end
