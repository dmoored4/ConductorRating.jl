# Elevation

IEEE 738 uses the conductor's elevation above sea level, ``H_e``, in two places: air
density (Eq. 15), which sets convective cooling, and the solar elevation correction
(Eq. 32). At higher elevation the air is less dense and cools the conductor less, and
solar intensity is higher. Both lower the rating, so an elevation that is too low
overstates it.

The standard asks for the highest elevation along the line (§4.4.3.6, §4.4.5.6). This
package applies that rule per span: give each [`Span`](@ref) the highest ground elevation
along it, rate each span, and take the minimum over a branch. Spans at different
elevations, with different weather, can each be the limiting one.

## Lines without elevation data

Line data such as OpenStreetMap line strings is usually 2D. A span without an `elevation`
uses 500 m, a mid-range value, and prints a warning once per session.

The resulting error depends on the span's actual elevation. The table gives it for Drake
ACSR at 100 °C, wind perpendicular to the span, latitude 39° N on July 19, computed when
these docs are built. Positive values mean the default overstates the rating.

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

The default understates ratings by 1–2% near sea level and overstates them by 4–8% at
2500 m. Wind has a larger effect: in the same conditions, 5 m/s instead of 0.61 m/s
raises the rating by about 70%. An elevation error, however, is a bias that applies to
every hour of a study, so it should be corrected where possible.

## Giving a better value

- A rough value is enough: 100 m of error moves the rating by about 0.4%.
- Look it up from the span's coordinates with [`GMTED2010`](@ref) (below), or use the
  highest ground elevation along the span from a topographic map, a GIS tool with a
  digital elevation model, or a mapping service. The conductor's height above ground
  (tens of metres) can be ignored.
- [`spans_from_points`](@ref) takes one `elevation` for every span, a vector with one
  value per span, or a terrain map.

## Looking elevation up from terrain data

[`GMTED2010`](@ref) gives ground elevation from the U.S. Geological Survey's Global
Multi-resolution Terrain Elevation Data 2010, on a 2-arc-minute grid. It is not part of
IEEE 738, which takes the elevation as an input, so it is used only when you pass it:

```julia
terrain = GMTED2010(statistic = :median)
spans = spans_from_points(conductor = drake, points = points, elevation = terrain)
```

- **Statistics.** Each 2′ cell holds one value of the ground elevation within it:
  `:min`, `:mean`, `:median` or `:max`. There is no default. `:min` and `:max` bracket
  the ground elevation, so ratings with each bound the effect of elevation: `:min`
  gives the highest rating and `:max` the lowest.
- **Highest along the span.** A span given by its endpoints gets the highest value among
  the cells it passes through, following the standard's rule (§4.4.3.6, §4.4.5.6); most
  spans lie in one or two cells. A span given by `azimuth` needs `longitude` and gets
  its cell's value.
- **Resolution.** A cell is 3.7 km north–south and 3.7 km × cos(latitude) east–west,
  e.g. 3.7 × 2.8 km at 40°. In flat terrain the statistics agree to within metres; in
  mountains they can differ by hundreds of metres.
- **Coverage.** 56° S to 84° N; give the elevation directly outside it. The sea is 0 m,
  so a cell on a coast mixes land and sea, which lowers its minimum, mean and median.
  GMTED2010's median and maximum products leave out Greenland, so `:min`, `:median` and
  `:max` throw there; `:mean` covers it.
- **Agreement between statistics.** The four USGS products were processed separately
  and disagree in places, mostly on coasts where the minimum product has land and the
  others sea (northern Canada, British Columbia and Alaska, Nova Scotia, and islands
  such as Molokai). So that `:min` and `:max` bound the others everywhere, they take
  the lowest and highest value in any of the four products. Compared with the minimum
  and maximum products alone, this raises `:max` in 14,459 cells (by more than 50 m in
  1,953, at most 628 m) and lowers `:min` in 8,151 (by more than 50 m in 419, at most
  374 m), out of 13.4 million land cells. Which product is right in those cells is not
  known.
- **Download.** Each statistic is downloaded the first time it is used, about 19 MB
  (91 MB unpacked), into the Julia depot, and works offline from then on. Each file
  covers the whole world, so downloading it reveals nothing about where your lines are.
- **Source.** Danielson, J.J., and Gesch, D.B., 2011, *Global multi-resolution terrain
  elevation data 2010 (GMTED2010)*, U.S. Geological Survey Open-File Report 2011-1073;
  public domain. Each 2′ cell combines the 16 30″ cells in it: the lowest value in any
  of the four products, the mean of the means, the median of the medians, or the
  highest value in any of the four products. The grids are built by
  `data/elevation/build.jl` in the repository.
