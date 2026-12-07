# Concentric-lay stranding of round wires: the layers of a conductor's cross-section, for
# drawing it and for checking data-sheet dimensions. IEEE 738 does not use it.

# Materials a `Stranding` may name; the plot recipe has a default color for each.
const STRAND_MATERIALS = (:aluminum, :aluminum_alloy, :steel)

# Printed wire diameters are rounded (to 0.0001 in on the TransPowr ACSR data sheet), so
# wires of a tight layer may appear to overlap by about that much.
const FIT_TOLERANCE = 1e-3

"""
    Stranding(; wires)

Round wires laid in concentric layers, as in AAC, AAAC and ACSR.

`wires` lists the groups of wires from the center out, each as a named tuple
`(material, count, diameter)`:

- `material`: `:aluminum`, `:aluminum_alloy` or `:steel`.
- `count`: the number of wires in the group. They are laid in concentric layers, each
  with 6 more wires than the one beneath it, in the fewest layers whose wires fit around
  what lies beneath. The innermost group starts from one center wire (1, 6, 12, …). For a
  different construction, give the number of wires in each layer as a tuple, center out,
  e.g. `(10, 16)`.
- `diameter`: the diameter of each wire (length).

The layers are in the field `layers`, center out, each as `(material, count, diameter)`;
the center wire is a layer of its own. Trapezoidal (TW) and compacted wires are not
round, so a `Stranding` cannot describe them.

# Example
795 kcmil 26/7 ACSR "Drake", from the TransPowr ACSR data sheet:

```julia
Stranding(wires = [(material = :steel, count = 7, diameter = 0.1360u"inch"),
                   (material = :aluminum, count = 26, diameter = 0.1749u"inch")])
```

has layers of 1 and 6 steel wires and of 10 and 16 aluminum wires.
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
            material, count, d = wire_group(group)
            counts = count isa Integer ? layer_counts(count, d, R) : count
            for n in counts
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

# Checks one entry of `wires` and returns its material, count and wire diameter.
function wire_group(group)
    fields = group isa NamedTuple ? sort(collect(keys(group))) : nothing
    if fields != [:count, :diameter, :material]
        throw(ArgumentError("each group of wires must be a named tuple " *
                            "`(material, count, diameter)`; got $(repr(group))"))
    end
    (; material, count, diameter) = group
    if !(material in STRAND_MATERIALS)
        throw(ArgumentError("`material` must be one of $(join(STRAND_MATERIALS, ", ")); " *
                            "got $(repr(material))"))
    end
    counts = count isa Integer ? (count,) : count
    if !(counts isa Tuple && !isempty(counts) && all(n -> n isa Integer && n >= 1, counts))
        throw(ArgumentError("`count` must be a positive integer or a tuple of them; " *
                            "got $(repr(count))"))
    end
    require_dimension("wire diameter", diameter, u"m")
    if diameter <= zero(diameter)
        throw(DomainError(diameter, "wire diameter must be positive"))
    end
    return material, count, diameter
end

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

"""
    strands(stranding)

Each wire of `stranding` as a named tuple `(layer, material, x, y, diameter)`, where
`x` and `y` locate its center relative to the conductor's axis. Wires are listed layer by
layer from the center out, and counterclockwise within each layer from the ``+x`` axis;
every other layer is turned by half a wire, as the alternating lay direction of real
conductors staggers them.
"""
function strands(stranding::Stranding)
    wires = []
    R = nothing
    for (k, layer) in enumerate(stranding.layers)
        (; material, count, diameter) = layer
        r = pitch_radius(count, diameter, R)
        offset = iseven(k) ? π / count : 0.0
        for j in 0:count-1
            θ = 2π * j / count + offset
            push!(wires, (; layer = k, material, x = r * cos(θ), y = r * sin(θ), diameter))
        end
        R = r + diameter / 2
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
        (; count, diameter) = layer
        R = pitch_radius(count, diameter, R) + diameter / 2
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
    crosssection!(axis, conductor; attributes...)

Draw the cross-section of a [`Conductor`](@ref) that has a stranding, or of a
[`Stranding`](@ref): one circle per wire, at true size. This is a Makie recipe, available
once a Makie backend such as CairoMakie is loaded; `plot(conductor)` does the same.

Circles are drawn in data coordinates, so give the axis `aspect = DataAspect()`.

# Attributes
- `color`: by default, each wire takes its material's color. Otherwise one color or
  number for all wires, or a vector of colors or numbers with one per layer (center out,
  the center wire being the first layer) or one per wire (in the order of
  [`ConductorRating.strands`](@ref)). Numbers are mapped through `colormap`, so wires can
  be colored by temperature, current density, stress or strain; add a `Colorbar` for the
  scale. Wires whose value is `NaN` take `nan_color`.
- `aluminumcolor`, `alloycolor`, `steelcolor`: the color of each material's wires when
  `color` is not given; light silver, light blue-gray and dark gray by default.
- `colormap`, `colorrange`, `nan_color`: as for Makie's `scatter`.
- `strokecolor`, `strokewidth`: the outline of each wire.
- `unit`: the length unit of the axes, `u"mm"` by default.

# Example
```julia
using ConductorRating, CairoMakie, Unitful

drake = Conductor(TransPowrACSR("Drake"); emissivity = 0.5, absorptivity = 0.5)
crosssection(drake; axis = (aspect = DataAspect(),))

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

Draw a cross-section into an existing axis; see [`crosssection`](@ref).
"""
function crosssection! end
