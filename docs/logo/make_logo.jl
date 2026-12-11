# Draws the ConductorRating.jl logo: the cross-section of a stranded ACSR conductor,
# shaded from a hot core in Julia red to a cooler surface in Julia blue, as heat flows
# outward and is lost at the surface.
#
# Run from the repository root:
#
#     julia --project=docs/logo docs/logo/make_logo.jl
#
# Writes docs/src/assets/logo.svg, which Documenter shows in the docs sidebar, and
# docs/src/assets/favicon.ico, the docs site's browser-tab icon. The icon is a simpler
# ACCC/TW cross-section in the same colors: the logo's 33 strands blur together at 16 px.
# Also writes docs/src/assets/preview.png, the card shown when the docs or the repository
# are linked elsewhere. Documenter adds it to the docs' og:image tags; for the repository,
# upload it by hand in the repository's Settings → General → Social preview.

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

Figure with a transparent background holding [`logo!`](@ref).
"""
function draw_logo(; size = 512, kwargs...)
    fig = Figure(; size = (size, size), backgroundcolor = :transparent, figure_padding = 0)
    logo!(Axis(fig[1, 1]); kwargs...)
    return fig
end

"""
    logo!(ax; layers, gap, rings)

Draws the logo in `ax`, with a transparent background and no decorations. `layers` as in
[`strand_layers`](@ref); `gap` is the space around each strand as a fraction of its
diameter; `rings` is the number of faint isotherm rings drawn around the conductor.
"""
function logo!(ax;
    layers = (1 => 0.8, 6 => 0.8, 10 => 1.0, 16 => 1.0),  # 26/7 ACSR
    gap = 0.06,
    rings = 0,
)
    (; red, purple, blue) = JULIA_LOGO_COLORS
    heat = cgrad([red, purple, blue])
    strands = strand_layers(layers)
    Rlast = first(last(strands))
    Rout = Rlast + last(last(layers)) / 2  # outer radius of the conductor
    Rmax = Rout + 0.6 * rings

    ax.aspect = DataAspect()
    ax.backgroundcolor = :transparent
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
    return ax
end

"""
    draw_card(; size)

Figure for link previews of the docs and of the GitHub repository (Settings → General →
Social preview): the logo beside the package name and a tagline, on white. `size` is in
pixels; GitHub recommends 1280 × 640. Everything stays inside a margin of `size[2] / 8`
(80 px at 640), the border GitHub's template asks for because some sites crop the edges.
"""
function draw_card(; size = (1280, 640))
    margin = size[2] / 8
    fig = Figure(; size, backgroundcolor = :white, figure_padding = margin)
    logo = size[2] - 3margin  # leaves the text room within the margin
    logo!(Axis(fig[1, 1]; width = logo, height = logo))
    text = fig[1, 2] = GridLayout(; valign = :center, halign = :left, rowgap = 16)
    Label(text[1, 1], "ConductorRating.jl"; fontsize = 70, font = :bold,
          halign = :left, color = :gray10)
    Label(text[2, 1], "Thermal ratings of bare overhead conductors"; fontsize = 32,
          halign = :left, color = :gray25)
    Label(text[3, 1], "IEEE Std 738-2023 in Julia"; fontsize = 28, halign = :left,
          color = JULIA_LOGO_COLORS.blue)
    colgap!(fig.layout, margin / 2)
    # Fails rather than saving a card whose edges some sites would crop.
    resize_to_layout!(fig)
    needed = fig.scene.viewport[].widths
    all(needed .<= size) ||
        error("the card's contents need $needed pixels, more than $size")
    resize!(fig, size...)
    return fig
end

"""
    draw_favicon(; core, layers, gap, size)

Figure with a transparent background: the cross-section of an ACCC/TW conductor, its
composite core in Julia red and each layer of trapezoidal aluminum wires in one color,
purple then blue. `core` is the core diameter as a fraction of the outside diameter,
`layers` the number of wires in each aluminum layer, center out, and `gap` the space
between wires and layers as a fraction of the outside diameter.
"""
function draw_favicon(;
    core = 0.235 / 0.720,  # TransPowr ACCC/TW Linnet: core and outside diameter, in
    layers = (6, 10),  # the sheet's drawing of the 16/1 construction
    gap = 0.03,  # about half a pixel at 16 px: wider breaks up the image
    size = 32,
)
    (; red, purple, blue) = JULIA_LOGO_COLORS
    heat = cgrad([red, purple, blue])
    colors = [heat[x] for x in range(0, 1; length = length(layers) + 1)]
    g = 2gap  # the outside radius is 1
    t = (1 - core) / length(layers)  # equally thick, as the sheet's drawings show them

    fig = Figure(; size = (size, size), backgroundcolor = :transparent, figure_padding = 0)
    ax = Axis(fig[1, 1]; aspect = DataAspect(), backgroundcolor = :transparent)
    hidedecorations!(ax)
    hidespines!(ax)
    limits!(ax, -1, 1, -1, 1)

    poly!(ax, Circle(Point2f(0), core - g / 2); color = colors[1])
    arc(r, from, to) = [Point2f(r * cos(θ), r * sin(θ))
                        for θ in range(from, to; length = 16)]
    δ(r) = asin(g / 2r)  # sides parallel to the radius, so each gap is equally wide
    for (k, n) in enumerate(layers)
        r1, r2 = core + (k - 1) * t + g / 2, core + k * t - g / 2
        offset = π / 2 + (iseven(k) ? π / n : 0.0)  # stagger alternate layers
        wires = map(0:n-1) do i
            θ1, θ2 = offset .+ 2π .* (i, i + 1) ./ n
            outer = arc(r2, θ1 + δ(r2), θ2 - δ(r2))
            inner = arc(r1, θ2 - δ(r1), θ1 + δ(r1))
            Makie.GeometryBasics.Polygon([outer; inner])
        end
        poly!(ax, wires; color = colors[k + 1])
    end
    return fig
end

"""
    save_favicon(path; sizes = (16, 32, 48))

Writes [`draw_favicon`](@ref) to `path` as an ICO file holding one PNG image per size in
`sizes` (pixels, at most 256). Cairo draws each size from vectors, so small sizes stay
sharp.
"""
function save_favicon(path; sizes = (16, 32, 48))
    all(s -> 1 <= s <= 256, sizes) ||
        throw(ArgumentError("ICO sizes must be 1 to 256 pixels, got $sizes"))
    pngs = map(sizes) do s
        png = tempname() * ".png"
        save(png, draw_favicon(; size = s); px_per_unit = 1)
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
    # Documenter's name for the image it puts in the og:image tags.
    save(joinpath(assets, "preview.png"), draw_card(); px_per_unit = 1)
end
