# The IEEE 738-2023 method: the common functions implemented with IEEE738Equations.
#
# The radial temperature gradient is neglected (§4.5.2), so the conductor temperature is
# used both as the surface temperature Ts and as the average aluminum temperature Tavg.

"""
    IEEE738(; atmosphere = :clear, irradiance_factor = 1)

The IEEE Std 738-2023 method.

# Keywords
- `atmosphere`: `:clear` (Table 4) or `:industrial` (Table 5) coefficients for solar
  heat intensity. The standard uses clear air unless engineering judgment supports
  industrial (§4.4.5.5).
- `irradiance_factor`: multiplier on the solar heat intensity ``Q_{se}``, e.g. for cloud
  cover or shading. **Not part of IEEE 738.** The default of 1 reproduces the standard.
  §4.5 asks that such adjustments be stated with results.
"""
struct IEEE738{A,F} <: RatingMethod
    atmosphere::A
    irradiance_factor::F

    function IEEE738(; atmosphere = :clear, irradiance_factor = 1)
        IEEE738Equations.atmosphere_coefficients(atmosphere)
        check_irradiance_factor(irradiance_factor)
        return new{typeof(atmosphere),typeof(irradiance_factor)}(atmosphere, irradiance_factor)
    end
end

# Eqs. (25)–(29), with the latitude of the span.
function sun_position(::IEEE738, span, time::SolarTime)
    δ = IEEE738Equations.solar_declination(time.day_of_year)
    ω = IEEE738Equations.hour_angle(time.solar_time)
    return (
        altitude = IEEE738Equations.solar_altitude(;
            latitude = span.latitude, declination = δ, hour_angle = ω),
        azimuth = IEEE738Equations.solar_azimuth(;
            latitude = span.latitude, declination = δ, hour_angle = ω),
    )
end

"""
    solar_heat_gain(method::IEEE738, span, time)

IEEE 738 solar heat gain: the sun position, then Eqs. (30), (32), (31), (24) and (23).
If `method.irradiance_factor` is not 1, the result includes that non-standard
adjustment.
"""
function solar_heat_gain(method::IEEE738, span, time)
    (; altitude, azimuth) = sun_position(method, span, time)
    Qs = IEEE738Equations.solar_heat_intensity(altitude; atmosphere = method.atmosphere)
    Qse = IEEE738Equations.solar_elevation_factor(span.elevation) * Qs *
          method.irradiance_factor
    θ = IEEE738Equations.solar_incidence_angle(; solar_altitude = altitude,
                                               solar_azimuth = azimuth,
                                               line_azimuth = span.azimuth)
    return IEEE738Equations.solar_heat_gain(; absorptivity = span.conductor.absorptivity,
                                            heat_intensity = Qse, incidence_angle = θ,
                                            diameter = span.conductor.diameter)
end

"""
    conductor_resistance(::IEEE738, conductor, temperature)

IEEE 738 Eq. (33) with the interpolation points §4.4.6 requires: 25 °C and 75 °C for
temperatures up to 100 °C, 25 °C and 200 °C above. Throws if `conductor` lacks a required
point. §4.4.6 allows other points when the conductor manufacturer directs; for that, call
`ConductorRating.IEEE738Equations.interpolated_resistance` directly.
"""
function conductor_resistance(::IEEE738, conductor, temperature)
    Tavg = ustrip(u"°C", temperature)
    low_temperature = 25u"°C"
    high_temperature = Tavg <= 100 ? 75u"°C" : 200u"°C"
    return IEEE738Equations.interpolated_resistance(;
        temperature,
        low_temperature,
        low_resistance = resistance_at(conductor, low_temperature, temperature),
        high_temperature,
        high_resistance = resistance_at(conductor, high_temperature, temperature),
    )
end

# The conductor's tabulated resistance at `point`, or an error naming what is missing.
function resistance_at(conductor, point, temperature)
    for (T, R) in conductor.resistance
        isapprox(ustrip(u"°C", T), ustrip(u"°C", point); atol = 1e-9) && return R
    end
    throw(ArgumentError(
        "resistance at $temperature needs the conductor's resistance at $point " *
        "(IEEE 738-2023 §4.4.6); add `$point => R` to `resistance`"))
end

