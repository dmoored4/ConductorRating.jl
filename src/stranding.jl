# Concentric-lay stranding of round or trapezoidal wires: the layers of a conductor's
# cross-section, for drawing it and for checking data-sheet dimensions. IEEE 738 does not
# use it.

# Materials a `Stranding` may name; the plot recipe has a default color for each.
const STRAND_MATERIALS = (:aluminum, :aluminum_alloy, :steel, :composite)

# Printed wire diameters are rounded (to 0.0001 in on the TransPowr ACSR data sheet), so
# wires of a tight layer may appear to overlap by about that much.
const FIT_TOLERANCE = 1e-3

"""
    Stranding(; wires)
    Stranding(entry)

Wires laid in concentric layers: round wires, as in AAC, AAAC, ACAR and ACSR, and
trapezoidal wires, as in TW conductors such as ACCC/TW. `Stranding(entry)` gives the
stranding of a data-sheet entry: [`TransPowrAAC`](@ref), [`TransPowrAAAC`](@ref),
[`TransPowrACAR`](@ref), [`TransPowrACSR`](@ref) or [`TransPowrACCC`](@ref).

`wires` lists the groups of wires from the center out, each as a named tuple: round
wires as `(material, count, diameter)`, trapezoidal wires as `(material, count,
thickness)`.

- `material`: `:aluminum`, `:aluminum_alloy`, `:steel` or `:composite` (a fiber-reinforced
  composite core). For layers of two or more materials, as in some ACAR conductors, a
  tuple of them, such as `(:aluminum_alloy, :aluminum)`: the wires of each layer of the
  group take them in turn, so each layer's wire count must be a multiple of their number.
- `count`, for round wires: the number of wires in the group. They are laid in concentric
  layers, each with 6 more wires than the one beneath it, in the fewest layers whose
  wires fit around what lies beneath. The innermost group starts from one center wire
  (1, 6, 12, …). For a different construction, give the number of wires in each layer as
  a tuple, center out, e.g. `(10, 16)`.
- `diameter`: the diameter of each round wire (length).
- `count`, for trapezoidal wires: the number of wires in one layer, or a tuple of them,
  center out, for several layers, e.g. `(7, 11)`. Trapezoidal wires are laid around the
  wires beneath them, so they cannot be the innermost group.
- `thickness`: the radial thickness of each layer of trapezoidal wires (length). For
  layers of different thicknesses, give a group for each.

The layers are in the field `layers`, center out, each as `(material, count, diameter)`
or `(material, count, thickness)`, with `material` a tuple for a layer of alternating
materials; the center wire is a layer of its own. Each
trapezoidal wire is taken to fill its share of its layer, a sector of the ring; real
wires leave small gaps. Compacted wires are neither round nor trapezoidal, so a
`Stranding` cannot describe them.

# Examples
795 kcmil 26/7 ACSR "Drake", from the TransPowr ACSR data sheet:

```julia
Stranding(wires = [(material = :steel, count = 7, diameter = 0.1360u"inch"),
                   (material = :aluminum, count = 26, diameter = 0.1749u"inch")])
```

has layers of 1 and 6 steel wires and of 10 and 16 aluminum wires. Two layers of 7 and 11
trapezoidal aluminum wires, each 0.18375 in thick, around a composite core, as in
`TransPowrACCC("Drake")`:

```julia
Stranding(wires = [(material = :composite, count = 1, diameter = 0.375u"inch"),
                   (material = :aluminum, count = (7, 11), thickness = 0.18375u"inch")])
```

1024.5 kcmil 24/13 ACAR, as in `TransPowrACAR(size = "1024.5", stranding = "24/13")`: 13
alloy wires, filling the center wire, the next layer and every other wire of the third,
under 24 aluminum wires:

```julia
d = 0.1664u"inch"
Stranding(wires = [(material = :aluminum_alloy, count = 7, diameter = d),
                   (material = (:aluminum_alloy, :aluminum), count = (12,), diameter = d),
                   (material = :aluminum, count = (18,), diameter = d)])
```
"""
struct Stranding{L}
    layers::L

    function Stranding(; wires)
        if isempty(wires)
            throw(ArgumentError("`wires` must list at least one group of wires"))
        end
        layers = []
        R = nothing  # outer radius of the layers laid so far
        for group in wires
            material, count = wire_group(group)
            if haskey(group, :thickness)  # trapezoidal wires
                t = group.thickness
                if R === nothing
                    throw(ArgumentError("trapezoidal wires are laid around other wires; " *
                                        "give the wires beneath them first"))
                end
                for n in (count isa Integer ? (count,) : count)
                    check_alternation(material, n)
                    push!(layers, (material = material, count = n, thickness = t))
                    R += t
                end
                continue
            end
            d = group.diameter
            counts = count isa Integer ? layer_counts(count, d, R) : count
            for n in counts
                check_alternation(material, n)
                r = pitch_radius(n, d, R)
                if n > 1 && d > 2r * sin(π / n) * (1 + FIT_TOLERANCE)
                    throw(ArgumentError("$n $material wires of diameter $d do not fit " *
                                        "in one layer around diameter $(2R)"))
                end
                push!(layers, (material = material, count = n, diameter = d))
                R = r + d / 2
            end
        end
        layers = Tuple(layers)
        return new{typeof(layers)}(layers)
    end
