# Conductor electrical resistance, IEEE 738-2023 §4.4.6.

"""
    interpolated_resistance(; temperature, low_temperature, low_resistance,
                            high_temperature, high_resistance)

Resistance per unit length at `temperature` by linear interpolation, ``R(T_{avg})``.

IEEE 738-2023 §4.4.6, Eq. (33):

```math
R(T_{avg}) = \\frac{R(T_{high}) - R(T_{low})}{T_{high} - T_{low}} (T_{avg} - T_{low}) + R(T_{low})
```

Throws if the result is not positive, which points to wrong resistance data.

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
