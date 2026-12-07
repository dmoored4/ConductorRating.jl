# Makie recipe for the cross-section of a stranded conductor; see
# `ConductorRating.crosssection` for its documentation.
module ConductorRatingMakieExt

using ConductorRating: ConductorRating, Conductor, Stranding, per_strand, strands
import ConductorRating: crosssection, crosssection!
using Makie
using Unitful: @u_str, ustrip

"""
Cross-section of a stranded conductor, one circle per wire; see
`ConductorRating.crosssection`.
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

function Makie.convert_arguments(::Type{<:CrossSection}, conductor::Conductor)
    if conductor.stranding === nothing
        throw(ArgumentError("the conductor has no `stranding` to draw"))
    end
    return (conductor.stranding,)
end

function Makie.plot!(plot::CrossSection)
    inputs = [:stranding, :color, :aluminumcolor, :alloycolor, :steelcolor, :unit]
    map!(plot, inputs, [:centers, :diameters, :wire_colors]) do stranding, color,
                                                               aluminum, aluminum_alloy,
                                                               steel, unit
        wires = strands(stranding)
        centers = [Point2f(ustrip(unit, wire.x), ustrip(unit, wire.y)) for wire in wires]
        diameters = [Float32(ustrip(unit, wire.diameter)) for wire in wires]
        palette = (; aluminum, aluminum_alloy, steel)
        return centers, diameters, wire_colors(stranding, wires, color, palette)
    end
    scatter!(plot, plot.centers; color = plot.wire_colors, marker = Circle,
             markersize = plot.diameters, markerspace = :data, colormap = plot.colormap,
             colorrange = plot.colorrange, nan_color = plot.nan_color,
             strokecolor = plot.strokecolor, strokewidth = plot.strokewidth)
    return plot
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
