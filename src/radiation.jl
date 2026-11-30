# Radiated heat loss, IEEE 738-2023 §4.4.4.

"""
    radiated_heat_loss(; diameter, emissivity, surface_temperature, air_temperature)

Radiated heat loss per unit length, ``q_r``.

IEEE 738-2023 §4.4.4, Eq. (21):

```math
q_r = 17.8 \\, D_0 \\, ε \\left[\\left(\\frac{T_s + 273}{100}\\right)^4 - \\left(\\frac{T_a + 273}{100}\\right)^4\\right]
```

The ``+ 273`` terms convert to kelvin; this is done with Unitful (273.15), so results
differ from the printed examples by about 0.1%.

Returns W/m.
"""
function radiated_heat_loss(; diameter, emissivity, surface_temperature, air_temperature)
    D0 = ustrip(u"m", diameter)
    ε = fraction("emissivity", emissivity)
    Ts =ustrip(u"K", surface_temperature)
    Ta = ustrip(u"K", air_temperature)
    return 17.8 * D0 * ε * ((Ts / 100)^4 - (Ta / 100)^4) * u"W/m"
end
