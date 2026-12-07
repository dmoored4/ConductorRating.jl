# Inputs shared by all rating methods: the conductor, its span, the weather, and the time
# that sets the sun's position.

"""
    RatingMethod

Supertype of the calculation methods. [`IEEE738`](@ref) is the only one so far; CIGRE
TB 601 is planned.
"""
abstract type RatingMethod end

"""
    Conductor(; diameter, emissivity, absorptivity, resistance, heat_capacity, stranding,
              name)

A bare overhead conductor. For one from a data sheet, see
[`Conductor(::TransPowrACSR)`](@ref).

# Keywords
- `diameter`: outside diameter ``D_0`` (length).
- `emissivity`: ``ε``, between 0 and 1 (IEEE 738 §5.4).
- `absorptivity`: solar absorptivity ``α``, between 0 and 1 (IEEE 738 §5.4, §5.5).
- `resistance`: resistance per unit length as `temperature => resistance` pairs. IEEE 738
  interpolates between 25 °C and 75 °C for conductor temperatures up to 100 °C, and
  between 25 °C and 200 °C above that (§4.4.6). Supply the points your calculations
  need. Use ac values at the operating frequency, including skin and magnetic core
  effects, or dc values for a dc line.
- `heat_capacity`: heat capacity per unit length ``mC_p`` (e.g. J/(m⋅K)), needed only by
  [`transient_temperature`](@ref) and [`transient_rating`](@ref). For a conductor of
  several materials, sum mass per unit length times specific heat over the materials
  (IEEE 738 §4.4.7, Eq. 34), e.g. with `ConductorRating.IEEE738Equations.heat_capacity`.
- `stranding`: optional [`Stranding`](@ref), for drawing the cross-section with
  [`crosssection`](@ref). Its outside diameter must be within 1% of `diameter`. IEEE 738
  does not use it.
- `name`: optional label, e.g. `"Drake (795.0 kcmil 26/7 ACSR)"`.

Emissivity and absorptivity depend on surface condition, which changes with age and
environment (IEEE 738 §5.4), so they have no defaults.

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
struct Conductor{D,E,A,R,C,S,N}
    diameter::D
    emissivity::E
    absorptivity::A
    resistance::R
    heat_capacity::C
    stranding::S
    name::N

    function Conductor(; diameter, emissivity, absorptivity, resistance,
                       heat_capacity = nothing, stranding = nothing, name = nothing)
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
        if heat_capacity !== nothing
            require_dimension("heat_capacity", heat_capacity, u"J/(m*K)")
            heat_capacity > zero(heat_capacity) || throw(DomainError(heat_capacity,
                "heat capacity must be positive"))
        end
        if stranding !== nothing
            stranding isa Stranding || throw(ArgumentError(
                "`stranding` must be a `Stranding`; got $(repr(stranding))"))
            # 1% allows for the rounding of printed wire and outside diameters.
            Ds = outside_diameter(stranding)
            isapprox(Ds, diameter; rtol = 0.01) || throw(ArgumentError(
                "`diameter` is $diameter, but the stranding's outside diameter is $Ds"))
        end
        if !(name === nothing || name isa AbstractString)
            throw(ArgumentError("`name` must be a string; got $(repr(name))"))
        end
        return new{typeof(diameter),typeof(emissivity),typeof(absorptivity),
                   typeof(resistance),typeof(heat_capacity),typeof(stranding),
                   typeof(name)}(
            diameter, emissivity, absorptivity, resistance, heat_capacity, stranding, name)
    end
end

"""
Elevation used when a [`Span`](@ref) is given none. Most line data (e.g. OpenStreetMap)
is 2D, so this is a mid-range value; the documentation's Elevation page gives the size
of the error.
"""
const DEFAULT_ELEVATION = 500u"m"

"""
    Span(; conductor, start, stop, elevation)
    Span(; conductor, azimuth, latitude, longitude, elevation)

One span of an overhead line: its conductor, orientation, location and elevation.

Give the span either by its endpoints or by its orientation and location:

