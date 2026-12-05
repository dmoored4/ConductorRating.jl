# Validation

Results for the IEEE 738-2023 §4.6.1 worked example (steady-state thermal rating of Drake
ACSR at 100 °C), recomputed every time these docs are built. The test suite checks the
IEEE 738 method against the printed values; the SolarPosition.jl column is shown for
comparison only.

Inputs: 795 kcmil 26/7 Drake ACSR, D₀ = 28.14 mm, ε = α = 0.8, R(25 °C) =
7.283×10⁻⁵ Ω/m, R(75 °C) = 8.688×10⁻⁵ Ω/m; air 40 °C; wind 0.61 m/s perpendicular to
the line; line running East-West at sea level; clear atmosphere; latitude 30° N, June 10
(N = 161), 11:00 solar time.

```@setup validation
using ConductorRating, Unitful, SolarPosition, Dates, Markdown
const E = ConductorRating.IEEE738Equations

drake = Conductor(
    diameter = 28.14u"mm",
    emissivity = 0.8,
    absorptivity = 0.8,
    resistance = (25u"°C" => 7.283e-5u"Ω/m", 75u"°C" => 8.688e-5u"Ω/m"),
)
span = Span(conductor = drake, azimuth = 90u"°", latitude = 30u"°", longitude = 0u"°",
            elevation = 0u"m")
weather = Weather(air_temperature = 40u"°C", wind_speed = 0.61u"m/s", wind_direction = 0u"°")
solar_time = SolarTime(day_of_year = 161, solar_time = 11u"hr")
utc_time = UTCTime(DateTime(2023, 6, 10, 11))

Ts, Ta, D0 = 100u"°C", 40u"°C", 28.14u"mm"

# Air properties and convection, §4.6.1.2–4.6.1.3
Tfilm = E.film_temperature(surface_temperature = Ts, air_temperature = Ta)
ρf = E.air_density(elevation = 0u"m", film_temperature = Tfilm)
μf = E.air_viscosity(Tfilm)
kf = E.air_thermal_conductivity(Tfilm)
NRe = E.reynolds_number(diameter = D0, air_density = ρf, wind_speed = 0.61u"m/s",
                        air_viscosity = μf)
qcn = E.natural_convection(air_density = ρf, diameter = D0, surface_temperature = Ts,
                           air_temperature = Ta)
forced = (wind_direction_factor = 1, reynolds_number = NRe, air_thermal_conductivity = kf,
          surface_temperature = Ts, air_temperature = Ta)
qc1 = E.forced_convection_low_reynolds(; forced...)
qc2 = E.forced_convection_high_reynolds(; forced...)

# Radiation, §4.6.1.4
qr = E.radiated_heat_loss(diameter = D0, emissivity = 0.8, surface_temperature = Ts,
                          air_temperature = Ta)

# Solar, §4.6.1.5: IEEE 738 steps that have no counterpart in SolarPosition.jl
δ = E.solar_declination(161)
ω = E.hour_angle(11u"hr")
χ = E.solar_azimuth_variable(latitude = 30u"°", declination = δ, hour_angle = ω)

# Solar, the same steps after the sun position for each time input
function solar_terms(when)
    (; altitude, azimuth) = sun_position(IEEE738(), span, when)
    Qs = E.solar_heat_intensity(altitude; atmosphere = :clear)
    θ = E.solar_incidence_angle(solar_altitude = altitude, solar_azimuth = azimuth,
                                line_azimuth = 90u"°")
    qs = E.solar_heat_gain(absorptivity = 0.8, heat_intensity = Qs, incidence_angle = θ,
                           diameter = D0)
    return (; altitude, azimuth, Qs, θ, qs)
end
ieee = solar_terms(solar_time)
sp = solar_terms(utc_time)

# Resistance and rating, §4.6.1.6–4.6.1.7
R = conductor_resistance(IEEE738(), drake, 100u"°C")
I_ieee = steady_state_rating(IEEE738(), span, weather, solar_time, 100u"°C")
I_sp = steady_state_rating(IEEE738(), span, weather, utc_time, 100u"°C")

value(x, u) = string(round(ustrip(u, x); sigdigits = 5))
value(x::Real) = string(round(x; sigdigits = 5))
same = "*same*"
none = "—"

rows = [
    # quantity, equation, unit, printed in §4.6.1, IEEE 738 method, SolarPosition.jl
    ("Air density ρf", "15", "kg/m³", "1.029", value(ρf, u"kg/m^3"), same),
    ("Air viscosity μf", "13", "kg/(m⋅s)", "2.043e-5", value(μf, u"kg/(m*s)"), same),
    ("Air conductivity kf", "17", "W/(m⋅°C)", "0.02945", value(kf, u"W/(m*K)"), same),
    ("Reynolds number NRe", "11", "–", "865", value(NRe), same),
    ("Natural convection qcn", "7", "W/m", "42.42", value(qcn, u"W/m"), same),
    ("Forced convection qc1", "9", "W/m", "82.10", value(qc1, u"W/m"), same),
    ("Forced convection qc2", "10", "W/m", "77.06", value(qc2, u"W/m"), same),
    ("Radiated heat loss qr", "21", "W/m", "39.11", value(qr, u"W/m"), same),
    ("Solar declination δ", "27", "°", "23.0", value(δ, u"°"), none),
    ("Solar altitude Hc", "25", "°", "74.9", value(ieee.altitude, u"°"), value(sp.altitude, u"°")),
    ("Azimuth variable χ", "29", "–", "-2.24", value(χ), none),
    ("Solar azimuth Zc", "28", "°", "114", value(ieee.azimuth, u"°"), value(sp.azimuth, u"°")),
    ("Solar intensity Qs", "30", "W/m²", "1027", value(ieee.Qs, u"W/m^2"), value(sp.Qs, u"W/m^2")),
    ("Incidence angle θ", "24", "°", "76.2", value(ieee.θ, u"°"), value(sp.θ, u"°")),
    ("Solar heat gain qs", "23", "W/m", "22.45", value(ieee.qs, u"W/m"), value(sp.qs, u"W/m")),
    ("Resistance R(100 °C)", "33", "Ω/m", "9.391e-5", value(R, u"Ω/m"), same),
    ("**Rating I**", "2", "A", "**1025**", "**" * value(I_ieee, u"A") * "**", "**" * value(I_sp, u"A") * "**"),
]

header = "| Quantity | Eq. | Unit | Printed in §4.6.1 | IEEE 738 method | SolarPosition.jl |\n" *
         "|:--|--:|:--|--:|--:|--:|\n"
table = header * join(("| " * join(row, " | ") * " |" for row in rows), "\n")
```

```@example validation
Markdown.parse(table) # hide
```

## Reading the table

- **Printed in §4.6.1** is the value as printed in the standard.
- **IEEE 738 method** uses [`SolarTime`](@ref). The tests require it to match the printed
  value to the printed precision, with two documented allowances:
  - Eqs. (13) and (21) convert °C to K with 273.15 instead of 273, which raises qr by
    about 0.1% and lowers NRe by about 0.1%.
  - The standard rounds intermediate values before reusing them; this package does not.
    For example, χ is printed as -2.24 because δ was rounded to 23.0° first.
- **SolarPosition.jl** uses [`UTCTime`](@ref) at 2023-06-10 11:00 UTC on a span at 0°
  longitude, where clock time and solar time agree to within about a minute (the
  equation of time on June 10). Only the solar rows and the rating differ from the IEEE
  738 method. *same* means the value does not depend on the sun position; — means the
  step does not exist in that method.

The full code that builds this table is in `docs/src/validation.md`.

The worked examples cover one set of conditions. A comparison with an independent
implementation (see [Related software](@ref)) over a range of conditions is planned once
CIGRE TB 601 is implemented, so that both methods are checked the same way.
