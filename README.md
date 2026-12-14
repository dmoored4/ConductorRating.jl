<p align="center">
  <img src="docs/src/assets/logo.svg" width="180"
       alt="ConductorRating.jl logo: an ACSR cross-section shaded from a hot core to a cool surface">
</p>

# ConductorRating.jl

[![Stable](https://img.shields.io/badge/docs-stable-blue.svg)](https://dmoored4.github.io/ConductorRating.jl/stable/)
[![Dev](https://img.shields.io/badge/docs-dev-blue.svg)](https://dmoored4.github.io/ConductorRating.jl/dev/)
[![Build Status](https://github.com/dmoored4/ConductorRating.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/dmoored4/ConductorRating.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Aqua QA](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)
[![DOI](https://zenodo.org/badge/github/1478501228.svg)](https://doi.org/10.5281/zenodo.24875199)

ConductorRating.jl computes the thermal rating (ampacity) of bare overhead conductors:
the steady current at which a conductor reaches its maximum allowable temperature under
given weather, sun position and location. It also computes the temperature of a
conductor carrying a given current, in steady state or as current and weather change over
time.

In steady state, the heat a conductor gains from its current and from the sun equals the
heat it loses by convection and radiation. IEEE 738-2023 §4.4.1 gives this heat balance
per unit length (Eq. 1) and the current that satisfies it (Eq. 2):

```math
q_c + q_r = q_s + I^2 R(T_{avg}) \tag{1}
```

```math
I = \sqrt{\frac{q_c + q_r - q_s}{R(T_{avg})}} \tag{2}
```

| Term | Description | Depends on |
|:--|:--|:--|
| $I$ | conductor current (A) | output of Eq. (2); input when solving for temperature |
| $q_c$ | convective heat loss (W/m) | wind speed and direction, air temperature, elevation, diameter, conductor temperature |
| $q_r$ | radiated heat loss (W/m) | conductor and air temperature, diameter, emissivity |
| $q_s$ | solar heat gain (W/m) | sun position (date, time, location), line azimuth, elevation, diameter, absorptivity |
| $R(T_{avg})$ | AC resistance per unit length at the average conductor temperature (Ω/m) | resistance at two reference temperatures, conductor temperature |

For a rating, the surface and average conductor temperatures are both set to the
maximum allowable temperature, and Eq. (2) gives the current (`steady_state_rating`).
For a given current, Eq. (1) is solved for the temperature (`steady_state_temperature`,
§4.1.2). `heat_balance` returns the four terms.

When current or weather changes over time, `transient_temperature` adds the heat stored
in the conductor (§4.4.2, Eq. 3) and steps the temperature forward in steps of 10 s or
less (§4.2.1, §4.3). Call it once per sample of a time series of current and weather.
`transient_rating` finds the current that brings the conductor to its maximum allowable
temperature in a given time, such as a 15-minute emergency rating (§4.2.2).

The maximum allowable conductor temperature is an input; this package doesn't compute
it. It is set by the line's design, usually by the sag at which the conductor reaches its
minimum clearance to ground. The rating is sensitive to it: under the conditions of the
standard's worked example, Drake ACSR is rated 1025 A at 100 °C and 726 A at 75 °C.

The calculation method is always given explicitly; `IEEE738()` implements IEEE Std
738-2023, *IEEE Standard for Calculating the Current-Temperature Relationship of Bare
Overhead Conductors*. Every function cites the section and equation number it
implements, and inputs are [Unitful](https://github.com/PainterQubits/Unitful.jl)
quantities in any compatible unit.

## Installation

```julia
using Pkg
Pkg.add("ConductorRating")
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

To locate the sun from a date and time instead of solar time, load
[SolarPosition.jl](https://github.com/JuliaAstro/SolarPosition.jl) and pass a
`ZonedDateTime` (local time, from TimeZones.jl) or `UTCTime(DateTime(...))` (UTC),
with spans that have a longitude.

## Elevation

Elevation above sea level changes air density and solar intensity, and so the rating.
Line data is usually 2D, so a span without an `elevation` uses 500 m and warns once per
session. That makes ratings 1–2% low for spans near sea level and 4–8% high at 2500 m.
Give each span the highest ground elevation along it where known; the nearest 100 m is
enough. Alternatively, `elevation = GMTED2010(statistic = :median)` looks it up from the
coordinates in USGS terrain data on a 2′ grid, with `:min`, `:mean`, `:median` and `:max`
per cell, each downloaded on first use. See the
[Elevation](https://dmoored4.github.io/ConductorRating.jl/stable/elevation/) page.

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
[Validation](https://dmoored4.github.io/ConductorRating.jl/stable/validation/) page of the
documentation recomputes this table on every docs build and explains each column.

## Conventions

- Dimensional inputs must be Unitful quantities; plain numbers throw. Angles must carry
  `u"°"` or `u"rad"`, since Unitful would read a plain `90` as radians.
- The method is the first argument of every main function, with no default.
- Physical properties have no defaults, except span elevation.
- Inputs the equations can't handle throw, such as a negative wind speed or a conductor
  colder than the air in a steady-state rating. Inputs outside the ranges the standard's
  equations were validated for, such as air below 15 °C (Table 2), are accepted.
- The aim is accurate ratings, not deliberately conservative ones; assumptions the
  standard makes (clear air, full sun) are kept as it states them.

## Not part of IEEE 738

- `IEEE738(irradiance_factor = ...)` scales solar heat intensity, e.g. for cloud cover or
  shading. The default of 1 reproduces the standard. §4.5 asks that such adjustments be
  stated with results.
- `UTCTime` and `ZonedDateTime` replace the standard's sun position equations (25)–(29)
  with SolarPosition.jl.
- `GMTED2010` looks span elevation up from USGS terrain data, which the standard leaves
  to the user.
- `TransPowrACSR("Drake")` looks up a conductor's diameter, resistance, masses and
  stranding on one manufacturer's ACSR data sheet, with its values as printed;
  `TransPowrAAC`, `TransPowrAAAC`, `TransPowrACAR` and `TransPowrACCC` do the same for
  its AAC, AAAC, ACAR and ACCC/TW sheets. The standard leaves conductor data to the user. One value is not
  printed: the ACCC/TW sheet rates up to 180 °C but gives resistance at 25 °C and 75 °C
  only, so the resistance at 200 °C extends that line. `crosssection` draws a
  conductor's round and trapezoidal wires with Makie.
- **Conductor colder than the air.** Eq. (7) for natural convection raises (Ts − Ta) to
  the power 1.25, which has no real value when the conductor is colder than the air.
  This can happen in a time series when a lightly loaded line sits near air temperature
  and the air warms faster than the conductor. It doesn't matter for ratings, since a
  conductor near air temperature is far from its thermal limit. So when the conductor is
  colder than the air at the start of a step, `transient_temperature` raises it to the
  air temperature. The calculation keeps running, and there's no option to turn on.

## Potential development

- CIGRE TB 601 as a second method, `CIGRE601()`.
- Measured solar irradiance. IEEE 738 §5.5 allows direct and diffuse radiation from
  weather stations in real-time ratings, without saying how to combine them. Measured
  global horizontal irradiance could also be compared with its clear-sky value to scale
  the solar heat gain. To be designed together with `CIGRE601()`.
- Radial temperature gradient (IEEE 738 Annex C), if the work on `CIGRE601()` shows that
  both methods need it.

Out of scope: sag-tension and clearance (their result, the maximum allowable conductor
temperature, is an input), fault current (IEEE 738 §4.2.3), covered conductors
(Annex F), conductor data beyond one cited data sheet per conductor family, reading GIS
files or terrain maps, fetching weather data, estimating irradiance from weather data or
imagery (the package uses the estimate), online elevation services, and power flow.

## Dashboard

`gui/` holds a dashboard, ConductorRatingGUI, that rates a study of lines under uncertain
weather and conductor surface. It shows each line's span at its operating current, with
the sag bands from the weather's uncertainty and the distribution of the rating.

![The dashboard's rating and sag page: a span with its sag bands and lowest point, and the rating distribution](gui/assets/rating-and-sag.png)

The GUI is its own package, not a dependency of this one. Its
[documentation page](https://dmoored4.github.io/ConductorRating.jl/stable/gui/) explains
the page, the uncertainty and sag models, and how to run it.

## Documentation

[dmoored4.github.io/ConductorRating.jl](https://dmoored4.github.io/ConductorRating.jl/stable/):
quick start, elevation, validation against the standard, related software, and a
reference organized by section of IEEE 738-2023.

## References

- IEEE Std 738-2023 (Revision of IEEE Std 738-2012), *IEEE Standard for Calculating the
  Current-Temperature Relationship of Bare Overhead Conductors*, IEEE, 2023,
  ISBN 978-1-5044-9820-3.
- [SolarPosition.jl](https://github.com/JuliaAstro/SolarPosition.jl), used by `UTCTime`
  with its default PSA algorithm (Blanco-Muriel et al., *Solar Energy* 70(5), 2001).

ConductorRating.jl is not affiliated with or endorsed by IEEE. It implements the
standard's equations; consult the standard itself for compliance.
