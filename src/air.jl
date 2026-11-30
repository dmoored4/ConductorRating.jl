# Air properties at the boundary-layer film temperature, IEEE 738-2023 §4.4.3.4–4.4.3.7.

"""
    film_temperature(; surface_temperature, air_temperature)

Mean film temperature of the conductor boundary layer, ``T_{film}``.

IEEE 738-2023 §4.4.3.4, Eq. (12):

```math
T_{film} = \\frac{T_s + T_a}{2}
```

Returns °C.
"""
function film_temperature(; surface_temperature, air_temperature)
    Ts = ustrip(u"°C", surface_temperature)
    Ta = ustrip(u"°C", air_temperature)
    return (Ts + Ta) / 2 * u"°C"
end

"""
    air_viscosity(film_temperature)

Dynamic viscosity of air, ``μ_f``.

IEEE 738-2023 §4.4.3.5, Eq. (13):

```math
μ_f = \\frac{1.458 \\times 10^{-6} \\, (T_{film} + 273)^{1.5}}{T_{film} + 383.4}
```

The ``T_{film} + 273`` term converts to kelvin; it is done with Unitful (273.15). The
constant 383.4 is kept as printed.

Returns kg/(m⋅s).
"""
function air_viscosity(film_temperature)
    Tfilm = ustrip(u"°C", film_temperature)
    Tfilm_kelvin = ustrip(u"K", film_temperature)
    return 1.458e-6 * Tfilm_kelvin^1.5 / (Tfilm + 383.4) * u"kg/(m*s)"
end

"""
    air_density(; elevation, film_temperature)

Density of air, ``ρ_f``.

IEEE 738-2023 §4.4.3.6, Eq. (15):

```math
ρ_f = \\frac{1.293 - 1.525 \\times 10^{-4} H_e + 6.379 \\times 10^{-9} H_e^2}{1 + 0.00367 \\, T_{film}}
```

Returns kg/m³.
"""
function air_density(; elevation, film_temperature)
    He = ustrip(u"m", elevation)
    Tfilm = ustrip(u"°C", film_temperature)
    return (1.293 - 1.525e-4 * He + 6.379e-9 * He^2) / (1 + 0.00367 * Tfilm) * u"kg/m^3"
end

"""
    air_thermal_conductivity(film_temperature)

Thermal conductivity of air, ``k_f``.

IEEE 738-2023 §4.4.3.7, Eq. (17):

```math
k_f = 2.424 \\times 10^{-2} + 7.477 \\times 10^{-5} \\, T_{film} - 4.407 \\times 10^{-9} \\, T_{film}^2
```

Returns W/(m⋅K).
"""
function air_thermal_conductivity(film_temperature)
    Tfilm = ustrip(u"°C", film_temperature)
    return (2.424e-2 + 7.477e-5 * Tfilm - 4.407e-9 * Tfilm^2) * u"W/(m*K)"
end
