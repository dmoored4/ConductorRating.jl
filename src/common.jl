# The functions every rating method implements, and the code methods share.

"""
    steady_state_rating(method, span, weather, time, conductor_temperature)

Steady-state thermal rating: the current that holds the conductor at
`conductor_temperature`, usually its maximum allowable temperature.

Broadcasts over any argument. For a branch, rate each span and take the minimum:
`minimum(steady_state_rating.(IEEE738(), spans, weather, time, 100u"°C"))`.

Returns amperes.
"""
function steady_state_rating end

"""
    steady_state_temperature(method, span, weather, time, current)

Steady-state conductor temperature for a given `current`.

Returns °C.
"""
function steady_state_temperature end

"""
    transient_temperature(method, span, weather, time, current, initial_temperature,
                          duration; time_step)

Conductor temperature at the end of an interval of length `duration` with constant
`current`, `weather` and `time`, starting from `initial_temperature`. `time_step` is the
calculation step; its default and limit depend on the method.

For a time series of current and weather (the dynamic case), call it once per interval
and pass each result on as the next initial temperature. With samples every second:

```julia
temperatures = accumulate(eachindex(currents); init = 50.0u"°C") do T, k
    transient_temperature(IEEE738(), span, weathers[k], times[k], currents[k], T, 1u"s")
end
```

Each sample's current and weather are taken to hold until the next sample, so
`temperatures[k]` is the temperature at the end of interval `k`.

Returns °C.
"""
function transient_temperature end

"""
    transient_rating(method, span, weather, time, maximum_temperature,
                     initial_temperature, duration; time_step)

Transient thermal rating: the constant current that takes the conductor from
`initial_temperature` to `maximum_temperature` at the end of `duration`, with constant
`weather` and `time`; e.g. a 15-minute emergency rating. It inverts
[`transient_temperature`](@ref), which gets `time_step`.

Throws if `initial_temperature` is not below `maximum_temperature` (which also catches
the two being swapped), or if the conductor reaches `maximum_temperature` with no
current.

Returns A.
"""
function transient_rating end

"""
    heat_balance(method, span, weather, time, conductor_temperature)

The terms of the steady-state heat balance at `conductor_temperature`, as a NamedTuple.
The terms depend on the method.
"""
function heat_balance end

"""
    solar_heat_gain(method, span, time)

Solar heat gain per unit length on `span` at `time`.

Returns W/m.
"""
function solar_heat_gain end

"""
    conductor_resistance(method, conductor, temperature)

Resistance per unit length of `conductor` at `temperature`, as the method specifies.

Returns Ω/m.
"""
function conductor_resistance end

"""
    sun_position(method, span, time)

Solar altitude ``H_c`` and azimuth ``Z_c`` at the span, as `(; altitude, azimuth)` in
degrees. Azimuth is clockwise from North. Altitude is limited to 0° at night.

- With a [`SolarTime`](@ref): the method's own solar position equations.
- With a [`UTCTime`](@ref) or a `ZonedDateTime` (TimeZones.jl, for local time):
  SolarPosition.jl at the span's location, for any method. Requires
  `using SolarPosition` and a span with a longitude. A plain `DateTime` has no time zone,
  so it throws; wrap it in `UTCTime` if it is UTC.
"""
function sun_position end

sun_position(::RatingMethod, span, time::UTCTime) = solarposition_sun(span, time.datetime)

# ZonedDateTime is the AbstractDateTime of interest; SolarPosition.jl converts it to UTC.
function sun_position(::RatingMethod, span, time::AbstractDateTime)
    if time isa DateTime
        throw(ArgumentError(
            "a DateTime has no time zone: give a ZonedDateTime (TimeZones.jl) for local " *
            "time, or UTCTime(datetime) for UTC; got $(repr(time))"))
    end
    return solarposition_sun(span, time)
end

function solarposition_sun(span, datetime)
    if span.longitude === nothing
        throw(ArgumentError(
            "the sun position from a date and time needs the span's longitude: build " *
            "the span from `start` and `stop`, or give `longitude`"))
    end
    if isempty(methods(solarposition_altitude_azimuth))
        throw(ArgumentError(
            "the sun position from a date and time needs SolarPosition.jl: " *
            "run `using SolarPosition`"))
    end
    return solarposition_altitude_azimuth(span.latitude, span.longitude, datetime)
end

"""
    solarposition_altitude_azimuth(latitude, longitude, datetime)

Defined by the SolarPosition.jl package extension.
"""
function solarposition_altitude_azimuth end

"""
    solve_temperature(heat_surplus, air_temperature)

The conductor temperature at which `heat_surplus` crosses zero, found by bisection.
`heat_surplus(T)` takes a temperature in °C and returns cooling minus heating in W/m, both
as plain numbers; it is never positive at the air temperature.

Returns °C.
"""
function solve_temperature(heat_surplus, air_temperature)
    Ta = ustrip(u"°C", air_temperature)
    upper = temperature_search_limit(heat_surplus, Ta)
    return find_zero(heat_surplus, (Ta, upper), Bisection()) * u"°C"
end

"""
    solve_current(excess_temperature)

The current at which `excess_temperature` crosses zero, found by bisection.
`excess_temperature(I)` takes a current in A and returns the conductor temperature above
its limit in °C, both as plain numbers; it increases with the current.

Returns A.
"""
function solve_current(excess_temperature)
    if excess_temperature(0.0) >= 0
        throw(DomainError(0u"A",
            "the conductor reaches the maximum temperature with no current"))
    end
    upper = current_search_limit(excess_temperature)
    return find_zero(excess_temperature, (0.0, upper), Bisection()) * u"A"
end

# Upper end of the bisection bracket, in A. Doubling from 1 A stops at the first current
# that overshoots, so the conductor is never taken far beyond its limit, where the air
# property fits of the method would not hold.
function current_search_limit(excess_temperature)
    I = 1.0
    while excess_temperature(I) < 0
        I *= 2
        I <= 1e6 || throw(DomainError(I * u"A",
            "no current up to 1 MA reaches the maximum temperature"))
    end
    return I
end

# Upper end of the bisection bracket, in °C. 100 °C is tried first because IEEE 738's
# resistance interpolation (Eq. 33) changes there, and temperatures above it need
# R(200 °C).
function temperature_search_limit(heat_surplus, Ta)
    for T in (100.0, 200.0, 500.0, 1000.0)
        T > Ta && heat_surplus(T) > 0 && return T
    end
    throw(DomainError(Ta, "no steady-state conductor temperature below 1000 °C"))
end
