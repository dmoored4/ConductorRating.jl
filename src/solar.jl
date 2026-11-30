# Solar heat gain, IEEE 738-2023 §4.4.5.

"""
    solar_declination(day_of_year)

Solar declination, ``δ``.

IEEE 738-2023 §4.4.5.3, Eq. (27):

```math
δ = 23.45 \\sin\\left(\\frac{284 + N}{365} \\times 360°\\right)
```

`day_of_year` (``N``) is an integer, e.g. 161 for June 10.

Returns degrees.
"""
function solar_declination(day_of_year)
    N = check_day_of_year(day_of_year)
    return 23.45 * sind((284 + N) / 365 * 360) * u"°"
end

"""
    hour_angle(solar_time)

Hour angle relative to solar noon, ``ω``. 11:00 is -15° and 14:00 is +30°.

IEEE 738-2023 §4.4.5.2, Eq. (26):

```math
ω = (\\mathrm{Time} - \\mathrm{Noon}) \\times 15°
```

`solar_time` is local solar time since midnight, e.g. `11u"hr"`, not clock time.

Returns degrees.
"""
function hour_angle(solar_time)
    t = solar_hours(solar_time)
    return (t - 12) * 15 * u"°"
end

"""
    solar_altitude(; latitude, declination, hour_angle)

Solar altitude, ``H_c``, limited to a minimum of 0° at night.

IEEE 738-2023 §4.4.5.1, Eq. (25):

```math
H_c = \\arcsin\\left[\\cos(Lat) \\cos(δ) \\cos(ω) + \\sin(Lat) \\sin(δ)\\right]
```

Returns degrees.
"""
function solar_altitude(; latitude, declination, hour_angle)
    Lat = latitude_degrees(latitude)
    δ = angle_in_degrees("declination", declination)
    ω = angle_in_degrees("hour_angle", hour_angle)
    Hc = asind(cosd(Lat) * cosd(δ) * cosd(ω) + sind(Lat) * sind(δ))
    return max(Hc, 0) * u"°"
end

"""
    solar_azimuth_variable(; latitude, declination, hour_angle)

Solar azimuth variable, ``χ`` (dimensionless).

IEEE 738-2023 §4.4.5.4, Eq. (29):

```math
χ = \\frac{\\sin(ω)}{\\sin(Lat) \\cos(ω) - \\cos(Lat) \\tan(δ)}
```
"""
function solar_azimuth_variable(; latitude, declination, hour_angle)
    Lat = latitude_degrees(latitude)
    δ = angle_in_degrees("declination", declination)
    ω = angle_in_degrees("hour_angle", hour_angle)
    return sind(ω) / (sind(Lat) * cosd(ω) - cosd(Lat) * tand(δ))
end

"""
    solar_azimuth_constant(hour_angle, azimuth_variable)

Solar azimuth constant, ``C``, in degrees, from IEEE 738-2023 Table 3.

| Hour angle ``ω``   | ``C`` if ``χ ≥ 0`` | ``C`` if ``χ < 0`` |
|:-------------------|:-------------------|:-------------------|
| -180° ≤ ω < 0°     | 0°                 | 180°               |
| 0° ≤ ω < 180°      | 180°               | 360°               |
"""
function solar_azimuth_constant(hour_angle, azimuth_variable)
    ω = angle_in_degrees("hour_angle", hour_angle)
    χ = azimuth_variable
    if -180 <= ω < 0
        return χ >= 0 ? 0u"°" : 180u"°"
    elseif 0 <= ω < 180
        return χ >= 0 ? 180u"°" : 360u"°"
    end
    throw(DomainError(hour_angle, "hour angle must be in [-180°, 180°) (Table 3)"))
end

"""
    solar_azimuth(; latitude, declination, hour_angle)

Solar azimuth, ``Z_c``, clockwise from North: 0° to 180° in the morning and 180° to 360°
in the afternoon.

IEEE 738-2023 §4.4.5.4, Eq. (28), with ``χ`` from Eq. (29) and ``C`` from Table 3:

```math
Z_c = C + \\arctan(χ)
```

Returns degrees.
"""
function solar_azimuth(; latitude, declination, hour_angle)
    χ = solar_azimuth_variable(; latitude, declination, hour_angle)
    C = solar_azimuth_constant(hour_angle, χ)
    return C + atand(χ) * u"°"
end

# IEEE 738-2023 Table 4 (clear) and Table 5 (industrial), SI coefficients A through G.
const CLEAR_ATMOSPHERE =
    (-42.2391, 63.8044, -1.9220, 3.46921e-2, -3.61118e-4, 1.94318e-6, -4.07608e-9)
const INDUSTRIAL_ATMOSPHERE =
    (53.1821, 14.2110, 6.6138e-1, -3.1658e-2, 5.4654e-4, -4.3446e-6, 1.3236e-8)

