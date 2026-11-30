# Steady-state heat balance, rating and temperature, IEEE 738-2023 §4.1 and §4.4.1.
#
# The radial temperature gradient is neglected (§4.5.2), so the conductor temperature is
# used both as the surface temperature Ts and as the average aluminum temperature Tavg.

"""
    solar_heat_gain(line, sun)

Solar heat gain per unit length on `line`, ``q_s``: sun position from `sun`, then
Eqs. (30), (32), (31), (24) and (23). If `sun.irradiance_factor` is not 1, the result
includes that non-standard adjustment.

Returns W/m.
"""
function solar_heat_gain(line, sun)
    (; altitude, azimuth) = sun_position(sun)
    Qs = solar_heat_intensity(altitude; atmosphere = sun.atmosphere)
    Qse = solar_elevation_factor(line.elevation) * Qs * sun.irradiance_factor
    θ = solar_incidence_angle(; solar_altitude = altitude, solar_azimuth = azimuth,
                              line_azimuth = line.azimuth)
    return solar_heat_gain(; absorptivity = line.conductor.absorptivity,
                           heat_intensity = Qse, incidence_angle = θ,
                           diameter = line.conductor.diameter)
end

"""
    heat_balance(line, weather, sun, conductor_temperature)

Terms of the steady-state heat balance at `conductor_temperature`, as a NamedTuple
`(; convective_heat_loss, radiated_heat_loss, solar_heat_gain, resistance)`.

IEEE 738-2023 §4.4.1, Eq. (1):

```math
q_c + q_r = q_s + I^2 R(T_{avg})
```
"""
function heat_balance(line, weather, sun, conductor_temperature)
    conductor = line.conductor
    return (
        convective_heat_loss = convective_heat_loss(;
            diameter = conductor.diameter,
            surface_temperature = conductor_temperature,
            air_temperature = weather.air_temperature,
            wind_speed = weather.wind_speed,
            wind_angle = weather.wind_angle,
            elevation = line.elevation,
        ),
        radiated_heat_loss = radiated_heat_loss(;
            diameter = conductor.diameter,
            emissivity = conductor.emissivity,
            surface_temperature = conductor_temperature,
            air_temperature = weather.air_temperature,
        ),
        solar_heat_gain = solar_heat_gain(line, sun),
        resistance = conductor_resistance(conductor, conductor_temperature),
    )
end

"""
    steady_state_rating(line, weather, sun, conductor_temperature)

Steady-state thermal rating: the current that holds the conductor at
`conductor_temperature` (usually its maximum allowable temperature) (§4.1.1).

IEEE 738-2023 §4.4.1, Eq. (2):

```math
I = \\sqrt{\\frac{q_c + q_r - q_s}{R(T_{avg})}}
```

Throws if solar heating exceeds cooling at that temperature, since no current satisfies
Eq. (1). Broadcasts over any argument, e.g.
`steady_state_rating.(line, weathers, sun, 100u"°C")`.

Returns amperes.
"""
function steady_state_rating(line, weather, sun, conductor_temperature)
    terms = heat_balance(line, weather, sun, conductor_temperature)
    qc = terms.convective_heat_loss
    qr = terms.radiated_heat_loss
    qs = terms.solar_heat_gain
    R = terms.resistance
    if qc + qr < qs
        throw(DomainError(conductor_temperature,
            "solar heat gain exceeds convective and radiated heat loss at this " *
            "conductor temperature, so no current satisfies Eq. (1)"))
    end
    return uconvert(u"A", sqrt((qc + qr - qs) / R))
end

"""
    steady_state_temperature(line, weather, sun, current)

Steady-state conductor temperature for a given `current` (§4.1.2): the temperature at
which Eq. (1) balances, found by bisection.

Temperatures above 100 °C need the conductor's resistance at 200 °C (§4.4.6).

Returns °C.
"""
function steady_state_temperature(line, weather, sun, current)
    ustrip(u"A", current) >= 0 || throw(DomainError(current, "current cannot be negative"))
    Ta = ustrip(u"°C", weather.air_temperature)

    # Eq. (1) rearranged to qc + qr - qs - I²R, in W/m. Negative means the conductor is
    # below its steady-state temperature.
    function heat_surplus(T)
        terms = heat_balance(line, weather, sun, T * u"°C")
        q = terms.convective_heat_loss + terms.radiated_heat_loss -
            terms.solar_heat_gain - current^2 * terms.resistance
        return ustrip(u"W/m", q)
    end

    upper = temperature_search_limit(heat_surplus, Ta)
    return find_zero(heat_surplus, (Ta, upper), Bisection()) * u"°C"
end

# Upper end of the bisection bracket, in °C. 100 °C is tried first because Eq. (33)
# changes interpolation points there (§4.4.6), and any temperature above it needs
# R(200 °C). At the air temperature the surplus is never positive, since qc = qr = 0.
function temperature_search_limit(heat_surplus, Ta)
    for T in (100.0, 200.0, 500.0, 1000.0)
        T > Ta && heat_surplus(T) > 0 && return T
    end
    throw(DomainError(Ta, "no steady-state conductor temperature below 1000 °C"))
end
