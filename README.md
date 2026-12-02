<p align="center">
  <img src="docs/src/assets/logo.svg" width="180"
       alt="ConductorRating.jl logo: an ACSR cross-section shaded from a hot core to a cool surface">
</p>

# ConductorRating.jl

[![Docs](https://img.shields.io/badge/docs-dev-blue.svg)](https://dmoored4.github.io/ConductorRating.jl/dev/)
[![Build Status](https://github.com/dmoored4/ConductorRating.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/dmoored4/ConductorRating.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Aqua QA](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)

Thermal ratings of bare overhead conductors in Julia. The calculation method is always
given explicitly; `IEEE738()` implements IEEE Std 738-2023, *IEEE Standard for
Calculating the Current-Temperature Relationship of Bare Overhead Conductors*. Every
function cites the section and equation number it implements, and inputs are
[Unitful](https://github.com/PainterQubits/Unitful.jl) quantities in any compatible unit.

## Installation

```julia
using Pkg
Pkg.add(url = "https://github.com/dmoored4/ConductorRating.jl")
```

## Example

The standard's §4.6.1 worked example: Drake ACSR at 100 °C.

```julia
using ConductorRating, Unitful

drake = Conductor(
    diameter = 28.14u"mm",
    emissivity = 0.8,
    absorptivity = 0.8,
    resistance = (25u"°C" => 7.283e-5u"Ω/m", 75u"°C" => 8.688e-5u"Ω/m"),
)
span = Span(conductor = drake, azimuth = 90u"°", latitude = 30u"°", elevation = 0u"m")
weather = Weather(air_temperature = 40u"°C", wind_speed = 0.61u"m/s", wind_direction = 0u"°")
when = SolarTime(day_of_year = 161, solar_time = 11u"hr")

steady_state_rating(IEEE738(), span, weather, when, 100u"°C")       # 1025.5 A  (Eq. 2)
steady_state_temperature(IEEE738(), span, weather, when, 1000u"A")  # 97.46 °C  (§4.1.2)
heat_balance(IEEE738(), span, weather, when, 100u"°C")              # qc, qr, qs, R (Eq. 1)
```

A branch is a vector of spans, e.g. from the points of an OpenStreetMap line string.
Rate each span and take the minimum:

```julia
spans = spans_from_points(conductor = drake, points = points, elevation = 1000u"m")
minimum(steady_state_rating.(IEEE738(), spans, weather, when, 100u"°C"))
```

To locate the sun from a UTC date and time instead of solar time, load
[SolarPosition.jl](https://github.com/JuliaAstro/SolarPosition.jl) and use
`UTCTime(DateTime(...))` with spans that have a longitude.

## Elevation

Elevation above sea level changes air density and solar intensity, and so the rating.
Line data is usually 2D, so a span without an `elevation` uses 500 m and warns once per
session. That makes ratings 1–2% low for spans near sea level and 4–8% high at 2500 m.
Give each span the highest ground elevation along it when you can; a value to the
nearest 100 m is enough. Or look it up from the coordinates with
`elevation = GMTED2010(statistic = :median)`: USGS terrain data on a 2′ grid, with `:min`,
`:mean`, `:median` and `:max` per cell, downloaded the first time each is used. See the
[Elevation](https://dmoored4.github.io/ConductorRating.jl/dev/elevation/) page.

## Validation

The §4.6.1 worked example, printed values against this package. The IEEE 738 method is
tested against the printed values; the SolarPosition.jl column is for comparison.

| Quantity | Eq. | Unit | Printed in §4.6.1 | IEEE 738 method | SolarPosition.jl |
|:--|--:|:--|--:|--:|--:|
| Air density ρf | 15 | kg/m³ | 1.029 | 1.0287 | *same* |
| Air viscosity μf | 13 | kg/(m⋅s) | 2.043e-5 | 2.0441e-5 | *same* |
| Air conductivity kf | 17 | W/(m⋅°C) | 0.02945 | 0.029452 | *same* |
| Reynolds number NRe | 11 | – | 865 | 863.87 | *same* |
| Natural convection qcn | 7 | W/m | 42.42 | 42.416 | *same* |
| Forced convection qc1 | 9 | W/m | 82.10 | 82.056 | *same* |
| Forced convection qc2 | 10 | W/m | 77.06 | 77.004 | *same* |
| Radiated heat loss qr | 21 | W/m | 39.11 | 39.157 | *same* |
| Solar declination δ | 27 | ° | 23.0 | 23.012 | — |
| Solar altitude Hc | 25 | ° | 74.9 | 74.886 | 75.002 |
| Azimuth variable χ | 29 | – | -2.24 | -2.2477 | — |
| Solar azimuth Zc | 28 | ° | 114 | 113.98 | 114.26 |
| Solar intensity Qs | 30 | W/m² | 1027 | 1027.3 | 1027.4 |
| Incidence angle θ | 24 | ° | 76.2 | 76.218 | 76.354 |
| Solar heat gain qs | 23 | W/m | 22.45 | 22.46 | 22.475 |
| Resistance R(100 °C) | 33 | Ω/m | 9.391e-5 | 9.3905e-5 | *same* |
| **Rating I** | 2 | A | **1025** | **1025.5** | **1025.4** |

Small differences from the printed values come from two sources:

- Eqs. (13) and (21) convert °C to K with 273.15 (via Unitful) instead of 273.
- The standard rounds intermediate values before reusing them (e.g. δ to 23.0° before
  computing χ); this package does not.

The SolarPosition.jl column uses 2023-06-10 11:00 UTC at 0° longitude. The
[Validation](https://dmoored4.github.io/ConductorRating.jl/dev/validation/) page of the
documentation recomputes this table on every docs build and explains each column.

## Conventions

- Dimensional inputs must be Unitful quantities; plain numbers throw. Angles must carry
  `u"°"` or `u"rad"`, since Unitful would read a plain `90` as radians.
- The method is the first argument of every main function, with no default.
- Physical properties have no defaults, except span elevation. Inputs outside what the
  standard defines throw rather than being clamped or extrapolated.
- The aim is accurate ratings, not deliberately conservative ones; assumptions the
  standard makes (clear air, full sun) are kept as it states them.

## Not part of IEEE 738

- `IEEE738(irradiance_factor = ...)` scales solar heat intensity, e.g. for cloud cover or
  shading. The default of 1 reproduces the standard. §4.5 asks that such adjustments be
  stated with results.
- `UTCTime` replaces the standard's sun position equations (25)–(29) with
  SolarPosition.jl.
- `GMTED2010` looks span elevation up from USGS terrain data, which the standard leaves
  to the user.

## Potential development

- CIGRE TB 601 as a second method, `CIGRE601()`.
- Transient and dynamic cases (IEEE 738 §4.2, §4.3).
- Measured solar irradiance, as a raw value or as global horizontal irradiance.
- Span elevation from 3D line strings and from user-supplied terrain maps.
- Radial temperature gradient (Annex C) and covered conductors (Annex F).
- A conductor library, once a citable data source is available.

Out of scope: sag-tension and clearance (their result, the maximum allowable conductor
temperature, is an input), reading GIS files, fetching weather data, online elevation
services, and power flow.

## Documentation

[dmoored4.github.io/ConductorRating.jl](https://dmoored4.github.io/ConductorRating.jl/dev/):
quick start, elevation, validation against the standard, and a reference organized by
section of IEEE 738-2023.

## References

- IEEE Std 738-2023 (Revision of IEEE Std 738-2012), *IEEE Standard for Calculating the
  Current-Temperature Relationship of Bare Overhead Conductors*, IEEE, 2023,
  ISBN 978-1-5044-9820-3.
- [SolarPosition.jl](https://github.com/JuliaAstro/SolarPosition.jl), used by `UTCTime`
  with its default PSA algorithm (Blanco-Muriel et al., *Solar Energy* 70(5), 2001).

ConductorRating.jl is not affiliated with or endorsed by IEEE. It implements the
standard's equations; consult the standard itself for compliance.
