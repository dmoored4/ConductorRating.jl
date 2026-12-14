"""
    Sag

Structures and sag for the GUI: kept apart from the thermal rating, which needs none of
it, so that it can move to a package of its own later.

The model is a single level span between two structures of equal attachment height,
over flat ground. The conductor hangs as a catenary. Its horizontal tension at a
conductor temperature follows from a known tension at a reference temperature by the
change-of-state equation: the conductor's unstressed length grows with temperature
(linear thermal expansion) and its length under tension with tension (linear elastic
strain, on the horizontal tension).

Not modeled: creep and the nonlinear stress-strain curve of stranded conductor, the
ACSR knee point (aluminum going slack, the core carrying the tension, at high
temperature), ice and wind loads, inclined spans, ruling spans of several spans,
insulator swing and terrain. Sags are therefore indicative, not for design.
"""
module Sag

using Unitful: Unitful, @u_str, ustrip, uconvert
using Roots: Roots

export STRUCTURES, structure_names, find_structure, SpanSag, horizontal_tension, sag,
    lowest_height, catenary_profile

"""
    STRUCTURES

Structure types offered by the GUI, each with a typical voltage range and starting
values for its span length, the attachment height of its lowest conductor, and the
minimum ground clearance.

These are illustrative values chosen for the GUI, not from a standard or a utility: a
line's real values come from its design, and required clearances from the governing
code (in the US, the NESC). Every one of them is an input that can be changed.
"""
const STRUCTURES = [
    (; name = "Wood H-frame", shape = :hframe, voltages = "69–161 kV",
       span_length = "200 m", attachment_height = "14 m", ground_clearance = "6.5 m"),
    (; name = "Steel monopole", shape = :monopole, voltages = "115–230 kV",
       span_length = "300 m", attachment_height = "18 m", ground_clearance = "7 m"),
    (; name = "Lattice tower", shape = :lattice, voltages = "230–500 kV",
       span_length = "400 m", attachment_height = "26 m", ground_clearance = "9 m"),
]

structure_names() = [s.name for s in STRUCTURES]

function find_structure(name)
    i = findfirst(s -> s.name == name, STRUCTURES)
    i === nothing && throw(ArgumentError("unknown structure $(repr(name)); expected one " *
        "of $(join(structure_names(), ", "))"))
    return STRUCTURES[i]
end

"""
    SpanSag(; weight, area, elastic_modulus, thermal_expansion, span_length,
        attachment_height, reference_tension, reference_temperature)

A conductor strung in a level span: weight per unit length `w` (force per length), area
`A`, elastic modulus `E`, thermal expansion `α` (per kelvin), span `S`, attachment
height `h` above flat ground, and horizontal tension `H₀` at `reference_temperature`.
Stored as plain SI numbers.
"""
struct SpanSag
    w::Float64      # N/m
    A::Float64      # m²
    E::Float64      # Pa
    α::Float64      # 1/K
    S::Float64      # m
    h::Float64      # m
    H0::Float64     # N
    T0::Float64     # °C
    L0::Float64     # m, unstressed length at T0
end

function SpanSag(; weight, area, elastic_modulus, thermal_expansion, span_length,
        attachment_height, reference_tension, reference_temperature)
    w = ustrip(u"N/m", weight)
    A = ustrip(u"m^2", area)
    E = ustrip(u"Pa", elastic_modulus)
    α = ustrip(u"K^-1", thermal_expansion)
    S = ustrip(u"m", span_length)
    h = ustrip(u"m", attachment_height)
    H0 = ustrip(u"N", reference_tension)
    T0 = ustrip(u"°C", reference_temperature)
    for (name, x) in (("weight", w), ("area", A), ("elastic modulus", E),
                      ("span length", S), ("attachment height", h),
                      ("reference tension", H0))
        x > 0 || throw(DomainError(x, "$name must be positive"))
    end
    α >= 0 || throw(DomainError(α, "thermal expansion cannot be negative"))
    L0 = arc_length(w, S, H0) / (1 + H0 / (E * A))
    return SpanSag(w, A, E, α, S, h, H0, T0, L0)
end

# Length of a level catenary of span S under horizontal tension H.
arc_length(w, S, H) = 2H / w * sinh(w * S / (2H))

"""
    horizontal_tension(s::SpanSag, temperature)

Horizontal tension (N) at a uniform conductor temperature: the root of the change of
state

```math
L(H) = L_0 \\, (1 + α (T - T_0)) \\, (1 + H / (E A)), \\quad
L(H) = \\frac{2H}{w} \\sinh\\frac{w S}{2H}
```

where ``L_0`` is the unstressed length at the reference temperature ``T_0``.
"""
function horizontal_tension(s::SpanSag, temperature)
    T = ustrip(u"°C", temperature)
    stretch = 1 + s.α * (T - s.T0)
    f(H) = arc_length(s.w, s.S, H) - s.L0 * stretch * (1 + H / (s.E * s.A))
    return Roots.find_zero(f, (s.w * s.S / 1000, s.E * s.A), Roots.Bisection())
end

"""
    sag(s::SpanSag, temperature)

Midspan sag (m) of the catenary, ``D = \\frac{H}{w} (\\cosh\\frac{wS}{2H} - 1)``.
"""
function sag(s::SpanSag, temperature)
    H = horizontal_tension(s, temperature)
    return H / s.w * (cosh(s.w * s.S / (2H)) - 1)
end

"""
    lowest_height(s::SpanSag, temperature)

Height (m) of the conductor's lowest point, at midspan, above the ground.
"""
lowest_height(s::SpanSag, temperature) = s.h - sag(s, temperature)

"""
    catenary_profile(s::SpanSag, temperature; n = 101) -> (x, y)

`n` points of the conductor between the structures: distance from the first structure
and height above the ground, both in m.
"""
function catenary_profile(s::SpanSag, temperature; n = 101)
    H = horizontal_tension(s, temperature)
    D = H / s.w * (cosh(s.w * s.S / (2H)) - 1)
    x = range(0, s.S; length = n)
    y = [s.h - D + H / s.w * (cosh(s.w * (xi - s.S / 2) / H) - 1) for xi in x]
    return collect(x), y
end

end
