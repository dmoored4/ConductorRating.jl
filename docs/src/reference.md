# Reference

Exported names first; the rest are public but not exported, so call them with their
module prefix.

```@docs
ConductorRating
```

## Methods

```@docs
RatingMethod
IEEE738
```

## Inputs

```@docs
Conductor
Stranding
TransPowrAAC
TransPowrAAAC
TransPowrACAR
TransPowrACSR
TransPowrACCC
listed_conductors
Conductor(::TransPowrAAC)
Conductor(::TransPowrAAAC)
Conductor(::TransPowrACAR)
Conductor(::TransPowrACSR)
Conductor(::TransPowrACCC)
Span
spans_from_points
GMTED2010
Weather
SolarTime
UTCTime
```

## Main functions

Every method implements these.

```@docs
steady_state_rating
steady_state_temperature
transient_temperature
transient_rating
heat_balance
conductor_resistance
sun_position
ConductorRating.solar_heat_gain
```

## Cross-sections

```@docs
crosssection
crosssection!
ConductorRating.strands
```

## Span geometry

```@docs
ConductorRating.span_azimuth
ConductorRating.span_midpoint
ConductorRating.highest_elevation
ConductorRating.wind_conductor_angle
```

## IEEE 738 equations

```@docs
ConductorRating.IEEE738Equations
```

### Convective heat loss (§4.4.3)

```@docs
ConductorRating.IEEE738Equations.convective_heat_loss
ConductorRating.IEEE738Equations.natural_convection
ConductorRating.IEEE738Equations.forced_convection_low_reynolds
ConductorRating.IEEE738Equations.forced_convection_high_reynolds
ConductorRating.IEEE738Equations.reynolds_number
ConductorRating.IEEE738Equations.wind_direction_factor
```

### Air properties (§4.4.3.4–4.4.3.7)

```@docs
ConductorRating.IEEE738Equations.film_temperature
ConductorRating.IEEE738Equations.air_viscosity
ConductorRating.IEEE738Equations.air_density
ConductorRating.IEEE738Equations.air_thermal_conductivity
```

### Radiated heat loss (§4.4.4)

```@docs
ConductorRating.IEEE738Equations.radiated_heat_loss
```

### Solar heat gain (§4.4.5)

```@docs
ConductorRating.IEEE738Equations.solar_heat_gain
ConductorRating.IEEE738Equations.solar_incidence_angle
ConductorRating.IEEE738Equations.solar_altitude
ConductorRating.IEEE738Equations.hour_angle
ConductorRating.IEEE738Equations.solar_declination
ConductorRating.IEEE738Equations.solar_azimuth
ConductorRating.IEEE738Equations.solar_azimuth_variable
ConductorRating.IEEE738Equations.solar_azimuth_constant
ConductorRating.IEEE738Equations.solar_heat_intensity
ConductorRating.IEEE738Equations.solar_elevation_factor
```

### Conductor resistance (§4.4.6)

```@docs
ConductorRating.IEEE738Equations.interpolated_resistance
```

### Non-steady-state heat balance (§4.4.2) and heat capacity (§4.4.7)

```@docs
ConductorRating.IEEE738Equations.temperature_change
ConductorRating.IEEE738Equations.temperature_rate
ConductorRating.IEEE738Equations.heat_capacity
```
