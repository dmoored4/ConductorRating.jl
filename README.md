# IEEE738.jl

[![Docs](https://img.shields.io/badge/docs-dev-blue.svg)](https://dmoored4.github.io/IEEE738.jl/dev/)
[![Build Status](https://github.com/dmoored4/IEEE738.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/dmoored4/IEEE738.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Aqua QA](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)

Steady-state current-temperature calculations for bare overhead conductors following
IEEE Std 738-2023, *IEEE Standard for Calculating the Current-Temperature Relationship of
Bare Overhead Conductors*. Every function cites the section and equation number it
implements. Inputs are [Unitful](https://github.com/PainterQubits/Unitful.jl) quantities
in any compatible unit.

## Installation

```julia
using Pkg
Pkg.add(url = "https://github.com/dmoored4/IEEE738.jl")
```

## Example

The standard's §4.6.1 worked example: Drake ACSR at 100 °C.

```julia
using IEEE738, Unitful

drake = Conductor(
    diameter = 28.14u"mm",
    emissivity = 0.8,
    absorptivity = 0.8,
    resistance = (25u"°C" => 7.283e-5u"Ω/m", 75u"°C" => 8.688e-5u"Ω/m"),
)
line = OverheadLine(conductor = drake, azimuth = 90u"°", elevation = 0u"m")
weather = Weather(air_temperature = 40u"°C", wind_speed = 0.61u"m/s", wind_angle = 90u"°")
sun = IEEE738Sun(latitude = 30u"°", day_of_year = 161, solar_time = 11u"hr")

steady_state_rating(line, weather, sun, 100u"°C")       # 1025.5 A   (Eq. 2)
steady_state_temperature(line, weather, sun, 1000u"A")  # 97.46 °C   (§4.1.2)
heat_balance(line, weather, sun, 100u"°C")              # qc, qr, qs, R (Eq. 1)
```

To locate the sun from a UTC date and time instead of solar time, load
[SolarPosition.jl](https://github.com/JuliaAstro/SolarPosition.jl) and use
`SolarPositionSun(utc_datetime = ..., latitude = ..., longitude = ...)`.

Functions work on one case at a time; use `.` or a loop for many, e.g.
`steady_state_rating.(line, weathers, sun, 100u"°C")`.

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
[Validation](https://dmoored4.github.io/IEEE738.jl/dev/validation/) page of the
documentation recomputes this table on every docs build and explains each column.

## Conventions

- Dimensional inputs must be Unitful quantities; plain numbers throw. Angles must carry
  `u"°"` or `u"rad"`, since Unitful would read a plain `90` as radians.
- Physical properties have no defaults. Inputs outside what the standard defines throw
  rather than being clamped or extrapolated.
- Constructors and equation-level functions take keyword arguments.
- Equation-level functions (`IEEE738.natural_convection`, `IEEE738.solar_altitude`, ...)
  are public but not exported.

## Not part of IEEE 738

- `irradiance_factor` on the sun types scales solar heat intensity, e.g. for cloud cover.
  The default of 1 reproduces the standard. §4.5 asks that such adjustments be stated
  with results.
- `SolarPositionSun` replaces the standard's sun position equations (25)–(29).

## Not yet implemented

Transient and dynamic cases (§4.2, §4.3), radial temperature gradient (Annex C), covered
conductors (Annex F), and a conductor library.

## Documentation

[dmoored4.github.io/IEEE738.jl](https://dmoored4.github.io/IEEE738.jl/dev/): quick start,
validation against the standard, and a reference organized by section of IEEE 738-2023.
