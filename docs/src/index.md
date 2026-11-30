# IEEE738.jl

Steady-state current-temperature calculations for bare overhead conductors following
IEEE Std 738-2023, *IEEE Standard for Calculating the Current-Temperature Relationship of
Bare Overhead Conductors*. Every function cites the section and equation number it
implements, and the [Validation](@ref) page compares results with the standard's worked
example.

## Quick start

The §4.6.1 example from the standard: Drake ACSR at 100 °C, 40 °C air, 0.61 m/s wind
perpendicular to the line, 11:00 solar time on June 10 at 30° N.

```@example quickstart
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

steady_state_rating(line, weather, sun, 100u"°C")
```

The heat balance terms behind that rating:

```@example quickstart
heat_balance(line, weather, sun, 100u"°C")
```

The conductor temperature for a given current (§4.1.2):

```@example quickstart
steady_state_temperature(line, weather, sun, 1000u"A")
```

Functions work on one case at a time. Use `.` or a loop for many:

```@example quickstart
weathers = [Weather(air_temperature = T, wind_speed = 0.61u"m/s", wind_angle = 90u"°")
            for T in [0, 20, 40]u"°C"]
steady_state_rating.(line, weathers, sun, 100u"°C")
```

## Sun position from a date and time

[`IEEE738Sun`](@ref) is the standard's method; it takes a day of year and local solar
time. [`SolarPositionSun`](@ref) takes a UTC date and time and a location, and locates the
sun with [SolarPosition.jl](https://github.com/JuliaAstro/SolarPosition.jl). Both then use
the standard's Eqs. (30)–(32) for intensity.

```@example quickstart
using SolarPosition, Dates

sun = SolarPositionSun(
    utc_datetime = DateTime(2023, 6, 10, 17),
    latitude = 40.5u"°",
    longitude = -74.4u"°",
)
steady_state_rating(line, weather, sun, 100u"°C")
```

## Conventions

- **Units.** Every dimensional input is a Unitful quantity in any compatible unit, e.g.
  `1.108u"inch"` or `104u"°F"`. Plain numbers throw. Angles must carry `u"°"` or
  `u"rad"`, because Unitful would read a plain `90` as 90 radians. Outputs are SI; convert
  them with `uconvert`.
- **Errors over guesses.** Physical properties have no defaults. Inputs outside the range
  the standard defines (e.g. a wind angle above 90°, or a temperature above 100 °C without
  the resistance at 200 °C) throw instead of being clamped or extrapolated.
- **Keyword arguments** for constructors and equation functions, so arguments with the
  same units cannot be swapped silently. The four main functions take positional
  arguments of distinct types, so they broadcast.
- **Equation-level functions** (`IEEE738.natural_convection`, `IEEE738.solar_altitude`,
  ...) are public but not exported. See the [Reference](@ref).

## Differences from the standard

- **Kelvin conversion.** Eqs. (13) and (21) add 273 to convert °C to K. This package
  converts with Unitful (273.15). Radiated heat loss in the worked example rises by about
  0.1%.
- **`irradiance_factor`** on [`IEEE738Sun`](@ref) and [`SolarPositionSun`](@ref) scales
  the solar heat intensity, e.g. for cloud cover. It is not part of IEEE 738; the default
  of 1 reproduces the standard. §4.5 asks that such adjustments be stated with results.
- **[`SolarPositionSun`](@ref)** replaces Eqs. (25)–(29) with SolarPosition.jl.

## Not yet implemented

- Transient and dynamic cases (§4.2, §4.3, Eqs. 3–5 and 34).
- Radial temperature gradient (Annex C) and covered conductors (Annex F).
- A conductor library.
