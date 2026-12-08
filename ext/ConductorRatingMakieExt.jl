# Makie recipe for the cross-section of a stranded conductor; see
# `ConductorRating.crosssection` for its documentation.
module ConductorRatingMakieExt

using ConductorRating: ConductorRating, Conductor, DataSheetEntry, Stranding, per_strand,
                       strands
import ConductorRating: crosssection, crosssection!
using Makie
using Unitful: @u_str, ustrip

"""
Cross-section of a stranded conductor: a circle per round wire, a sector per trapezoidal
wire; see `ConductorRating.crosssection`.
"""
Makie.@recipe CrossSection (stranding,) begin
    "By material, or one color or number for all wires, or one per layer or per wire."
    color = Makie.automatic
    "Color of aluminum wires when `color` is not given: light silver."
    aluminumcolor = Makie.RGBf(0.83, 0.84, 0.86)
    "Color of aluminum alloy wires when `color` is not given: light blue-gray."
    alloycolor = Makie.RGBf(0.68, 0.76, 0.85)
    "Color of steel wires when `color` is not given: dark gray."
    steelcolor = Makie.RGBf(0.40, 0.42, 0.46)
    "Color of composite-core wires when `color` is not given: tan."
    compositecolor = Makie.RGBf(0.82, 0.70, 0.50)
    colormap = @inherit colormap :viridis
    colorrange = Makie.automatic
    nan_color = :transparent
    strokecolor = :black
    strokewidth = 0.5
    "Length unit of the axes."
    unit = u"mm"
end

Makie.plottype(::Stranding) = CrossSection
Makie.plottype(::Conductor) = CrossSection
Makie.plottype(::DataSheetEntry) = CrossSection

function Makie.convert_arguments(::Type{<:CrossSection}, conductor::Conductor)
    if conductor.stranding === nothing
        throw(ArgumentError("the conductor has no `stranding` to draw"))
    end
    return (conductor.stranding,)
end

Makie.convert_arguments(::Type{<:CrossSection}, entry::DataSheetEntry) =
    (Stranding(entry),)

# Round wires are drawn as circles with `scatter`, trapezoidal wires as sectors with
# `poly`, sharing one color range.
function Makie.plot!(plot::CrossSection)
    inputs = [:stranding, :color, :colorrange, :aluminumcolor, :alloycolor, :steelcolor,
              :compositecolor, :unit]
    outputs = [:centers, :diameters, :circle_colors, :sectors, :sector_colors,
               :wire_colorrange]
    map!(plot, inputs, outputs) do stranding, color, colorrange, aluminum, aluminum_alloy,
                                   steel, composite, unit
        wires = strands(stranding)
        palette = (; aluminum, aluminum_alloy, steel, composite)
        colors = wire_colors(stranding, wires, color, palette)
        round = [haskey(wire, :diameter) for wire in wires]
        circles, trapezoids = wires[round], wires[.!round]
        centers = [Point2f(ustrip(unit, wire.x), ustrip(unit, wire.y)) for wire in circles]
        diameters = [Float32(ustrip(unit, wire.diameter)) for wire in circles]
        sectors = Makie.GeometryBasics.Polygon{2,Float32}[sector(wire, unit)
                                                          for wire in trapezoids]
        if colorrange === Makie.automatic && colors isa AbstractVector{<:Real}
            values = filter(!isnan, colors)
            isempty(values) || (colorrange = extrema(values))
        end
        pick(wanted) = colors isa AbstractVector ? colors[wanted] : colors
        return centers, diameters, pick(round), sectors, pick(.!round), colorrange
    end
    scatter!(plot, plot.centers; color = plot.circle_colors, marker = Circle,
             markersize = plot.diameters, markerspace = :data, colormap = plot.colormap,
             colorrange = plot.wire_colorrange, nan_color = plot.nan_color,
             strokecolor = plot.strokecolor, strokewidth = plot.strokewidth)
    poly!(plot, plot.sectors; color = plot.sector_colors, colormap = plot.colormap,
          colorrange = plot.wire_colorrange, nan_color = plot.nan_color,
          strokecolor = plot.strokecolor, strokewidth = plot.strokewidth)
    return plot
end

# Both child plots share the colormap and color range; `Colorbar` takes the first's.
Makie.extract_colormap(plot::CrossSection) = Makie.extract_colormap_recursive(plot.plots[1])

# The sector a trapezoidal wire fills, as a polygon with its arcs in straight segments.
function sector(wire, unit)
    r1, r2 = ustrip(unit, wire.inner_radius), ustrip(unit, wire.outer_radius)
    θ1, θ2 = wire.angles
    arc(r, from, to) = [Point2f(r * cos(θ), r * sin(θ))
                        for θ in range(from, to; length = 24)]
    return Makie.GeometryBasics.Polygon([arc(r2, θ1, θ2); arc(r1, θ2, θ1)])
end

function wire_colors(stranding, wires, color, palette)
    if color === Makie.automatic
        return [Makie.to_color(palette[wire.material]) for wire in wires]
    elseif color isa AbstractVector
        values = per_strand(stranding, color)
        all(value -> value isa Real, values) && return float.(values)
        return Makie.to_color.(values)
    end
    return color  # one color or number for every wire
end

end