end

Base.broadcastable(stranding::Stranding) = Ref(stranding)

# Checks one entry of `wires` and returns its material and count.
function wire_group(group)
    fields = group isa NamedTuple ? sort(collect(keys(group))) : nothing
    if fields != [:count, :diameter, :material] && fields != [:count, :material, :thickness]
        throw(ArgumentError("each group of wires must be a named tuple " *
                            "`(material, count, diameter)` for round wires or " *
                            "`(material, count, thickness)` for trapezoidal wires; " *
                            "got $(repr(group))"))
    end
    (; material, count) = group
    materials = material isa Tuple ? material : (material,)
    if isempty(materials) || !all(m -> m isa Symbol && m in STRAND_MATERIALS, materials)
        throw(ArgumentError("`material` must be one of $(join(STRAND_MATERIALS, ", ")), " *
                            "or a tuple of them for alternating wires; " *
                            "got $(repr(material))"))
    end
    counts = count isa Integer ? (count,) : count
    if !(counts isa Tuple && !isempty(counts) && all(n -> n isa Integer && n >= 1, counts))
        throw(ArgumentError("`count` must be a positive integer or a tuple of them; " *
                            "got $(repr(count))"))
    end
    name = haskey(group, :diameter) ? "wire diameter" : "layer thickness"
    size = haskey(group, :diameter) ? group.diameter : group.thickness
    require_dimension(name, size, u"m")
    size > zero(size) || throw(DomainError(size, "$name must be positive"))
    return material, count
end

# A layer of `n` wires can take the materials of a tuple in turn only if `n` is a
# multiple of their number.
function check_alternation(material, n)
    material isa Tuple || return nothing
    if n % length(material) != 0
        throw(ArgumentError("$n wires cannot alternate evenly between " *
                            "$(join(material, ", ")); give a layer whose wire count is " *
                            "a multiple of $(length(material))"))
    end
    return nothing
end

# The material of the `j`th wire of a layer, counted from 1.
wire_material(material::Symbol, j) = material
wire_material(material::Tuple, j) = material[mod1(j, length(material))]

# Radius of the circle through the centers of a layer of `n` wires of diameter `d` laid
# on outer radius `R` (`nothing` for the innermost layer, whose wires touch each other).
function pitch_radius(n, d, R)
    R === nothing || return R + d / 2
    return n == 1 ? zero(d) : d / (2 * sin(π / n))
end

# Splits `count` wires of diameter `d` into layers laid on outer radius `R`.
function layer_counts(count, d, R)
    if R === nothing  # from one center wire: 1, 6, 12, ...
        counts = [1]
        while sum(counts) < count
            push!(counts, 6 * length(counts))
        end
        sum(counts) == count && return counts
    else  # L layers of n₁, n₁ + 6, ..., the fewest that fit
        for L in 1:count
            n1, remainder = divrem(count - 3L * (L - 1), L)
            (remainder == 0 && n1 >= 1) || continue
            counts = [n1 + 6(k - 1) for k in 1:L]
            fits(counts, d, R) && return counts
        end
    end
    throw(ArgumentError("cannot lay $count wires of diameter $d in concentric layers " *
                        "of 6 more wires each; give the count of each layer as a tuple"))
end

function fits(counts, d, R)
    for n in counts
        r = R + d / 2
        n > 1 && d > 2r * sin(π / n) * (1 + FIT_TOLERANCE) && return false
        R = r + d / 2
    end
    return true
end

# Outer radius of `layer` laid on outer radius `R` (`nothing` for the innermost layer).
function outer_radius(layer, R)
    haskey(layer, :thickness) && return R + layer.thickness
    return pitch_radius(layer.count, layer.diameter, R) + layer.diameter / 2
end

