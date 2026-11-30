"""
    Conductor(; diameter, emissivity, absorptivity, resistance)

A bare overhead conductor.

# Keywords
- `diameter`: outside diameter ``D_0`` (length).
- `emissivity`: ``ε``, between 0 and 1 (§5.4).
- `absorptivity`: solar absorptivity ``α``, between 0 and 1 (§5.4, §5.5).
- `resistance`: resistance per unit length as `temperature => resistance` pairs.
  Eq. (33) interpolates between 25 °C and 75 °C for conductor temperatures up to
  100 °C, and between 25 °C and 200 °C above that (§4.4.6). Supply the points your
  calculations need. Use ac values at the operating frequency, including skin and
  magnetic core effects, or dc values for a dc line (§4.4.6).

Emissivity and absorptivity depend on surface condition, which changes with age and
environment (§5.4), so they have no defaults.

# Example
```julia
drake = Conductor(
    diameter = 28.14u"mm",
    emissivity = 0.8,
    absorptivity = 0.8,
    resistance = (25u"°C" => 7.283e-5u"Ω/m", 75u"°C" => 8.688e-5u"Ω/m"),
)
```
"""
struct Conductor{D,E,A,R}
    diameter::D
    emissivity::E
    absorptivity::A
    resistance::R

    function Conductor(; diameter, emissivity, absorptivity, resistance)
        require_dimension("diameter", diameter, u"m")
        diameter > zero(diameter) || throw(DomainError(diameter, "diameter must be positive"))
        fraction("emissivity", emissivity)
        fraction("absorptivity", absorptivity)
        resistance = Tuple(resistance)
        for point in resistance
            point isa Pair || throw(ArgumentError(
                "`resistance` must be `temperature => resistance` pairs; got $(repr(point))"))
            require_dimension("resistance temperature", first(point), u"K")
            require_dimension("resistance", last(point), u"Ω/m")
        end
        return new{typeof(diameter),typeof(emissivity),typeof(absorptivity),typeof(resistance)}(
            diameter, emissivity, absorptivity, resistance)
    end
end

"""
    OverheadLine(; conductor, azimuth, elevation)

A line section: its conductor, orientation and elevation.

# Keywords
- `conductor`: a [`Conductor`](@ref).
- `azimuth`: azimuth of the line ``Z_l``, clockwise from North; a North-South line is 0°
  and an East-West line is 90° (§4.4.5).
- `elevation`: elevation above sea level ``H_e``. §4.4.3.6 and §4.4.5.6 call for the
  highest elevation along the line, as this is the most conservative.
"""
struct OverheadLine{C,Z,H}
    conductor::C
    azimuth::Z
    elevation::H

    function OverheadLine(; conductor, azimuth, elevation)
        conductor isa Conductor || throw(ArgumentError(
            "`conductor` must be a Conductor; got $(repr(conductor))"))
        Zl = angle_in_degrees("azimuth", azimuth)
        0 <= Zl <= 360 || throw(DomainError(azimuth, "azimuth must be between 0° and 360°"))
        require_dimension("elevation", elevation, u"m")
        return new{typeof(conductor),typeof(azimuth),typeof(elevation)}(
            conductor, azimuth, elevation)
    end
end

"""
    Weather(; air_temperature, wind_speed, wind_angle)

Weather at the conductor.

# Keywords
- `air_temperature`: ambient air temperature ``T_a``.
- `wind_speed`: ``V_w``, zero or positive.
- `wind_angle`: angle ``ϕ`` between the wind and the conductor axis, from 0° (parallel)
  to 90° (perpendicular) (§4.4.3.8). Use [`wind_conductor_angle`](@ref) to get it from a
  wind direction and line azimuth.

The forced convection equations are validated for air temperatures of 15 °C to 260 °C
(Table 2). Colder air is accepted; §4.4.3.2 recommends additional caution there.
"""
struct Weather{T,V,A}
    air_temperature::T
    wind_speed::V
    wind_angle::A

    function Weather(; air_temperature, wind_speed, wind_angle)
        require_dimension("air_temperature", air_temperature, u"K")
        require_dimension("wind_speed", wind_speed, u"m/s")
        wind_speed >= zero(wind_speed) || throw(DomainError(wind_speed,
            "wind speed cannot be negative"))
        wind_angle_degrees(wind_angle)
        return new{typeof(air_temperature),typeof(wind_speed),typeof(wind_angle)}(
            air_temperature, wind_speed, wind_angle)
    end