- `start`, `stop`: endpoints as `(latitude = …, longitude = …)` in degrees, e.g. from
  the vertices of an OpenStreetMap line string. The azimuth and the midpoint (used as the
  span's location) are computed from them.
- `azimuth`, `latitude`, and optionally `longitude`: the azimuth of the line ``Z_l``,
  clockwise from North (a North-South line is 0°, an East-West line 90°). `longitude`
  is needed only with [`UTCTime`](@ref).

# Keywords
- `conductor`: a [`Conductor`](@ref).
- `elevation`: elevation above sea level ``H_e``; use the highest ground elevation along
  the span (IEEE 738 §4.4.3.6, §4.4.5.6). Or a terrain map such as [`GMTED2010`](@ref),
  which looks it up from the endpoints, or from `latitude` and `longitude`. If omitted,
  500 m is used and a warning is printed once per session. That makes ratings about
  1–2% low for a span at sea level and 4–8% high at 2500 m; see the Elevation page of
  the documentation.

A branch of several spans is a vector of spans, e.g. from [`spans_from_points`](@ref).
Rate each span and take the minimum:
`minimum(steady_state_rating.(IEEE738(), spans, weather, time, 100u"°C"))`.
"""
struct Span{C,Z,L,M,H}
    conductor::C
    azimuth::Z
    latitude::L
    longitude::M
    elevation::H

    function Span(; conductor, start = nothing, stop = nothing, azimuth = nothing,
                  latitude = nothing, longitude = nothing, elevation = nothing)
        conductor isa Conductor || throw(ArgumentError(
            "`conductor` must be a Conductor; got $(repr(conductor))"))

        has_endpoints = start !== nothing || stop !== nothing
        has_orientation = azimuth !== nothing || latitude !== nothing || longitude !== nothing
        if has_endpoints == has_orientation
            throw(ArgumentError(
                "give either `start` and `stop`, or `azimuth` and `latitude` (and optionally `longitude`)"))
        end

        if has_endpoints
            if start === nothing || stop === nothing
                throw(ArgumentError("give both `start` and `stop`"))
            end
            azimuth = span_azimuth(start, stop)
            (; latitude, longitude) = span_midpoint(start, stop)
        else
            azimuth === nothing && throw(ArgumentError("`azimuth` is required with `latitude`"))
            latitude === nothing && throw(ArgumentError("`latitude` is required with `azimuth`"))
            azimuth_degrees("azimuth", azimuth)
            latitude_degrees(latitude)
            longitude === nothing || longitude_degrees(longitude)
        end

        elevation = span_elevation(elevation, start, stop, latitude, longitude)
        return new{typeof(conductor),typeof(azimuth),typeof(latitude),typeof(longitude),
                   typeof(elevation)}(conductor, azimuth, latitude, longitude, elevation)
    end
end

function span_elevation(elevation, start, stop, latitude, longitude)
    if elevation === nothing
        @warn "Span elevation not given; using $DEFAULT_ELEVATION. Ratings are about 1–2% " *
              "low for a span at sea level and 4–8% high at 2500 m. Give `elevation` to " *
              "avoid this; see the Elevation page of the documentation." maxlog = 1
        return DEFAULT_ELEVATION
    end
    return require_dimension("elevation", elevation, u"m")
end

"""
    Weather(; air_temperature, wind_speed, wind_direction)

Weather at a span.

# Keywords
- `air_temperature`: ambient air temperature ``T_a``.
- `wind_speed`: ``V_w``, zero or positive.
- `wind_direction`: clockwise from North, 0° to 360°. Either the direction the wind
  blows from or the direction it blows towards gives the same result. The angle to each
  span is computed from the span's azimuth.

IEEE 738's forced convection equations are validated for air temperatures of 15 °C to
260 °C (Table 2). Colder air is accepted; §4.4.3.2 recommends additional caution there.
"""
struct Weather{T,V,D}
    air_temperature::T
    wind_speed::V
    wind_direction::D

    function Weather(; air_temperature, wind_speed, wind_direction)
        require_dimension("air_temperature", air_temperature, u"K")
        require_dimension("wind_speed", wind_speed, u"m/s")
        wind_speed >= zero(wind_speed) || throw(DomainError(wind_speed,
            "wind speed cannot be negative"))
        azimuth_degrees("wind_direction", wind_direction)
        return new{typeof(air_temperature),typeof(wind_speed),typeof(wind_direction)}(
            air_temperature, wind_speed, wind_direction)
    end
end

"""
    SolarTime(; day_of_year, solar_time)

A time as day of year and local solar time, the inputs to IEEE 738's solar position
equations (§4.4.5, Eqs. 25–29). The latitude comes from the span.

# Keywords
- `day_of_year`: ``N``, e.g. 161 for June 10.
- `solar_time`: local solar time since midnight, e.g. `11u"hr"`. Solar noon is 12 h.
  This is not clock time (§4.4.5.2).
"""
struct SolarTime{N,T}
    day_of_year::N
    solar_time::T

    function SolarTime(; day_of_year, solar_time)
        check_day_of_year(day_of_year)
        solar_hours(solar_time)
        return new{typeof(day_of_year),typeof(solar_time)}(day_of_year, solar_time)
    end
end

"""
    UTCTime(datetime)

A date and time in UTC. The sun's position is computed with SolarPosition.jl (its default
algorithm) at the span's location, which requires `using SolarPosition` and a span with a
longitude.

For local time, pass a `ZonedDateTime` (TimeZones.jl) as the time instead, e.g.
`ZonedDateTime(2023, 7, 19, 14, tz"America/Chicago")`; SolarPosition.jl converts it to UTC.

**Not the IEEE 738 method:** SolarPosition.jl replaces the standard's solar position
equations (25)–(29). Solar intensity still follows the method's own equations.
"""
struct UTCTime
    datetime::DateTime

    function UTCTime(datetime)
        datetime isa DateTime || throw(ArgumentError(
            "UTCTime needs a DateTime in UTC; got $(repr(datetime)). " *
            "Pass a ZonedDateTime as the time directly, without UTCTime"))
        return new(datetime)
    end
end

# Each of these is one value, so `.` broadcasts over the other arguments.
Base.broadcastable(x::Union{RatingMethod,Conductor,Span,Weather,SolarTime,UTCTime}) = Ref(x)