"""
    strands(stranding)

Each wire of `stranding` as a named tuple: `(layer, material, x, y, diameter)` for a
round wire, where `x` and `y` locate its center relative to the conductor's axis, and
`(layer, material, x, y, inner_radius, outer_radius, angles)` for a trapezoidal wire,
which fills the sector of its layer between `inner_radius` and `outer_radius` and between
the two `angles` (radians, counterclockwise from the ``+x`` axis); its `x` and `y` are the
middle of that sector. Wires are listed layer by layer from the center out, and
counterclockwise within each layer from the ``+x`` axis; every other layer is turned by
half a wire, as the alternating lay direction of real conductors staggers them. In a
layer of alternating materials, the first wire takes the first material.
"""
function strands(stranding::Stranding)
    wires = []
    R = nothing
    for (k, layer) in enumerate(stranding.layers)
        (; material, count) = layer
        offset = iseven(k) ? π / count : 0.0
        angles = [2π * j / count + offset for j in 0:count-1]
        if haskey(layer, :thickness)
            r1, r2 = R, R + layer.thickness
            r = (r1 + r2) / 2
            for (j, θ) in enumerate(angles)
                push!(wires, (; layer = k, material = wire_material(material, j),
                              x = r * cos(θ), y = r * sin(θ),
                              inner_radius = r1, outer_radius = r2,
                              angles = (θ - π / count, θ + π / count)))
            end
        else
            (; diameter) = layer
            r = pitch_radius(count, diameter, R)
            for (j, θ) in enumerate(angles)
                push!(wires, (; layer = k, material = wire_material(material, j),
                              x = r * cos(θ), y = r * sin(θ), diameter))
            end
        end
        R = outer_radius(layer, R)
    end
    return [wire for wire in wires]  # narrows the element type
end

"""
    outside_diameter(stranding)

Diameter of the circle around the outer layer of `stranding`.
"""
function outside_diameter(stranding::Stranding)
    R = nothing
    for layer in stranding.layers
        R = outer_radius(layer, R)
    end
    return 2R
end

"""
    per_strand(stranding, values)

`values` given one per layer (center out) or one per wire (in the order of
[`strands`](@ref)), returned one per wire. Throws if there are neither as many values as
layers nor as many as wires.
"""
function per_strand(stranding::Stranding, values)
    layers = stranding.layers
    nwires = sum(layer.count for layer in layers)
    length(values) == nwires && return collect(values)
    if length(values) == length(layers)
        return [value for (layer, value) in zip(layers, values) for _ in 1:layer.count]
    end
    throw(ArgumentError("got $(length(values)) values; expected one per layer " *
                        "($(length(layers))) or one per wire ($nwires)"))
end

"""
    crosssection(conductor; attributes...)
    crosssection(stranding; attributes...)
    crosssection(entry; attributes...)
    crosssection!(axis, conductor; attributes...)

Draw the cross-section of a [`Conductor`](@ref) that has a stranding, of a
[`Stranding`](@ref), or of a data-sheet entry such as `TransPowrAAC("Arbutus")`, at true
size: a circle for each round wire, and for each trapezoidal wire the sector of its layer
that it fills. This is a Makie recipe, available once a Makie backend such as CairoMakie
is loaded; `plot(conductor)` does the same.

Wires are drawn in data coordinates, so give the axis `aspect = DataAspect()`.

# Attributes
- `color`: by default, each wire takes its material's color. Otherwise one color or
  number for all wires, or a vector of colors or numbers with one per layer (center out,
  the center wire being the first layer) or one per wire (in the order of
  [`ConductorRating.strands`](@ref)). Numbers are mapped through `colormap`, so wires can
  be colored by temperature, current density, stress or strain; add a `Colorbar` for the
  scale. Wires whose value is `NaN` take `nan_color`.
- `aluminumcolor`, `alloycolor`, `steelcolor`, `compositecolor`: the color of each
  material's wires when `color` is not given; light silver, light blue-gray, dark gray
  and tan by default.
- `colormap`, `colorrange`, `nan_color`: as for Makie's `scatter` and `poly`. By default
  the color range spans the values of all wires.
- `strokecolor`, `strokewidth`: the outline of each wire.
- `unit`: the length unit of the axes, `u"mm"` by default.

# Example
```julia
using ConductorRating, CairoMakie, Unitful

drake = Conductor(TransPowrACSR("Drake"); emissivity = 0.5, absorptivity = 0.5)
crosssection(drake; axis = (aspect = DataAspect(),))
crosssection(TransPowrAAC("Arbutus"); axis = (aspect = DataAspect(),))

# One value per layer: steel center wire, steel layer, inner and outer aluminum layers.
fig, ax, plt = crosssection(drake; color = [92.0, 91.5, 89.0, 85.0],
                            axis = (aspect = DataAspect(),))
Colorbar(fig[1, 2], plt; label = "Temperature (°C)")
```
"""
function crosssection end

"""
    crosssection!(axis, conductor; attributes...)
    crosssection!(axis, stranding; attributes...)
    crosssection!(axis, entry; attributes...)

Draw a cross-section into an existing axis; see [`crosssection`](@ref).
"""
function crosssection! end
