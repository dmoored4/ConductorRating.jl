# Conductor electrical resistance, IEEE 738-2023 §4.4.6.

"""
    interpolated_resistance(; temperature, low_temperature, low_resistance,
                            high_temperature, high_resistance)

Resistance per unit length at `temperature` by linear interpolation, ``R(T_{avg})``.

IEEE 738-2023 §4.4.6, Eq. (33):

```math
R(T_{avg}) = \\frac{R(T_{high}) - R(T_{low})}{T_{high} - T_{low}} (T_{avg} - T_{low}) + R(T_{low})
```

Returns Ω/m.
"""
function interpolated_resistance(; temperature, low_temperature, low_resistance,
                                 high_temperature, high_resistance)
    Tavg = ustrip(u"°C", temperature)
    Tlow = ustrip(u"°C", low_temperature)
    Thigh = ustrip(u"°C", high_temperature)
    Rlow = ustrip(u"Ω/m", low_resistance)
    Rhigh = ustrip(u"Ω/m", high_resistance)
    Thigh > Tlow || throw(ArgumentError("`high_temperature` must be above `low_temperature`"))
    R = (Rhigh - Rlow) / (Thigh - Tlow) * (Tavg - Tlow) + Rlow
    if R <= 0
        throw(DomainError(temperature,
            "interpolated resistance is not positive; check the resistance points"))
    end
    return R * u"Ω/m"
end

"""
    conductor_resistance(conductor, temperature)

Resistance per unit length of `conductor` at `temperature`, by Eq. (33) with the
interpolation points §4.4.6 requires: 25 °C and 75 °C for temperatures up to 100 °C,
25 °C and 200 °C above. Throws if `conductor` lacks a required point.

§4.4.6 allows other points when the conductor manufacturer directs; for that, call
`IEEE738.interpolated_resistance` directly.

Returns Ω/m.
"""
function conductor_resistance(conductor, temperature)
    Tavg = ustrip(u"°C", temperature)
    low_temperature = 25u"°C"
    high_temperature = Tavg <= 100 ? 75u"°C" : 200u"°C"
    return interpolated_resistance(;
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
