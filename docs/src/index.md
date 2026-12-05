# ConductorRating.jl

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
| ``I`` | conductor current (A) | output of Eq. (2); input when solving for temperature |
| ``q_c`` | convective heat loss (W/m) | wind speed and direction, air temperature, elevation, diameter, conductor temperature |
| ``q_r`` | radiated heat loss (W/m) | conductor and air temperature, diameter, emissivity |
| ``q_s`` | solar heat gain (W/m) | sun position (date, time, location), line azimuth, elevation, diameter, absorptivity |
| ``R(T_{avg})`` | AC resistance per unit length at the average conductor temperature (Ω/m) | resistance at two reference temperatures, conductor temperature |

For a rating, the surface and average conductor temperatures are both set to the
maximum allowable temperature, and Eq. (2) gives the current
([`steady_state_rating`](@ref)). For a given current, Eq. (1) is solved for the
temperature ([`steady_state_temperature`](@ref), §4.1.2). [`heat_balance`](@ref)
returns the four terms.

The maximum allowable conductor temperature is an input; this package doesn't compute
it. It is set by the line's design, usually by the sag at which the conductor reaches its
minimum clearance to ground. The rating is sensitive to it: under the conditions of the
standard's worked example, Drake ACSR is rated 1025 A at 100 °C and 726 A at 75 °C.

The calculation method is always given explicitly. [`IEEE738`](@ref) implements IEEE Std
738-2023, *IEEE Standard for Calculating the Current-Temperature Relationship of Bare
Overhead Conductors*; every function cites the section and equation number it
implements, and the [Validation](@ref) page compares results with the standard's worked
example.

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
session; see [Elevation](@ref) for the resulting error. To look elevation up from
the coordinates instead, pass `elevation = GMTED2010(statistic = :median)` (or `:min`,
`:mean`, `:max`); see [`GMTED2010`](@ref).

## Sun position

