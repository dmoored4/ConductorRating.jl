# Reference

Organized by section of IEEE 738-2023. Exported names are listed first in each section;
the rest are public but not exported, so call them as `IEEE738.name`.

```@docs
IEEE738
```

## Inputs

```@docs
Conductor
OverheadLine
Weather
IEEE738Sun
SolarPositionSun
IEEE738.AbstractSun
```

## Steady state (§4.1, §4.4.1)

```@docs
steady_state_rating
steady_state_temperature
heat_balance
```

## Convective heat loss (§4.4.3)

```@docs
IEEE738.convective_heat_loss
IEEE738.natural_convection
IEEE738.forced_convection_low_reynolds
IEEE738.forced_convection_high_reynolds
IEEE738.reynolds_number
IEEE738.wind_direction_factor
wind_conductor_angle
```

### Air properties (§4.4.3.4–4.4.3.7)

```@docs
IEEE738.film_temperature
IEEE738.air_viscosity
IEEE738.air_density
IEEE738.air_thermal_conductivity
```

## Radiated heat loss (§4.4.4)

```@docs
IEEE738.radiated_heat_loss
```

## Solar heat gain (§4.4.5)

```@docs
sun_position
IEEE738.solar_heat_gain
IEEE738.solar_incidence_angle
IEEE738.solar_altitude
IEEE738.hour_angle
IEEE738.solar_declination
IEEE738.solar_azimuth
IEEE738.solar_azimuth_variable
IEEE738.solar_azimuth_constant
IEEE738.solar_heat_intensity
IEEE738.solar_elevation_factor
```

## Conductor resistance (§4.4.6)

```@docs
conductor_resistance
IEEE738.interpolated_resistance
```