function atmosphere_coefficients(atmosphere)
    atmosphere === :clear && return CLEAR_ATMOSPHERE
    atmosphere === :industrial && return INDUSTRIAL_ATMOSPHERE
    throw(ArgumentError(
        "`atmosphere` must be :clear (Table 4) or :industrial (Table 5); got $(repr(atmosphere))"))
end

"""
    solar_heat_intensity(solar_altitude; atmosphere = :clear)

Total solar and sky radiated heat intensity at sea level, ``Q_s``, limited to a minimum
of 0 at night.

IEEE 738-2023 §4.4.5.5, Eq. (30), with coefficients from Table 4 (`:clear`) or
Table 5 (`:industrial`):

```math
Q_s = A + B H_c + C H_c^2 + D H_c^3 + E H_c^4 + F H_c^5 + G H_c^6
```

Returns W/m².
"""
function solar_heat_intensity(solar_altitude; atmosphere = :clear)
    Hc = angle_in_degrees("solar_altitude", solar_altitude)
    Qs = evalpoly(Hc, atmosphere_coefficients(atmosphere))
    return max(Qs, 0) * u"W/m^2"
end

"""
    solar_elevation_factor(elevation)

Solar heat intensity elevation correction factor, ``K_{solar}`` (dimensionless).
``Q_{se} = K_{solar} Q_s`` (Eq. 31).

IEEE 738-2023 §4.4.5.6, Eq. (32), with coefficients from Table 6:

```math
K_{solar} = 1 + 1.148 \\times 10^{-4} H_e - 1.108 \\times 10^{-8} H_e^2
```
"""
function solar_elevation_factor(elevation)
    He = ustrip(u"m", elevation)
    return 1 + 1.148e-4 * He - 1.108e-8 * He^2
end

"""
    solar_incidence_angle(; solar_altitude, solar_azimuth, line_azimuth)

Effective angle of incidence of the sun's rays on the conductor, ``θ``.

IEEE 738-2023 §4.4.5, Eq. (24):

```math
θ = \\arccos\\left[\\cos(H_c) \\cos(Z_c - Z_l)\\right]
```

Returns degrees.
"""
function solar_incidence_angle(; solar_altitude, solar_azimuth, line_azimuth)
    Hc = angle_in_degrees("solar_altitude", solar_altitude)
    Zc = angle_in_degrees("solar_azimuth", solar_azimuth)
    Zl = angle_in_degrees("line_azimuth", line_azimuth)
    return acosd(cosd(Hc) * cosd(Zc - Zl)) * u"°"
end

"""
    solar_heat_gain(; absorptivity, heat_intensity, incidence_angle, diameter)

Solar heat gain per unit length, ``q_s``, limited to a minimum of 0 at night. The
projected area per unit length, ``A'``, is the conductor diameter.

IEEE 738-2023 §4.4.5, Eq. (23):

```math
q_s = α \\, Q_{se} \\sin(θ) \\, A'
```

`heat_intensity` is ``Q_{se}``, the intensity corrected for elevation (Eq. 31).

Returns W/m.
"""
function solar_heat_gain(; absorptivity, heat_intensity, incidence_angle, diameter)
    α = fraction("absorptivity", absorptivity)
    Qse = ustrip(u"W/m^2", heat_intensity)
    θ = angle_in_degrees("incidence_angle", incidence_angle)
    A′ = ustrip(u"m", diameter)
    return max(α * Qse * sind(θ) * A′, 0) * u"W/m"
end

"""
    sun_position(sun)

Solar altitude ``H_c`` and azimuth ``Z_c`` as a NamedTuple `(; altitude, azimuth)`, in
degrees.

For [`IEEE738Sun`](@ref) this follows Eqs. (25)–(29). For [`SolarPositionSun`](@ref) it
uses SolarPosition.jl and requires `using SolarPosition`. In both cases altitude is
limited to a minimum of 0° at night, as Eq. (25) specifies.
"""
function sun_position(sun::IEEE738Sun)
    δ = solar_declination(sun.day_of_year)
    ω = hour_angle(sun.solar_time)
    return (
        altitude = solar_altitude(; latitude = sun.latitude, declination = δ, hour_angle = ω),
        azimuth = solar_azimuth(; latitude = sun.latitude, declination = δ, hour_angle = ω),
    )
end

function sun_position(sun::SolarPositionSun)
    if isempty(methods(solarposition_altitude_azimuth))
        throw(ArgumentError("SolarPositionSun requires SolarPosition.jl: run `using SolarPosition`"))
    end
    return solarposition_altitude_azimuth(sun)
end

"""
    solarposition_altitude_azimuth(sun::SolarPositionSun)

Defined by the SolarPosition.jl package extension.
"""
function solarposition_altitude_azimuth end
