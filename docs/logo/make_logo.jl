# Draws the ConductorRating.jl logo: the cross-section of a stranded ACSR conductor,
# shaded from a hot core in Julia red to a cooler surface in Julia blue, as heat flows
# outward and is lost at the surface.
#
# Run from the repository root:
#
#     julia --project=docs/logo docs/logo/make_logo.jl
#
# Writes docs/src/assets/logo.svg, which Documenter shows in the docs sidebar, and
# docs/src/assets/favicon.ico, the docs site's browser-tab icon.

using CairoMakie
using Colors: JULIA_LOGO_COLORS

"""
    strand_layers(layers)

Strands of concentric layers given as `count => diameter` pairs, innermost first, starting
with the single centre strand. Each layer rests on the one inside it. Returns a
`(pitch_radius, circles)` tuple per layer.
"""
function strand_layers(layers)
    first(first(layers)) == 1 ||
        throw(ArgumentError("the innermost layer must be one centre strand"))
    result = []
    R, dprev = 0.0, 0.0
    for (k, (n, d)) in enumerate(layers)
        R = k == 1 ? 0.0 : R + (dprev + d) / 2
        k == 1 || n * asin(d / 2R) < π + 1e-9 ||  # 6 around 1 touch exactly
            throw(ArgumentError("$n strands of diameter $d overlap at pitch radius $R"))
        offset = isodd(k) ? π / n : 0.0  # stagger alternate layers, as in a real lay
        θ = 2π .* (0:n-1) ./ n .+ offset
        push!(result, (R, [Circle(Point2f(R * cos(t), R * sin(t)), d / 2) for t in θ]))
        dprev = d
    end
    return result
end

"""
    draw_logo(; layers, gap, rings, size)

Figure with a transparent background. `layers` as in [`strand_layers`](@ref); `gap` is
the space around each strand as a fraction of its diameter; `rings` is the number of
faint isotherm rings drawn around the conductor.
"""
function draw_logo(;
    layers = (1 => 0.8, 6 => 0.8, 10 => 1.0, 16 => 1.0),  # 26/7 ACSR
    gap = 0.06,
    rings = 0,
    size = 512,
)
    (; red, purple, blue) = JULIA_LOGO_COLORS
    heat = cgrad([red, purple, blue])
    strands = strand_layers(layers)
    Rlast = first(last(strands))
    Rout = Rlast + last(last(layers)) / 2  # outer radius of the conductor
    Rmax = Rout + 0.6 * rings

    fig = Figure(; size = (size, size), backgroundcolor = :transparent, figure_padding = 0)
    ax = Axis(fig[1, 1]; aspect = DataAspect(), backgroundcolor = :transparent)
    hidedecorations!(ax)
    hidespines!(ax)
    limits!(ax, -1.02Rmax, 1.02Rmax, -1.02Rmax, 1.02Rmax)

    for k in 1:rings
        alpha = 0.7 * (1 - (k - 1) / rings)
        arc!(ax, Point2f(0), Rout + 0.6k, 0, 2π; color = (blue, alpha), linewidth = 3)
    end
    for (R, circles) in strands
        color = heat[R / Rlast]
        # Scatter markers, not poly!: Cairo writes them as true circles, not triangles.
        scatter!(ax, [c.center for c in circles]; color, marker = Circle,
            markersize = [2c.r * (1 - gap) for c in circles], markerspace = :data)
    end
    return fig
end

"""
    save_favicon(path; sizes = (16, 32, 48))

Writes the logo to `path` as an ICO file holding one PNG image per size in `sizes`
(pixels, at most 256). Cairo draws each size from the vector logo, so small sizes stay
sharp.
"""
function save_favicon(path; sizes = (16, 32, 48))
    all(s -> 1 <= s <= 256, sizes) ||
        throw(ArgumentError("ICO sizes must be 1 to 256 pixels, got $sizes"))
    pngs = map(sizes) do s
        png = tempname() * ".png"
        save(png, draw_logo(; size = s); px_per_unit = 1)
        return read(png)
    end
    open(path, "w") do io
        # ICO header, then a 16-byte directory entry per image; little-endian throughout.
        write(io, htol(UInt16(0)), htol(UInt16(1)), htol(UInt16(length(sizes))))
        offset = 6 + 16 * length(sizes)
        for (s, png) in zip(sizes, pngs)
            write(io, UInt8(s % 256), UInt8(s % 256), 0x00, 0x00)  # 0 means 256
            write(io, htol(UInt16(1)), htol(UInt16(32)))  # colour planes, bits per pixel
            write(io, htol(UInt32(length(png))), htol(UInt32(offset)))
            offset += length(png)
        end
        foreach(png -> write(io, png), pngs)
    end
    return path
end

if abspath(PROGRAM_FILE) == @__FILE__
    assets = joinpath(@__DIR__, "..", "src", "assets")
    mkpath(assets)
    save(joinpath(assets, "logo.svg"), draw_logo())
    save_favicon(joinpath(assets, "favicon.ico"))
end
