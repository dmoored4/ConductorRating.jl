# Examples

## Two lines, three seasons, two elevations

Two lines on the same straight east–west route near Golden, Colorado, each rated at the
same local times on three days:

- ACSR Drake (795 kcmil 26/7), rated at 100 °C;
- AAC Arbutus (795 kcmil 37-wire), the same aluminum area with no steel core, rated at
  90 °C.

The route is then moved to central New Jersey, near sea level, and both lines are rated
again under exactly the same weather at the same local times. Each weather case meets
every span at the same angle in both places, so only the conductor and the elevation
change. The route is made up for this page and does not follow a real line.

![Steady-state ratings of Drake ACSR and Arbutus AAC in Golden, CO and central New Jersey, for a cold windy February afternoon, a hot still July afternoon and a temperate October night, with each conductor's cross-section below its ratings](assets/golden_vs_new_jersey.svg)

Filled markers are Golden and open markers are New Jersey. The rest of the page builds
the data behind this figure.

!!! note "Units"
    - Every dimensional input is a `Unitful.Quantity`. A plain number throws, so units
      can't be dropped or mixed up without notice.
    - Any compatible unit works (`°F`, `mi/hr`, `ft`, `inch`); each is converted to the
      SI unit printed next to the equation that uses it.
    - Angles need explicit degree units: `315u"°"`. A bare `315` throws rather than being
      read as radians. This covers latitude, longitude, azimuth and wind direction.
    - Temperatures in `°C` or `°F` are affine: give limits and air temperatures as
      `100u"°C"`, but write differences in `K`.
    - Emissivity and absorptivity are plain numbers in [0, 1].
    - Results are quantities too (`A`, `°C`, `W/m`); `ustrip(u"A", I)` gives a plain
      number for plotting or tables.

### Conductors

Data-sheet entries carry diameter, resistance and stranding. Surface properties depend
on the conductor's condition, so they are always given. 0.8 is typical of weathered
conductor:

```@example golden
using ConductorRating, Unitful, Dates, SolarPosition, TimeZones

drake = Conductor(TransPowrACSR("Drake"); emissivity = 0.8, absorptivity = 0.8)
arbutus = Conductor(TransPowrAAC("Arbutus"); emissivity = 0.8, absorptivity = 0.8)
drake.name, arbutus.name
```

### Routes and spans

A route is a list of vertices, as from an OpenStreetMap line string. Each segment
between vertices is rated as a span. `GMTED2010(statistic = :max)` gives each span the
highest terrain cell along it, as IEEE 738 recommends; the grid is downloaded once, the
first time it's used.

```@example golden
# Straight east–west: every span has an azimuth of about 90°.
route = [(latitude = 39.755u"°", longitude = longitude)
         for longitude in [-105.235, -105.215, -105.195, -105.175]u"°"]

lines = [(conductor = drake, max_temperature = 100u"°C"),
         (conductor = arbutus, max_temperature = 90u"°C")]

# The same route, moved about 30.9° east and 0.8° north to central New Jersey.
to_new_jersey(point) = (latitude = point.latitude + 0.765u"°",
                        longitude = point.longitude + 30.86u"°")

places = [(name = "Golden, CO", time_zone = tz"America/Denver", move = identity),
          (name = "Central NJ", time_zone = tz"America/New_York", move = to_new_jersey)]

terrain = GMTED2010(statistic = :max)
spans = Dict((place.name, line.conductor.name) =>
                 spans_from_points(conductor = line.conductor,
                                   points = place.move.(route), elevation = terrain)
             for place in places, line in lines)

for place in places, line in lines
    elevations = [round(Int, ustrip(u"m", s.elevation))
                  for s in spans[(place.name, line.conductor.name)]]
    println(rpad(place.name, 12), rpad(line.conductor.name, 36), elevations, " m")
end
```

The Golden spans sit at 1900–2260 m. The highest cell along a span can include the mesas
and foothills around town, not just the valley floor. The New Jersey spans sit at about
50 m.

### Weather and time

Wind direction is clockwise from North. The angle to each span is computed from that
span's azimuth, so one `Weather` serves every span; here every wind meets the 90° route at
45°. Each case is a local clock time;
pairing it with each place's time zone gives a `ZonedDateTime`, and SolarPosition.jl
finds the sun from the span's coordinates. At night the sun is below the horizon and
solar heating is zero.

```@example golden
cases = [
    (name = "Cold, windy February afternoon", local_time = DateTime(2026, 2, 12, 13),
     weather = Weather(air_temperature = -10u"°C", wind_speed = 6u"m/s",
                       wind_direction = 315u"°")),
    (name = "Hot, still July afternoon", local_time = DateTime(2026, 7, 15, 15),
     weather = Weather(air_temperature = 35u"°C", wind_speed = 0.6u"m/s",
                       wind_direction = 225u"°")),
    (name = "Temperate October night", local_time = DateTime(2026, 10, 15, 2),
     weather = Weather(air_temperature = 12u"°C", wind_speed = 1u"m/s",
                       wind_direction = 315u"°")),
]
nothing # hide
```

A plain number where a quantity belongs throws, and says what it expected:

```@example golden
try
    Weather(air_temperature = 35u"°C", wind_speed = 0.6u"m/s", wind_direction = 225)
catch err
    showerror(stdout, err)
end
```

### Ratings

A line's rating is that of its weakest span:

```@example golden
function line_rating(place, line, case)
    time = ZonedDateTime(case.local_time, place.time_zone)
    ratings = steady_state_rating.(IEEE738(), spans[(place.name, line.conductor.name)],
                                   case.weather, time, line.max_temperature)
    return minimum(ratings)
end

ratings = Dict((place.name, line.conductor.name, case.name) =>
                   line_rating(place, line, case)
               for place in places, line in lines, case in cases)
round(u"A", ratings[("Golden, CO", drake.name, "Hot, still July afternoon")])
```

US units work just as well. The July weather in °F and mi/hr gives the same rating, to
within the rounding of 1.34 mi/hr:

```@example golden
july_us = Weather(air_temperature = 95u"°F", wind_speed = 1.34u"mi/hr",
                  wind_direction = 225u"°")
round(u"A", line_rating(places[1], lines[1], (; cases[2]..., weather = july_us)))
```

```@setup golden
using Markdown

rows = map(Iterators.product(cases, lines)) do (case, line)
    golden, nj = (ustrip(u"A", ratings[(place.name, line.conductor.name, case.name)])
                  for place in places)
    "| $(line.conductor.name) | $(case.name) | $(round(Int, golden)) | " *
    "$(round(Int, nj)) | $(round(100 * (nj / golden - 1); digits = 1))% |"
end
table = "| Line | Case | Golden, CO (A) | Central NJ (A) | NJ above Golden |\n" *
        "|:--|:--|--:|--:|--:|\n" * join(vec(rows), "\n")
```

```@example golden
Markdown.parse(table) # hide
```

### What drives the differences

The rating is ``I = \sqrt{(q_c + q_r - q_s)/R(T_{max})}`` (Eq. 2): net cooling at the
temperature limit, over the resistance there.

- **Between the cases**, the wind and the air temperature matter most. The 6 m/s
  February wind and the 110 K rise above −10 °C air make convection about 410 W/m on
  Drake in Golden, against about 65 W/m in the still July air. July also adds about
  24 W/m of sun. The October night has a light wind and a mild temperature rise, but no
  sun, so it falls in between.
- **Between the conductors**, the resistance is nearly the same: Drake at 100 °C and
  Arbutus at 90 °C both have about 9.30 × 10⁻⁵ Ω/m. Drake's higher rating comes from its
  10 °C higher limit, which raises every heat loss, and its 8% larger diameter. The gap
  is widest in July (about 15%), where net cooling is smallest and the extra 10 °C counts
  most.
- **Between the places**, the weather is the same and radiation doesn't depend on
  elevation. In Golden's thinner air (Eq. 15), convection is about 13–15% lower, and
  the sun is about 20% stronger at altitude (Eq. 32). Together they make the New
  Jersey ratings 5–9% higher. At night only convection is affected, so the gap is
  smallest there.

### Plotting

The figure at the top: ratings on the y-axis, and each conductor's cross-section drawn below
its own column with [`crosssection!`](@ref). The main axis spans two layout columns with no
gap between them and of equal width, so with x-limits of 0.5 to 2.5 each column is centered
under `x = 1` and `x = 2`. Equal limits, in mm, draw both conductors to one scale. The
figure is drawn by `docs/figures/make_figures.jl`, not when these docs are built.

```julia
using CairoMakie

shapes = [:diamond, :circle, :rect]
colors = Makie.wong_colors()[[1, 6, 4]]
offsets = [-0.12, 0.12]

fig = Figure(size = (760, 620))
ax = Axis(fig[1, 1:2]; ylabel = "Steady-state rating (A)", limits = ((0.5, 2.5), nothing),
          xticksvisible = false, xticklabelsvisible = false, xgridvisible = false)
for (i, line) in enumerate(lines), (j, case) in enumerate(cases),
    (k, place) in enumerate(places)
    I = ustrip(u"A", ratings[(place.name, line.conductor.name, case.name)])
    scatter!(ax, i + offsets[k], I; marker = shapes[j], markersize = 18,
             color = k == 1 ? colors[j] : :white, strokecolor = colors[j],
             strokewidth = 2)
end
for (i, line) in enumerate(lines)
    a = Axis(fig[2, i]; aspect = DataAspect(), title = line.conductor.name,
             limits = (-15, 15, -15, 15),
             subtitle = "rated at $(line.max_temperature)")
    hidedecorations!(a)
    hidespines!(a)
    crosssection!(a, line.conductor)
end
colgap!(fig.layout, 0)
colsize!.(Ref(fig.layout), 1:2, Ref(Relative(0.5)))
rowsize!(fig.layout, 1, Relative(0.55))
rowsize!(fig.layout, 2, Relative(0.25))

case_markers = [MarkerElement(marker = shapes[j], color = colors[j], markersize = 14)
                for j in eachindex(cases)]
place_markers = [MarkerElement(marker = :circle, markersize = 14, strokewidth = 2,
                               color = color, strokecolor = :gray30)
                 for color in (:gray30, :white)]
Legend(fig[3, 1], case_markers, [case.name for case in cases], "Weather";
       framevisible = false, tellwidth = false)
Legend(fig[3, 2], place_markers, [place.name for place in places], "Location";
       framevisible = false, tellwidth = false)
fig
```