end

"""
    AbstractSun

Supertype of the ways to locate the sun: [`IEEE738Sun`](@ref) (the standard's method)
and [`SolarPositionSun`](@ref) (SolarPosition.jl).
"""
abstract type AbstractSun end

"""
    IEEE738Sun(; latitude, day_of_year, solar_time, atmosphere = :clear, irradiance_factor = 1)

Sun position and intensity by the IEEE 738-2023 method, §4.4.5, Eqs. (25)–(32).

# Keywords
- `latitude`: latitude of the line, -90° to 90°.
- `day_of_year`: ``N``, e.g. 161 for June 10 (Eq. 27).
- `solar_time`: local solar time since midnight, e.g. `11u"hr"`. Solar noon is 12 h.
  This is not clock time (§4.4.5.2).
- `atmosphere`: `:clear` (Table 4) or `:industrial` (Table 5). The standard uses clear
  air unless engineering judgment supports industrial (§4.4.5.5).
- `irradiance_factor`: multiplier on ``Q_{se}``, e.g. for cloud cover. **Not part of
  IEEE 738.** The default of 1 reproduces the standard. §4.5 requires such adjustments to
  be stated when reporting results.
"""
struct IEEE738Sun{L,N,T,A,F} <: AbstractSun
    latitude::L
    day_of_year::N
    solar_time::T
    atmosphere::A
    irradiance_factor::F

    function IEEE738Sun(; latitude, day_of_year, solar_time, atmosphere = :clear,
                        irradiance_factor = 1)
        latitude_degrees(latitude)
        check_day_of_year(day_of_year)
        solar_hours(solar_time)
        atmosphere_coefficients(atmosphere)
        check_irradiance_factor(irradiance_factor)
        return new{typeof(latitude),typeof(day_of_year),typeof(solar_time),
                   typeof(atmosphere),typeof(irradiance_factor)}(
            latitude, day_of_year, solar_time, atmosphere, irradiance_factor)
    end
end

"""
    SolarPositionSun(; utc_datetime, latitude, longitude, atmosphere = :clear, irradiance_factor = 1)

Sun position from SolarPosition.jl (its default algorithm), with intensity from the
IEEE 738-2023 Eqs. (30)–(32). Requires `using SolarPosition`.

**Not the IEEE 738 method.** SolarPosition.jl locates the sun more accurately than
Eqs. (25)–(29), and it works from a date and time rather than solar time. Use
[`IEEE738Sun`](@ref) to follow the standard.

# Keywords
- `utc_datetime`: a `DateTime` in UTC. Convert local times first; a `DateTime` carries no
  time zone.
- `latitude`: -90° to 90°.
- `longitude`: -180° to 180°, positive east.
- `atmosphere`, `irradiance_factor`: as for [`IEEE738Sun`](@ref).
"""
struct SolarPositionSun{L,M,A,F} <: AbstractSun
    utc_datetime::DateTime
    latitude::L
    longitude::M
    atmosphere::A
    irradiance_factor::F

    function SolarPositionSun(; utc_datetime, latitude, longitude, atmosphere = :clear,
                              irradiance_factor = 1)
        utc_datetime isa DateTime || throw(ArgumentError(
            "`utc_datetime` must be a DateTime in UTC; got $(repr(utc_datetime))"))
        latitude_degrees(latitude)
        longitude_degrees(longitude)
        atmosphere_coefficients(atmosphere)
        check_irradiance_factor(irradiance_factor)
        return new{typeof(latitude),typeof(longitude),typeof(atmosphere),
                   typeof(irradiance_factor)}(
            utc_datetime, latitude, longitude, atmosphere, irradiance_factor)
    end
end

function check_irradiance_factor(irradiance_factor)
    factor = ustrip(NoUnits, irradiance_factor)
    factor >= 0 || throw(DomainError(irradiance_factor, "`irradiance_factor` cannot be negative"))
    return factor
end

# Each of these is one value, so `.` broadcasts over the other arguments.
Base.broadcastable(x::Union{Conductor,OverheadLine,Weather,AbstractSun}) = Ref(x)
