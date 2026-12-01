# Elevation

IEEE 738 uses the conductor's elevation above sea level, ``H_e``, in two places: air
density (Eq. 15), which sets convective cooling, and the solar elevation correction
(Eq. 32). Higher up, the air is thinner and cools less, and the sun is stronger. Both
lower the rating, so assuming too low an elevation overstates it.

The standard asks for the highest elevation along the line (§4.4.3.6, §4.4.5.6). This
package applies that rule per span: give each [`Span`](@ref) the highest ground elevation
along it, rate each span, and take the minimum over a branch. Spans at different
elevations, with different weather, can each be the limiting one.

## Lines without elevation data

Line data such as OpenStreetMap line strings is usually 2D. A span without an `elevation`
uses **500 m**, a middle-of-the-road guess, and prints a warning once per session.

The error this makes depends on the span's actual elevation. Positive means the default
overstates the rating. Drake ACSR at 100 °C, wind perpendicular to the span, latitude
39° N on July 19, computed when these docs are built:

```@setup elevation
using ConductorRating, Unitful, Markdown

drake = Conductor(
    diameter = 28.14u"mm",
    emissivity = 0.8,
    absorptivity = 0.8,
    resistance = (25u"°C" => 7.283e-5u"Ω/m", 75u"°C" => 8.688e-5u"Ω/m"),
)
afternoon = SolarTime(day_of_year = 200, solar_time = 13u"hr")
night = SolarTime(day_of_year = 200, solar_time = 1u"hr")
cases = [
    ("40 °C air, 0.61 m/s wind, sun", 40u"°C", 0.61u"m/s", afternoon),
    ("40 °C air, still air, sun", 40u"°C", 0.0u"m/s", afternoon),
    ("40 °C air, 5 m/s wind, sun", 40u"°C", 5.0u"m/s", afternoon),
    ("25 °C air, 0.61 m/s wind, night", 25u"°C", 0.61u"m/s", night),
]

function rating(elevation, air_temperature, wind_speed, when)
    span = Span(conductor = drake, azimuth = 90u"°", latitude = 39u"°", elevation = elevation)
    weather = Weather(; air_temperature, wind_speed, wind_direction = 0u"°")
    return steady_state_rating(IEEE738(), span, weather, when, 100u"°C")
end

actual_elevations = [0, 1500, 2500]u"m"
percent(x) = string(x >= 0 ? "+" : "", round(100x; digits = 1), "%")

header = "| Case | " *
         join(("Actual elevation $(Int(ustrip(u"m", h))) m" for h in actual_elevations), " | ") *
         " |\n|:--|" * repeat("--:|", length(actual_elevations)) * "\n"
rows = map(cases) do (name, air_temperature, wind_speed, when)
    with_default = rating(500u"m", air_temperature, wind_speed, when)
    errors = [percent(with_default / rating(h, air_temperature, wind_speed, when) - 1)
              for h in actual_elevations]
    "| $name | " * join(errors, " | ") * " |"
end
table = header * join(rows, "\n")
```

```@example elevation
Markdown.parse(table) # hide
```

So the default understates ratings by 1–2% for spans near sea level and overstates them
by 4–8% at 2500 m. Wind matters far more: in the same conditions, 5 m/s instead of
0.61 m/s raises the rating by about 70%. But an elevation error is a bias that applies to
every hour of a study, so it is worth removing when you can.

## Giving a better value

- A rough value is enough: 100 m of error moves the rating by about 0.4%.
- Use the highest ground elevation along the span, from a topographic map, a GIS tool
  with a digital elevation model, or a mapping service. The conductor's height above
  ground (tens of metres) can be ignored.
- [`spans_from_points`](@ref) takes one `elevation` for every span, or a vector with one
  value per span.

## Why there is no automatic lookup

Estimating elevation from coordinates needs terrain data. A coarse global grid would add
tens of megabytes to the package, and an online service would send line coordinates,
which can be sensitive, to a third party. Terrain lookup may come later as an optional
extension that users load when they want it.