"""
    heat_balance(method::IEEE738, span, weather, time, conductor_temperature)

IEEE 738 heat balance terms, `(; convective_heat_loss, radiated_heat_loss,
solar_heat_gain, resistance)`, of §4.4.1, Eq. (1):

```math
q_c + q_r = q_s + I^2 R(T_{avg})
```
"""
function heat_balance(method::IEEE738, span, weather, time, conductor_temperature)
    conductor = span.conductor
    wind_angle = wind_conductor_angle(; wind_direction = weather.wind_direction,
                                      line_azimuth = span.azimuth)
    return (
        convective_heat_loss = IEEE738Equations.convective_heat_loss(;
            diameter = conductor.diameter,
            surface_temperature = conductor_temperature,
            air_temperature = weather.air_temperature,
            wind_speed = weather.wind_speed,
            wind_angle,
            elevation = span.elevation,
        ),
        radiated_heat_loss = IEEE738Equations.radiated_heat_loss(;
            diameter = conductor.diameter,
            emissivity = conductor.emissivity,
            surface_temperature = conductor_temperature,
            air_temperature = weather.air_temperature,
        ),
        solar_heat_gain = solar_heat_gain(method, span, time),
        resistance = conductor_resistance(method, conductor, conductor_temperature),
    )
end

"""
    steady_state_rating(method::IEEE738, span, weather, time, maximum_temperature)

IEEE 738 steady-state thermal rating (§4.1.1), from §4.4.1, Eq. (2):

```math
I = \\sqrt{\\frac{q_c + q_r - q_s}{R(T_{avg})}}
```

Throws if solar heating exceeds cooling at that temperature, since no current satisfies
Eq. (1).
"""
function steady_state_rating(method::IEEE738, span, weather, time, maximum_temperature)
    terms = heat_balance(method, span, weather, time, maximum_temperature)
    qc = terms.convective_heat_loss
    qr = terms.radiated_heat_loss
    qs = terms.solar_heat_gain
    R = terms.resistance
    if qc + qr < qs
        throw(DomainError(maximum_temperature,
            "solar heat gain exceeds convective and radiated heat loss at this " *
            "conductor temperature, so no current satisfies Eq. (1)"))
    end
    return uconvert(u"A", sqrt((qc + qr - qs) / R))
end

"""
    steady_state_temperature(method::IEEE738, span, weather, time, current)

IEEE 738 §4.1.2: the conductor temperature at which Eq. (1) balances, found by bisection.
Temperatures above 100 °C need the conductor's resistance at 200 °C (§4.4.6).
"""
function steady_state_temperature(method::IEEE738, span, weather, time, current)
    ustrip(u"A", current) >= 0 || throw(DomainError(current, "current cannot be negative"))

    # Eq. (1) rearranged to qc + qr - qs - I²R, in W/m.
    function heat_surplus(T)
        terms = heat_balance(method, span, weather, time, T * u"°C")
        q = terms.convective_heat_loss + terms.radiated_heat_loss -
            terms.solar_heat_gain - current^2 * terms.resistance
        return ustrip(u"W/m", q)
    end

    return solve_temperature(heat_surplus, weather.air_temperature)
end

