# Draws the figures on the docs' Plotting page with the package's Makie extension, so the
# docs build does not need Makie. Run from the repository root after changing the recipe
# or the data:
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

if abspath(PROGRAM_FILE) == @__FILE__
    mkpath(ASSETS)
    for (name, figure) in (("cross_sections", cross_sections), ("families", families),
                           ("wire_order", wire_order), ("color_by_value", color_by_value))
        save(joinpath(ASSETS, "$name.svg"), figure())
    end
end
