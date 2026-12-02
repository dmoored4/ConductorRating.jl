# Non-steady-state heat balance, IEEE 738-2023 §4.4.2, and conductor heat capacity, §4.4.7.

"""
    temperature_rate(; heat_capacity, resistance, current, solar_heat_gain,
                     convective_heat_loss, radiated_heat_loss)

Rate of change of the average conductor temperature, ``dT_{avg}/dt``.

IEEE 738-2023 §4.4.2, Eq. (4):

```math
\\frac{dT_{avg}}{dt} = \\frac{1}{mC_p} \\left[R(T_{avg}) \\, I^2 + q_s - q_c - q_r\\right]
```

`heat_capacity` is ``mC_p`` per unit length (J/(m⋅K)), `resistance` is ``R(T_{avg})``
(Ω/m), and the heat terms are per unit length (W/m).

Returns K/s.
"""
function temperature_rate(; heat_capacity, resistance, current, solar_heat_gain,
                          convective_heat_loss, radiated_heat_loss)
    mCp = ustrip(u"J/(m*K)", heat_capacity)
    R = ustrip(u"Ω/m", resistance)
    I = ustrip(u"A", current)
    qs = ustrip(u"W/m", solar_heat_gain)
    qc = ustrip(u"W/m", convective_heat_loss)
    qr = ustrip(u"W/m", radiated_heat_loss)
    return 1 / mCp * (R * I^2 + qs - qc - qr) * u"K/s"
end

"""
    temperature_change(; heat_capacity, resistance, current, solar_heat_gain,
                       convective_heat_loss, radiated_heat_loss, time_step)

Change in the average conductor temperature over one time step, ``ΔT_{avg}``, with every
term held at its value at the start of the step.

IEEE 738-2023 §4.4.2, Eq. (5):

```math
ΔT_{avg} = \\frac{1}{mC_p} \\left[R(T_{avg}) \\, I^2 + q_s - q_c - q_r\\right] Δt
```

Units as for [`temperature_rate`](@ref); `time_step` is ``Δt``. §4.2.1 requires time
steps of 10 s or less, which [`ConductorRating.transient_temperature`](@ref) enforces;
this function does not, so that it can reproduce the 60 s step of the §4.6.5 example.

Returns K.
"""
function temperature_change(; heat_capacity, resistance, current, solar_heat_gain,
                            convective_heat_loss, radiated_heat_loss, time_step)
    mCp = ustrip(u"J/(m*K)", heat_capacity)
    R = ustrip(u"Ω/m", resistance)
    I = ustrip(u"A", current)
    qs = ustrip(u"W/m", solar_heat_gain)
    qc = ustrip(u"W/m", convective_heat_loss)
    qr = ustrip(u"W/m", radiated_heat_loss)
    Δt = ustrip(u"s", time_step)
    return 1 / mCp * (R * I^2 + qs - qc - qr) * Δt * u"K"
end

"""
    heat_capacity(components)

Conductor heat capacity per unit length, ``mC_p``: for each material of the conductor,
its mass per unit length times its specific heat, summed. `components` are
`mass => specific_heat` pairs, e.g. one for the steel core and one for the aluminum
strands of ACSR. Table 7 of the standard lists specific heats of common conductor
materials.

IEEE 738-2023 §4.4.7, Eq. (34):

```math
mC_p = \\sum m_i \\, C_{pi}
```

Returns J/(m⋅K).
"""
function heat_capacity(components)
    if isempty(components)
        throw(ArgumentError(
            "`components` must hold at least one `mass => specific_heat` pair"))
    end
    mCp = sum(ustrip(u"kg/m", mi) * ustrip(u"J/(kg*K)", Cpi) for (mi, Cpi) in components)
    return mCp * u"J/(m*K)"
end
