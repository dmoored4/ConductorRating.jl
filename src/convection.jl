# Convective heat loss, IEEE 738-2023 §4.4.3.

"""
    reynolds_number(; diameter, air_density, wind_speed, air_viscosity)

Reynolds number, ``N_{Re}`` (dimensionless).

IEEE 738-2023 §4.4.3.3, Eq. (11):

```math
N_{Re} = \\frac{D_0 \\, ρ_f \\, V_w}{μ_f}
```
"""
function reynolds_number(; diameter, air_density, wind_speed, air_viscosity)
    D0 = ustrip(u"m", diameter)
    ρf = ustrip(u"kg/m^3", air_density)
    Vw = ustrip(u"m/s", wind_speed)
    μf = ustrip(u"kg/(m*s)", air_viscosity)
    return D0 * ρf * Vw / μf
end

"""
    wind_direction_factor(wind_angle)

Wind direction factor, ``K_{angle}`` (dimensionless). It is 1 for wind perpendicular to
the conductor.

IEEE 738-2023 §4.4.3.8, Eq. (19):

```math
K_{angle} = 1.194 - \\cos ϕ + 0.194 \\cos 2ϕ + 0.368 \\sin 2ϕ
```

`wind_angle` (``ϕ``) is the angle between the wind and the conductor axis, from 0° to
90°.
"""
function wind_direction_factor(wind_angle)
    ϕ = wind_angle_degrees(wind_angle)
    return 1.194 - cosd(ϕ) + 0.194 * cosd(2ϕ) + 0.368 * sind(2ϕ)
end

"""
    wind_conductor_angle(; wind_direction, line_azimuth)

Angle between the wind and the conductor axis, from 0° to 90°, as
[`Weather`](@ref) and Eq. (19) require.

Both angles are measured clockwise from North. The wind direction may be the direction
the wind blows from or towards; the result is the same.
"""
function wind_conductor_angle(; wind_direction, line_azimuth)
    wind = angle_in_degrees("wind_direction", wind_direction)
    line = angle_in_degrees("line_azimuth", line_azimuth)
    difference = mod(wind - line, 180)
    return min(difference, 180 - difference) * u"°"
end

"""
    natural_convection(; air_density, diameter, surface_temperature, air_temperature)

Natural convection heat loss per unit length, ``q_{cn}``.

IEEE 738-2023 §4.4.3.1, Eq. (7):

```math
q_{cn} = 3.645 \\, ρ_f^{0.5} \\, D_0^{0.75} \\, (T_s - T_a)^{1.25}
```

Returns W/m.
"""
function natural_convection(; air_density, diameter, surface_temperature, air_temperature)
    ρf = ustrip(u"kg/m^3", air_density)
    D0 = ustrip(u"m", diameter)
    ΔT = temperature_rise(surface_temperature, air_temperature)
    return 3.645 * ρf^0.5 * D0^0.75 * ΔT^1.25 * u"W/m"
end

"""
    forced_convection_low_reynolds(; wind_direction_factor, reynolds_number,
                                   air_thermal_conductivity, surface_temperature,
                                   air_temperature)

Forced convection heat loss per unit length, ``q_{c1}``. This fit is correct at low wind
speeds and underestimates at high ones (§4.4.3.2).

IEEE 738-2023 §4.4.3.2, Eq. (9):

```math
q_{c1} = K_{angle} \\left[1.01 + 1.35 \\, N_{Re}^{0.52}\\right] k_f \\, (T_s - T_a)
```

Returns W/m.
"""
function forced_convection_low_reynolds(; wind_direction_factor, reynolds_number,
                                        air_thermal_conductivity, surface_temperature,
                                        air_temperature)
    Kangle = ustrip(NoUnits, wind_direction_factor)
    NRe = ustrip(NoUnits, reynolds_number)
    kf = ustrip(u"W/(m*K)", air_thermal_conductivity)
    ΔT = temperature_rise(surface_temperature, air_temperature)
    return Kangle * (1.01 + 1.35 * NRe^0.52) * kf * ΔT * u"W/m"
end

"""
    forced_convection_high_reynolds(; wind_direction_factor, reynolds_number,
                                    air_thermal_conductivity, surface_temperature,
                                    air_temperature)

Forced convection heat loss per unit length, ``q_{c2}``. This fit is correct at high wind
speeds and underestimates at low ones (§4.4.3.2).

IEEE 738-2023 §4.4.3.2, Eq. (10):

```math
q_{c2} = K_{angle} \\, 0.754 \\, N_{Re}^{0.6} \\, k_f \\, (T_s - T_a)
```

Returns W/m.
"""
function forced_convection_high_reynolds(; wind_direction_factor, reynolds_number,
                                         air_thermal_conductivity, surface_temperature,
                                         air_temperature)
    Kangle = ustrip(NoUnits, wind_direction_factor)
    NRe = ustrip(NoUnits, reynolds_number)
    kf = ustrip(u"W/(m*K)", air_thermal_conductivity)
    ΔT = temperature_rise(surface_temperature, air_temperature)
    return Kangle * 0.754 * NRe^0.6 * kf * ΔT * u"W/m"
end

"""
    convective_heat_loss(; diameter, surface_temperature, air_temperature, wind_speed,
                         wind_angle, elevation)

Convective heat loss per unit length, ``q_c``: the largest of natural convection and the
two forced convection fits. With zero wind only natural convection is used (§4.4.3).

IEEE 738-2023 §4.4.3, Eq. (6):

```math
q_c = \\max(q_{cn}, q_{c1}, q_{c2})
```

Air properties are evaluated at the film temperature, Eqs. (12)–(17).

Returns W/m.
"""
function convective_heat_loss(; diameter, surface_temperature, air_temperature, wind_speed,
                              wind_angle, elevation)
    Tfilm = film_temperature(; surface_temperature, air_temperature)
    ρf = air_density(; elevation, film_temperature = Tfilm)

    qcn = natural_convection(; air_density = ρf, diameter, surface_temperature,
                             air_temperature)

    Vw = ustrip(u"m/s", wind_speed)
    Vw >= 0 || throw(DomainError(wind_speed, "wind speed cannot be negative"))
    iszero(Vw) && return qcn

    Kangle = wind_direction_factor(wind_angle)
    kf = air_thermal_conductivity(Tfilm)
    NRe = reynolds_number(; diameter, air_density = ρf, wind_speed,
                          air_viscosity = air_viscosity(Tfilm))
    qc1 = forced_convection_low_reynolds(; wind_direction_factor = Kangle,
                                         reynolds_number = NRe, air_thermal_conductivity = kf,
                                         surface_temperature, air_temperature)
    qc2 = forced_convection_high_reynolds(; wind_direction_factor = Kangle,
                                          reynolds_number = NRe, air_thermal_conductivity = kf,
                                          surface_temperature, air_temperature)
    return max(qcn, qc1, qc2)
end