| Time input | Sun position | Location from the span |
|:--|:--|:--|
| [`SolarTime`](@ref) | The method's own equations (IEEE 738 Eqs. 25–29), from day of year and local solar time | Latitude |
| [`UTCTime`](@ref) | [SolarPosition.jl](https://github.com/JuliaAstro/SolarPosition.jl), from a UTC date and time | Latitude and longitude |
| `ZonedDateTime` (TimeZones.jl) | SolarPosition.jl, from a local date and time with its time zone | Latitude and longitude |

Either way, solar intensity follows the method's equations (IEEE 738 Eqs. 30–32).
`UTCTime` and `ZonedDateTime` need SolarPosition.jl loaded:

```@example quickstart
using SolarPosition, Dates

steady_state_rating(IEEE738(), spans[1], weather, UTCTime(DateTime(2023, 7, 19, 19)), 100u"°C")
```

For local time, pass a `ZonedDateTime` as the time. 14:00 Central Daylight Time is the
same instant as 19:00 UTC, so this gives the same rating:

```julia
using TimeZones

steady_state_rating(IEEE738(), spans[1], weather,
                    ZonedDateTime(2023, 7, 19, 14, tz"America/Chicago"), 100u"°C")
```

A plain `DateTime` has no time zone, so passing one as the time throws.

## Transient and dynamic temperature

When current or weather changes, the conductor temperature follows over several minutes.
IEEE 738 §4.4.2 adds the heat stored in the conductor to the heat balance:

```math
q_c + q_r + mC_p \frac{dT_{avg}}{dt} = q_s + I^2 R(T_{avg}) \tag{3}
```

[`transient_temperature`](@ref) steps this forward from an initial temperature, with
time steps of 10 s or less (§4.2.1, Eq. 5). It needs the conductor's heat capacity per
unit length ``mC_p`` (§4.4.7). The §4.6.3 example sums it over Drake's steel core and
aluminum strands (Eq. 34), and adds the resistance at 200 °C that temperatures above
100 °C need:

```@example quickstart
hot_drake = Conductor(
    diameter = 28.14u"mm",
    emissivity = 0.8,
    absorptivity = 0.8,
    resistance = (25u"°C" => 7.283e-5u"Ω/m", 75u"°C" => 8.688e-5u"Ω/m",
                  200u"°C" => 1.220e-4u"Ω/m"),
    heat_capacity = ConductorRating.IEEE738Equations.heat_capacity((
        0.5126u"kg/m" => 476u"J/(kg*K)",  # galvanized steel core, Table 7
        1.116u"kg/m" => 955u"J/(kg*K)",   # aluminum strands, Table 7
    )),
)
hot_span = Span(conductor = hot_drake, azimuth = 90u"°", latitude = 30u"°", elevation = 0u"m")
nothing # hide
```

The §4.6.4 example: from steady state at 100 °C, 1312 A for 15 minutes brings the
conductor to 125 °C.

```@example quickstart
transient_temperature(IEEE738(), hot_span, weather, when, 1312u"A", 100u"°C", 15u"minute")
```

[`transient_rating`](@ref) works the other way, from temperatures to current. The current
that brings the conductor from 100 °C to 125 °C in 15 minutes is the 15-minute transient
thermal rating (§4.2.2); the maximum temperature comes before the initial one:

```@example quickstart
transient_rating(IEEE738(), hot_span, weather, when, 125u"°C", 100u"°C", 15u"minute")
```

For a time series of current and weather (the dynamic case, §4.3), call it once per
sample and pass each temperature on to the next call. Each sample's current and weather
hold until the next sample. Here, one hour of current sampled every second:

```@example quickstart
currents = [1000 + 300 * sin(2π * k / 3600) for k in 1:3600] .* u"A"
temperatures = accumulate(currents; init = 100.0u"°C") do T, I
    transient_temperature(IEEE738(), hot_span, weather, when, I, T, 1u"s")
end
extrema(temperatures)
```

Eq. (7) for natural convection raises ``T_s - T_a`` to the power 1.25, which has no real
value when the conductor is colder than the air. This can happen in a time series when a
lightly loaded line sits near air temperature and the air warms faster than the
conductor. It doesn't matter for ratings, since a conductor near air temperature is far
from its thermal limit. So when the conductor is colder than the air at the start of a
step, `transient_temperature` raises it to the air temperature. The calculation keeps
running, and there's no option to turn on. This is not part of IEEE 738.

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
  (see [Elevation](@ref)). Inputs the equations can't handle throw, such as a negative
  wind speed or a conductor colder than the air in a steady-state rating. Inputs outside
  the ranges the standard's equations were validated for, such as air below 15 °C
  (Table 2), are accepted.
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
- **[`UTCTime`](@ref)** and `ZonedDateTime` replace Eqs. (25)–(29) with SolarPosition.jl.
- **[`GMTED2010`](@ref)** looks span elevation up from USGS terrain data, which the
  standard leaves to the user.

## Scope

In scope: the heat balance and the ratings and temperatures that follow from it, plus
small conveniences (span geometry from coordinates, wind angle from wind direction).

Out of scope: sag-tension and clearance (their result, the maximum allowable conductor
temperature, is an input here), fault current (IEEE 738 §4.2.3), covered conductors
(Annex F), a conductor library, reading GIS files or terrain maps, fetching weather data,
estimating irradiance from weather data or imagery (the package uses the estimate),
online elevation services, and power flow.

Potential development:

- CIGRE TB 601 as a second method, `CIGRE601()`.
- Measured solar irradiance. IEEE 738 §5.5 allows direct and diffuse radiation from
  weather stations in real-time ratings, without saying how to combine them. Measured
  global horizontal irradiance could also be compared with its clear-sky value to scale
  the solar heat gain. To be designed together with `CIGRE601()`.
- Radial temperature gradient (IEEE 738 Annex C), if the work on `CIGRE601()` shows that
  both methods need it.

## Related software

Other open implementations, all in Python:

- [linerate](https://github.com/statnett/linerate) (Statnett): equations from CIGRE
  TB 601, CIGRE TB 207 and IEEE 738; steady-state ampacity and temperature, and a basic
  short-time rating.
- [pypacity](https://github.com/gteasoft/pypacity): IEEE 738 and CIGRE TB 601, steady
  state and transient.
- [thermohl](https://github.com/phlowers/thermohl) (RTE): IEEE 738-2012, CIGRE TB 207
  and RTE's own models; steady-state temperature and ampacity, and transient
  temperature.
- [DynamicLineRatings](https://github.com/NREL/DynamicLineRatings) (NREL): hourly
  ratings for U.S. transmission lines from WIND Toolkit and NSRDB weather data.

ConductorRating.jl implements the 2023 edition of IEEE 738 in Julia, one function per
equation, each citing the standard.

## References

- IEEE Std 738-2023 (Revision of IEEE Std 738-2012), *IEEE Standard for Calculating the
  Current-Temperature Relationship of Bare Overhead Conductors*, IEEE, approved 29 June
  2023, ISBN 978-1-5044-9820-3.
- [SolarPosition.jl](https://github.com/JuliaAstro/SolarPosition.jl), used by
  [`UTCTime`](@ref) with its default PSA algorithm: M. Blanco-Muriel et al., "Computing
  the solar vector," *Solar Energy* 70(5), 2001.

ConductorRating.jl is not affiliated with or endorsed by IEEE. It implements the
standard's equations; consult the standard itself for compliance.
