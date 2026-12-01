# ConductorRating.jl

Thermal ratings of bare overhead conductors. The calculation method is always given
explicitly. [`IEEE738`](@ref) implements IEEE Std 738-2023, *IEEE Standard for
Calculating the Current-Temperature Relationship of Bare Overhead Conductors*; every
function cites the section and equation number it implements, and the
[Validation](@ref) page compares results with the standard's worked example.

## Quick start

The standard's §4.6.1 example: Drake ACSR at 100 °C on a line running East-West at sea
level, 40 °C air, 0.61 m/s wind perpendicular to the line, 11:00 solar time on June 10
at 30° N.

```@example quickstart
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

steady_state_rating(IEEE738(), span, weather, when, 100u"°C")
```

The heat balance terms behind that rating:

```@example quickstart
heat_balance(IEEE738(), span, weather, when, 100u"°C")
```

The conductor temperature for a given current (§4.1.2):

```@example quickstart
steady_state_temperature(IEEE738(), span, weather, when, 1000u"A")
```

Functions work on one case at a time. Use `.` or a loop for many:

```@example quickstart
weathers = [Weather(air_temperature = T, wind_speed = 0.61u"m/s", wind_direction = 0u"°")
            for T in [0, 20, 40]u"°C"]
steady_state_rating.(IEEE738(), span, weathers, when, 100u"°C")
```

## Branches of spans

A span can be given by its endpoints, for example the vertices of an OpenStreetMap line
string. The azimuth and location are computed from them. A branch is a vector of spans;
rate each span and take the minimum.

```@example quickstart
points = [
    (latitude = 38.900u"°", longitude = -101.300u"°"),
    (latitude = 38.905u"°", longitude = -101.290u"°"),
    (latitude = 38.915u"°", longitude = -101.285u"°"),
]
spans = spans_from_points(conductor = drake, points = points, elevation = 1000u"m")
ratings = steady_state_rating.(IEEE738(), spans, weather, when, 100u"°C")
```

```@example quickstart
minimum(ratings)
```

GeoJSON and many GIS tools list longitude first; check the order when converting.
Weather can differ per span too: broadcast over a vector of weather with one entry per
span.

Line data is usually 2D. A span without an `elevation` uses 500 m and warns once per
session; see [Elevation](@ref) for what that costs in accuracy. To look elevation up from
the coordinates instead, pass `elevation = GMTED2010(statistic = :median)` (or `:min`,
`:mean`, `:max`); see [`GMTED2010`](@ref).

## Sun position

| Time input | Sun position | Location from the span |
|:--|:--|:--|
| [`SolarTime`](@ref) | The method's own equations (IEEE 738 Eqs. 25–29), from day of year and local solar time | Latitude |
| [`UTCTime`](@ref) | [SolarPosition.jl](https://github.com/JuliaAstro/SolarPosition.jl), from a UTC date and time | Latitude and longitude |

Either way, solar intensity follows the method's equations (IEEE 738 Eqs. 30–32).
`UTCTime` needs SolarPosition.jl loaded:

```@example quickstart
using SolarPosition, Dates

steady_state_rating(IEEE738(), spans[1], weather, UTCTime(DateTime(2023, 7, 19, 19)), 100u"°C")
```

## Methods

The method is the first argument of every main function, and there is no default, so a
result always says how it was computed.

- [`IEEE738`](@ref)`(; atmosphere = :clear, irradiance_factor = 1)`: IEEE Std 738-2023.
  `atmosphere` selects the clear (Table 4) or industrial (Table 5) solar coefficients.
- CIGRE TB 601 is planned as a second method.

The equation-level functions behind each method are public but not exported. IEEE 738's
are in `ConductorRating.IEEE738Equations`; see the [Reference](@ref).

## Conventions

- **Units.** Every dimensional input is a Unitful quantity in any compatible unit, e.g.
  `1.108u"inch"` or `104u"°F"`. Plain numbers throw. Angles must carry `u"°"` or
  `u"rad"`, because Unitful would read a plain `90` as 90 radians. Outputs are SI;
  convert them with `uconvert`.
- **Errors over guesses.** Physical properties have no defaults, except span elevation
  (see [Elevation](@ref)). Inputs outside what the standard defines throw instead of
  being clamped or extrapolated.
- **Accuracy, not deliberate conservatism.** Understating a rating has system costs too.
  Assumptions the standard itself makes (clear air, full sun) are kept as the standard
  states them.
- **Keyword arguments** for constructors and equation functions, so arguments with the
  same units cannot be swapped silently. The main functions take positional arguments of
  distinct types, so they broadcast.

## Differences from the standard

- **Kelvin conversion.** IEEE 738 Eqs. (13) and (21) add 273 to convert °C to K. This
  package converts with Unitful (273.15). Radiated heat loss in the worked example rises
  by about 0.1%.
- **`irradiance_factor`** on [`IEEE738`](@ref) scales the solar heat intensity, e.g. for
  cloud cover or shading. It is not part of IEEE 738; the default of 1 reproduces the
  standard. §4.5 asks that such adjustments be stated with results.
- **[`UTCTime`](@ref)** replaces Eqs. (25)–(29) with SolarPosition.jl.
- **[`GMTED2010`](@ref)** looks span elevation up from USGS terrain data, which the
  standard leaves to the user.

## Scope

In scope: the heat balance and the ratings and temperatures that follow from it, plus
small conveniences (span geometry from coordinates, wind angle from wind direction).

Out of scope: sag-tension and clearance (their result, the maximum allowable conductor
temperature, is an input here), reading GIS files, fetching weather data, online
elevation services, conductor databases, and power flow.

Potential development:

- CIGRE TB 601 as a second method.
- Transient and dynamic cases (IEEE 738 §4.2, §4.3, Eqs. 3–5 and 34).
- Measured solar irradiance, as a raw value or as global horizontal irradiance.
- Span elevation from 3D line strings and from user-supplied terrain maps.
- Radial temperature gradient (Annex C) and covered conductors (Annex F).
- A conductor library, once a citable data source is available.

## References

- IEEE Std 738-2023 (Revision of IEEE Std 738-2012), *IEEE Standard for Calculating the
  Current-Temperature Relationship of Bare Overhead Conductors*, IEEE, approved 29 June
  2023, ISBN 978-1-5044-9820-3.
- [SolarPosition.jl](https://github.com/JuliaAstro/SolarPosition.jl), used by
  [`UTCTime`](@ref) with its default PSA algorithm: M. Blanco-Muriel et al., "Computing
  the solar vector," *Solar Energy* 70(5), 2001.

ConductorRating.jl is not affiliated with or endorsed by IEEE. It implements the
standard's equations; consult the standard itself for compliance.
