# Operating, emergency and post-emergency: the conductor temperature through a
# contingency, at the weather case's entered (central) values.
#
#   before 0             the operating current; the conductor at its steady temperature
#   0 to short term      the short-term emergency rating (STE): reaches the emergency
#                        temperature at the end of the short-term duration
#   short to long term   the long-term emergency rating (LTE): from the operating state,
#                        reaches the emergency temperature at the end of the long-term
#                        duration, so it holds the conductor at or below it
#   after long term      post-emergency: back to the normal rating, cooling toward the
#                        maximum temperature
#
# Both ratings are ConductorRating's `transient_rating` (IEEE 738 §4.2.2) from the
# operating temperature. The temperature is computed twice: by IEEE 738's explicit time
# steps (`transient_temperature`, Eqs. 4 and 34), and by integrating the same heat
# balance, Eq. (4), with an adaptive ODE solver (OrdinaryDiffEq, Tsit5), for comparison.

# The heat-balance rate dT/dt (K/s) at temperature T (°C), current I (A): Eq. (4) with
# the terms of ConductorRating's `heat_balance`.
function temperature_rate(method, span, weather, time, I, T)
    Ta = ustrip(u"°C", weather.air_temperature)
    terms = heat_balance(method, span, weather, time, max(T, Ta) * u"°C")
    mCp = ustrip(u"J/(m*K)", span.conductor.heat_capacity)
    R = ustrip(u"Ω/m", terms.resistance)
    qs = ustrip(u"W/m", terms.solar_heat_gain)
    qc = ustrip(u"W/m", terms.convective_heat_loss)
    qr = ustrip(u"W/m", terms.radiated_heat_loss)
    return (qs + I^2 * R - qc - qr) / mCp
end

# One period of constant current from T0 (°C), by the ODE solver: times (s, from the
# period's start) and temperatures (°C) at `saveat`.
function ode_period(method, span, weather, time, I, T0, duration, saveat)
    f(T, _, _) = temperature_rate(method, span, weather, time, I, T)
    problem = OrdinaryDiffEq.ODEProblem(f, Float64(T0), (0.0, Float64(duration)))
    solution = OrdinaryDiffEq.solve(problem, OrdinaryDiffEq.Tsit5();
        reltol = 1e-8, abstol = 1e-8, saveat)
    return solution.t, solution.u
end

# One period by IEEE 738's steps of `Δt` (s): the temperature after each step.
function ieee_period(method, span, weather, time, I, T0, duration, Δt)
    n = max(1, round(Int, duration / Δt))
    step = duration / n
    T = Float64(T0)
    times, temperatures = [0.0], [T]
    for k in 1:n
        T = ustrip(u"°C", transient_temperature(method, span, weather, time, I * u"A",
            T * u"°C", step * u"s"; time_step = step * u"s"))
        push!(times, k * step)
        push!(temperatures, T)
    end
    return times, temperatures
end

"""
    emergency_timeline(method, span, weather, time; operating_current,
        maximum_temperature, emergency_temperature, short_term, long_term,
        post_emergency, time_step)

The ratings and the conductor temperature through a contingency (see the top of this
file). Returns the currents (A): `operating`, `normal`, `short_term`, `long_term`; the
`operating_temperature` (°C); the `periods`, each `(; name, start, stop, current)` in s;
and the temperature by IEEE 738's steps (`ieee`) and by the ODE solver (`ode`), each
`(; time, temperature)` in s and °C, with `difference`, the largest gap between them at
the ends of IEEE 738's steps (K).
"""
function emergency_timeline(method, span, weather, time; operating_current,
        maximum_temperature, emergency_temperature, short_term, long_term,
        post_emergency, time_step)
    Tmax = ustrip(u"°C", maximum_temperature)
    Temergency = ustrip(u"°C", emergency_temperature)
    Temergency > Tmax || throw(ArgumentError("the emergency temperature " *
        "($emergency_temperature) must be above the maximum temperature " *
        "($maximum_temperature)"))
    ts, tl, tp = (ustrip(u"s", x) for x in (short_term, long_term, post_emergency))
    0 < ts < tl || throw(ArgumentError("the short-term duration ($short_term) must be " *
        "positive and shorter than the long-term duration ($long_term)"))
    tp > 0 || throw(ArgumentError("the post-emergency duration must be positive"))
    Δt = ustrip(u"s", time_step)

    I0 = ustrip(u"A", operating_current)
    T0 = ustrip(u"°C", steady_state_temperature(method, span, weather, time,
        operating_current))
    T0 < Temergency || throw(ArgumentError("at its operating current the conductor is " *
        "already at $(round(T0; digits = 1)) °C, not below the emergency temperature"))
    normal = ustrip(u"A", steady_state_rating(method, span, weather, time,
        maximum_temperature))
    rating(duration) = ustrip(u"A", transient_rating(method, span, weather, time,
        emergency_temperature, T0 * u"°C", duration * u"s"; time_step))
    Iste, Ilte = rating(ts), rating(tl)

    pre = ts                       # shown before the contingency, at the operating state
    periods = [(; name = "Short-term emergency", start = 0.0, stop = ts, current = Iste),
        (; name = "Long-term emergency", start = ts, stop = tl, current = Ilte),
        (; name = "Post-emergency", start = tl, stop = tl + tp, current = normal)]
    ieee = (; time = [-pre], temperature = [T0])
    ode = (; time = [-pre], temperature = [T0])
    Ti, To = T0, T0
    difference = 0.0
    for p in periods
        duration = p.stop - p.start
        t1, T1 = ieee_period(method, span, weather, time, p.current, Ti, duration, Δt)
        t2, T2 = ode_period(method, span, weather, time, p.current, To, duration, t1)
        append!(ieee.time, p.start .+ t1); append!(ieee.temperature, T1)
        append!(ode.time, p.start .+ t2); append!(ode.temperature, T2)
        difference = max(difference, maximum(abs.(T1 .- T2)))
        Ti, To = last(T1), last(T2)
    end
    return (; operating = I0, operating_temperature = T0, normal, short_term = Iste,
        long_term = Ilte, periods, ieee, ode, difference, pre)
end
