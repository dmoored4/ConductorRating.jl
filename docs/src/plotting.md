# Plotting

[`crosssection`](@ref) draws the cross-section of a [`Conductor`](@ref) that has a
[`Stranding`](@ref), such as one from a data sheet, or of a data-sheet entry such as
`TransPowrAAC("Arbutus")`, at true size: a circle for each round wire, and for each
trapezoidal wire the sector of its layer that it fills. It is a
[Makie](https://docs.makie.org) recipe. Makie is not a dependency of
ConductorRating.jl; loading a Makie backend, such as CairoMakie, makes the recipe
available. `plot(conductor)` does the same as `crosssection(conductor)`.

Wires are drawn in data coordinates, in millimeters unless `unit` says otherwise, so
give the axis `aspect = DataAspect()`.

The figures on this page are drawn with the recipe by `docs/figures/make_figures.jl`,
not when the documentation is built.

## Colored by material

By default each wire takes its material's color: light silver for aluminum, light
blue-gray for aluminum alloy, dark gray for steel and tan for a composite core.

```julia
using ConductorRating, CairoMakie, Unitful

drake = Conductor(TransPowrACSR("Drake"); emissivity = 0.5, absorptivity = 0.5)
crosssection(drake; axis = (aspect = DataAspect(), title = drake.name))

# A data-sheet entry can be drawn without making a Conductor.
crosssection(TransPowrAAC("Arbutus"); axis = (aspect = DataAspect(),))
```

Representative strandings from the ACSR data sheet, each drawn to its own scale:

![Cross-sections of eight ACSR conductors from the data sheet](assets/cross_sections.svg)

A grid of conductors, each in its own axis:

```julia
fig = Figure(size = (900, 270))
for (i, code_word) in enumerate(["Penguin", "Drake", "Tern", "Chukar"])
    ax = Axis(fig[1, i]; aspect = DataAspect(), title = code_word)
    hidedecorations!(ax)
    hidespines!(ax)
    crosssection!(ax, TransPowrACSR(code_word))
end
fig
```

One conductor from each data sheet, to one scale: AAC Arbutus; AAAC Greeley and
927.2 kcmil 24/13 ACAR, both with the outside diameter of ACSR Drake; Drake; and ACCC/TW
Drake, whose trapezoidal wires around a composite core give 29% more aluminum in about
the same diameter. In the ACAR conductor, alloy and aluminum wires alternate in the third
layer:

![Cross-sections of AAC Arbutus, AAAC Greeley, 927.2 kcmil 24/13 ACAR, ACSR Drake and ACCC/TW Drake](assets/families.svg)

`aluminumcolor`, `alloycolor`, `steelcolor` and `compositecolor` change the material
colors, and a
[`Stranding`](@ref) can be drawn on its own:

```julia
crosssection(drake; steelcolor = :black, aluminumcolor = :goldenrod,
             axis = (aspect = DataAspect(),))

# Illustrative: an aluminum-alloy core under aluminum.
core_and_layers = Stranding(wires = [
    (material = :aluminum_alloy, count = 7, diameter = 3.5u"mm"),
    (material = :aluminum, count = 30, diameter = 3.5u"mm"),
])
crosssection(core_and_layers; axis = (aspect = DataAspect(),))
```

## Colored by value

`color` takes one value or color for every wire, or a vector with one per layer or one
per wire. Numbers are mapped through `colormap`, so wires can show temperature, current
density, stress or strain; `Colorbar` adds the scale. Wires whose value is `NaN` take
`nan_color`.

Layers run from the center out, and the center wire is a layer of its own, so Drake has
four: the steel center wire, the 6 steel wires around it, and layers of 10 and 16
aluminum wires. Values per wire follow the order of [`ConductorRating.strands`](@ref),
which also gives each wire's position, so values can be computed from it.

```julia
# Illustrative temperatures, one per layer. IEEE 738 neglects the temperature difference
# across the conductor (§4.5.2), and this package does not compute it.
fig, ax, plt = crosssection(drake; color = [92.0, 91.6, 90.4, 88.0], colormap = :inferno,
                            axis = (aspect = DataAspect(),))
Colorbar(fig[1, 2], plt; label = "Temperature (°C)")

# One value per wire: each aluminum wire's height above the center, standing in for a
# quantity such as strain; steel wires have no value.
wires = ConductorRating.strands(drake.stranding)
height = [wire.material === :aluminum ? ustrip(u"mm", wire.y) : NaN for wire in wires]
fig, ax, plt = crosssection(drake; color = height, colormap = :balance,
                            colorrange = (-15, 15), nan_color = :gray80,
                            axis = (aspect = DataAspect(),))
Colorbar(fig[1, 2], plt; label = "Height above center (mm)")
```

![Drake colored by one value per layer and by one value per wire](assets/color_by_value.svg)

Colors work the same way, e.g. `color = [:gray60, :gray60, :steelblue, :orange]` for
Drake's four layers.

## Wire order

Wires are numbered layer by layer from the center out, and counterclockwise within each
layer from the ``+x`` axis, with every other layer turned by half a wire:

```julia
centers = [Point2f(ustrip(u"mm", wire.x), ustrip(u"mm", wire.y)) for wire in wires]
fig, ax, plt = crosssection(drake; axis = (aspect = DataAspect(),))
text!(ax, centers; text = string.(eachindex(wires)), align = (:center, :center))
```

![Drake's wires numbered in order](assets/wire_order.svg)

## Limitations

- **Round and trapezoidal wires.** A [`Stranding`](@ref) describes concentric layers of
  round wires and of trapezoidal wires. Each trapezoidal wire is drawn as the sector of
  its layer that it fills, without the small gaps between real wires. Compacted and
  other shaped-wire conductors cannot be drawn.
- **Four materials.** Aluminum, aluminum alloy, steel and composite (a fiber-reinforced
  core, as in ACCC). Aluminum-clad steel is not among them.
- **Mixed layers alternate.** A layer of two or more materials, as in some ACAR
  conductors, takes them in turn around the layer; other arrangements cannot be
  described.