"""
    transient_temperature(method::IEEE738, span, weather, time, current,
                          initial_temperature, duration; time_step = 10u"s")

IEEE 738 transient (§4.2.1) and dynamic (§4.3) conductor temperature. `duration` is split
into equal steps no longer than `time_step`, and each step adds §4.4.2, Eq. (5):

```math
ΔT_{avg} = \\frac{1}{mC_p} \\left[R(T_{avg}) \\, I^2 + q_s - q_c - q_r\\right] Δt
```

with ``q_c``, ``q_r`` and ``R(T_{avg})`` at the temperature reached by the previous step.
§4.2.1 requires time steps of 10 s or less, so a longer `time_step` throws.

Needs the conductor's `heat_capacity` (§4.4.7). Steel core and aluminum strands are taken
to be at one temperature, which §4.4.7 states for durations of 5 min to 30 min.

**Not covered by IEEE 738: a conductor colder than the air.** Eq. (7) raises
``T_s - T_a`` to the power 1.25, which has no real value when the conductor is colder
than the air. This can happen in a time series when a lightly loaded line sits near air
temperature and the air warms faster than the conductor. It doesn't matter for ratings,
since a conductor near air temperature is far from its thermal limit. So when the
conductor is colder than the air at the start of a step, it is raised to the air
temperature. The calculation keeps running, and there's no option to turn on. The result
can run slightly warm, because the conductor follows the warming air instead of lagging
behind it.
"""
function transient_temperature(method::IEEE738, span, weather, time, current,
                               initial_temperature, duration; time_step = 10u"s")
    mCp = span.conductor.heat_capacity
    if mCp === nothing
        throw(ArgumentError(
            "transient temperatures need the conductor's `heat_capacity` " *
            "(IEEE 738-2023 §4.4.7, Eq. 34); give it to `Conductor`"))
    end
    ustrip(u"A", current) >= 0 || throw(DomainError(current, "current cannot be negative"))
    n, Δt = equal_time_steps(duration, time_step)

    # A plain °C number, because Unitful returns kelvin for °C plus a temperature change.
    Tavg = float(ustrip(u"°C", initial_temperature))
    Ta = ustrip(u"°C", weather.air_temperature)
    for _ in 1:n
        # IEEE 738 does not cover Ts < Ta; see the docstring.
        Tavg = max(Tavg, Ta)
        terms = heat_balance(method, span, weather, time, Tavg * u"°C")
        ΔTavg = IEEE738Equations.temperature_change(;
            heat_capacity = mCp,
            resistance = terms.resistance,
            current,
            solar_heat_gain = terms.solar_heat_gain,
            convective_heat_loss = terms.convective_heat_loss,
            radiated_heat_loss = terms.radiated_heat_loss,
            time_step = Δt,
        )
        Tavg += ustrip(u"K", ΔTavg)
    end
    return Tavg * u"°C"
end

"""
    transient_rating(method::IEEE738, span, weather, time, maximum_temperature,
                     initial_temperature, duration; time_step = 10u"s")

IEEE 738 transient thermal rating (§4.2.2): [`transient_temperature`](@ref) is repeated
for currents found by bisection until the conductor reaches `maximum_temperature` at the
end of `duration`. Like the temperatures it passes through, a maximum up to 100 °C needs
the conductor's resistance at 25 °C and 75 °C only, and one above 100 °C also needs it at
200 °C (§4.4.6, Eq. 33).

To start from steady state at a pre-load current, as the §4.6.4 example does, take
`initial_temperature` from [`steady_state_temperature`](@ref).
"""
function transient_rating(method::IEEE738, span, weather, time, maximum_temperature,
                          initial_temperature, duration; time_step = 10u"s")
    Tmax = ustrip(u"°C", maximum_temperature)
    if !(ustrip(u"°C", initial_temperature) < Tmax)
        throw(ArgumentError(
            "initial_temperature ($initial_temperature) must be below " *
            "maximum_temperature ($maximum_temperature); " *
            "the maximum temperature comes first"))
    end
    ustrip(u"s", duration) > 0 || throw(DomainError(duration, "duration must be positive"))
    n, Δt = equal_time_steps(duration, time_step)

    # With current and weather fixed, the temperature moves steadily toward its steady
    # state, so once above the maximum it stays above it, and stepping stops there. Trial
    # currents above the rating would otherwise heat the conductor past 100 °C, where
    # Eq. (33) needs R(200 °C), which a rating up to 100 °C does not.
    function excess_temperature(I)
        T = initial_temperature
        for _ in 1:n
            T = transient_temperature(method, span, weather, time, I * u"A", T, Δt;
                                      time_step = Δt)
            ustrip(u"°C", T) > Tmax && break
        end
        return ustrip(u"°C", T) - Tmax
    end

    return solve_current(excess_temperature)
end

# The number of equal steps no longer than `time_step` that make up `duration`, and their
# length.
function equal_time_steps(duration, time_step)
    d = ustrip(u"s", duration)
    h = ustrip(u"s", time_step)
    d >= 0 || throw(DomainError(duration, "duration cannot be negative"))
    if !(0 < h <= 10)
        throw(DomainError(time_step,
            "IEEE 738-2023 §4.2.1 requires a positive time step of 10 s or less"))
    end
    # Rounding first keeps e.g. 0.1 h in 10 s steps at 36 steps, not 37.
    n = ceil(Int, round(d / h; sigdigits = 12))
    return n, d / max(n, 1) * u"s"
end
