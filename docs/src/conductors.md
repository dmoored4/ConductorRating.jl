# Conductor data

Power system test cases and capacity-expansion models usually give each line a fixed
rating in MVA, such as `rate_a` in a MATPOWER case. That rating is largely the thermal
rating of the line's conductors under assumed weather. ConductorRating.jl computes it from
the conductor and the weather, so a model can use ratings that change with air
temperature, wind and sun. This page gives the conductor data needed when a line's voltage
is the only detail known.

## Background

- **Thermal rating.** The current at which a conductor reaches its maximum allowable
  temperature under given weather; see the heat balance on the [home page](index.md).
- **From current to MVA.** A three-phase circuit at line-to-line voltage ``V``, with ``n``
  conductors per phase each rated ``I``, carries ``\sqrt{3} \, V n I``.
- **Bundles.** Lines at 345 kV and above usually have two or more conductors per phase,
  to limit corona. These bundles carry more aluminum than the thermal rating alone would
  need [9, §2.4.1.1].
- **Other limits.** A line's rating is the lowest rating of the equipment in series with
  it: conductors, terminal equipment, relays and so on [11]. Lines longer than about
  30–50 miles are usually limited by voltage drop and stability rather than conductor
  temperature [9, §2.4.1.1]. The thermal rating is therefore an upper bound on a line's
  rating.
- **Further reading.** Idaho National Laboratory's *Advanced Conductor Scan Report* [9],
  §2.2–2.4, and Wikipedia's articles on
  [overhead power lines](https://en.wikipedia.org/wiki/Overhead_power_line) and
  [ACSR](https://en.wikipedia.org/wiki/Aluminium-conductor_steel-reinforced_cable).

## Europe

[PyPSA-Eur](https://pypsa-eur.readthedocs.io/) assigns a standard line type to each
voltage level, using the standard types of PyPSA and
[pandapower](https://pandapower.readthedocs.io/en/stable/std_types/basic.html). These give
each conductor's cross-section (e.g. 243-AL1/39-ST1A) and 50 Hz resistance. The outside
diameter that IEEE 738 also needs is in EN 50182 or a manufacturer's data sheet.

## United States

!!! warning "Not verified"
    The configurations below are examples found in public planning documents. They are
    not verified for any particular line and are offered only as a point of reference.
    Use the line owner's data where available.

### Conductors by voltage

| kV | Conductor | Per phase | Example | Source |
|--:|:--|--:|:--|:--|
| 69 | 795 kcmil 26/7 ACSR "Drake" | 1 | East Hartford–Murch 69 kV, two spans at a new station | [1] |
| 69 | 1033.5 kcmil ACSR "Curlew" | 1 | Kenzie Creek–Stone Lake 69 kV, two spans at a new station | [1] |
| 115 | 795 kcmil 26/7 ACSR "Drake" | 1 | New Williams Grove–Allen 115 kV line | [2] |
| 138 | 477 kcmil 26/7 ACSR "Hawk" | 1 | Existing Mottv–E Elkhart and Corey–Mottv 138 kV lines | [1] |
| 138 | 795 kcmil 26/7 ACSR "Drake" | 1 | Tie-in to Desoto–Jay 138 kV; reconductoring Harrison–Zuber 138 kV ("795 ACSR or equivalent") | [1] |
| 230 | 1033.5 kcmil 54/7 ACSR "Curlew" | 1 | Existing Juniata–Cumberland 230 kV line | [2] |
| 345 | 954 kcmil 54/7 ACSR "Cardinal" | 2 | Lemon Lake–IN Border 345 kV, and other proposed 345 kV lines | [3], [4] |
| 500 | 1780 kcmil ACSR "Chukar" | 3 | New Black Oak–Woodside and Woodside–Goose Creek 500 kV lines | [5] |
| 765 | 795 kcmil 45/7 ACSR ("Tern") | 6 | Kammer–502 Junction, converted from 500 kV to 765 kV | [6] |

The 69 kV examples are short station connections rather than line sections. Code words in
parentheses are not in the source and are taken from the data sheet's size and stranding.
PJM's operator training material lists typical conductors per phase as 1 at 230 kV, 1 or 2
at 345 kV, 1 to 3 at 500 kV, and 3 or 4 at 765 kV [7]; the 765 kV example above uses 6.

### Conductor properties

From the General Cable (Prysmian) TransPowr ACSR data sheet [8]: outside diameter, 60 Hz
AC resistance, and the nominal mass of the aluminum strands and of the steel core. For
one- and three-layer designs, the AC resistance approximates the magnetic core effect.

| Code word | Size and stranding | Outside diameter (in) | AC resistance at 25 °C (Ω/1000 ft) | AC resistance at 75 °C (Ω/1000 ft) | Aluminum mass (lb/1000 ft) | Steel mass (lb/1000 ft) | Ampacity at 75 °C (A) |
|:--|:--|--:|--:|--:|--:|--:|--:|
| Hawk | 477 kcmil 26/7 | 0.858 | 0.0363 | 0.0434 | 447.5 | 206.5 | 660 |
| Drake | 795 kcmil 26/7 | 1.108 | 0.0219 | 0.0262 | 746.8 | 344.4 | 910 |
| Tern | 795 kcmil 45/7 | 1.063 | 0.0226 | 0.0278 | 749.0 | 146.2 | 870 |
| Cardinal | 954 kcmil 54/7 | 1.196 | 0.0187 | 0.0230 | 900.1 | 328.9 | 990 |
| Curlew | 1033.5 kcmil 54/7 | 1.245 | 0.0173 | 0.0213 | 974.7 | 356.2 | 1040 |
| Chukar | 1780 kcmil 84/19 | 1.602 | 0.0106 | 0.0125 | 1686 | 387.7 | 1455 |

Resistance at 25 °C and 75 °C covers ratings and transient temperatures up to 100 °C;
above that, IEEE 738 needs the resistance at 200 °C (§4.4.6), which the data sheet does
not give. See [Resistance and temperature](@ref).

Heat capacity, needed only for transient temperatures, is each material's mass times its
specific heat, summed (§4.4.7, Eq. 34). IEEE 738 Table 7 gives 955 J/(kg·°C) for
aluminum and 476 J/(kg·°C) for galvanized steel; the data sheet's cores are Class A
galvanized [8, note 1].

### From data sheets

[`TransPowrACSR`](@ref) holds the 124 ACSR conductors of the data sheet [8], from #6 AWG
to 2515 kcmil, with every column of its tables as printed. The values are in a
[CSV file](https://github.com/dmoored4/ConductorRating.jl/blob/main/src/data_sheets/transpowr_acsr.csv)
that other tools can read too. [`listed_conductors`](@ref) gives the names a reader
accepts, for any family's menu: code words, or size and stranding for ACAR. Look a
conductor up by name and turn it into a [`Conductor`](@ref), giving the surface properties
the sheet does not:

```@example datasheet
using ConductorRating, Unitful

drake = Conductor(TransPowrACSR("Drake"); emissivity = 0.5, absorptivity = 0.5)
drake.name
```

The conductor has the sheet's outside diameter and AC resistance at 25 °C and 75 °C, a
heat capacity from its masses of aluminum and steel (IEEE 738 Table 7), and its
[`Stranding`](@ref).

Under the conditions of the sheet's note 4 (see [Ratings by voltage](@ref)), the package
reproduces 123 of the sheet's 124 ampacities to within 1% or the sheet's rounding to 5 A;
the test suite checks every row, along with its areas, weights, E3X ampacity and
reactances. The exception is Sparate (#2 AWG, 7/1): the sheet gives 170 A, 7.8% below
the 183 A computed and 15 A below Sparrow (#2 AWG, 6/1), whose diameter and resistance
are nearly the same.

[`TransPowrAAC`](@ref) and [`TransPowrAAAC`](@ref) hold the same manufacturer's data
sheets for all-aluminum conductors (AAC, aluminum 1350-H19) [12] and all-aluminum-alloy
conductors (AAAC, alloy 6201-T81) [13]: 50 AAC conductors from #6 AWG to 3500 kcmil, and
14 AAAC conductors from 30.6 kcmil to 927.2 kcmil, each with the outside diameter of an
ACSR conductor. Their ampacities assume the same conditions as the ACSR sheet's, and the
package reproduces all of them, standard and E3X, to within 1% or the sheet's rounding to
5 A.

```@example datasheet
arbutus = Conductor(TransPowrAAC("Arbutus"); emissivity = 0.5, absorptivity = 0.5)
greeley = Conductor(TransPowrAAAC("Greeley"); emissivity = 0.5, absorptivity = 0.5)
arbutus.name, greeley.name
```

An AAC conductor's heat capacity comes from its mass and the specific heat of aluminum in
IEEE 738 Table 7. Table 7 gives none for aluminum alloy, and neither does the data sheet,
so an AAAC conductor has a heat capacity only if `specific_heat` is given, from the
conductor manufacturer as §4.4.7 directs; without it, transient calculations throw.

[`TransPowrACAR`](@ref) holds the same manufacturer's data sheet for aluminum conductor,
alloy-reinforced (ACAR: aluminum 1350-H19 wires around aluminum alloy 6201-T81 wires)
[15]: 29 conductors from 503.6 kcmil to 2493 kcmil. The sheet gives no code words, so a
conductor is found by its size and stranding, the numbers of aluminum and alloy wires:

```@example datasheet
acar = Conductor(TransPowrACAR(size = "1024.5", stranding = "24/13");
                 emissivity = 0.5, absorptivity = 0.5)
acar.name
```

The alloy wires fill the layers from the center out; where they fill half a layer, as in
24/13, they alternate with aluminum wires in it, as the sheet's drawings show. As for
AAAC, the heat capacity needs the alloy's specific heat, here `alloy_specific_heat`.
Unlike the other sheets', the ACAR sheet's ampacities are not reproduced: they are 0.2%
to 4.2% above those computed from its own diameters and resistances, more so for larger
conductors. For example, it rates 2493 kcmil 72/19 ACAR (1.821 in, 0.0099 Ω/1000 ft at
75 °C) at 1750 A, while the AAC sheet rates 2500 kcmil AAC Lupine, slightly larger and
less resistive (1.823 in, 0.00963 Ω/1000 ft), at 1710 A. The package's ratings follow
from the printed diameters and resistances.

[`TransPowrACCC`](@ref) holds the same manufacturer's data sheet for aluminum conductor,
composite core, with trapezoidal wires (ACCC/TW) [14]: 29 conductors from 383 kcmil to
2741 kcmil, many with the outside diameter of an ACSR conductor. The sheet gives
ampacities at 75 °C and at 180 °C, the highest temperature it rates ACCC/TW for, and the
package reproduces all of them, standard and E3X, to within 1% or the sheet's rounding to
5 A.

```@example datasheet
drake_accc = Conductor(TransPowrACCC("Drake"); emissivity = 0.5, absorptivity = 0.5)
drake_accc.name
```

The sheet prints resistance at 25 °C and 75 °C only, while IEEE 738 interpolates between
25 °C and 200 °C above 100 °C (§4.4.6). The [`Conductor`](@ref) therefore adds a
resistance at 200 °C that is not on the sheet: the line through the 25 °C and 75 °C
values, extended, as the standard's §4.6.3 example does for Drake ACSR. With it, the
180 °C ampacities above agree with the sheet to within 0.8%. Resistance rises a little
faster than linearly with temperature (§4.4.6.1), so the extended line slightly
understates resistance above 75 °C and slightly overstates the rating; a resistance at
200 °C from the manufacturer is better where one is available.

```@example datasheet
for (T, R) in drake_accc.resistance
    println(T, ": ", round(u"Ω/km", R; digits = 4))
end
```

As for AAAC, Table 7 gives no specific heat for the composite core, so the conductor has
a heat capacity only if `core_specific_heat` is given. The tables do not give the wires
in each layer; the [`Stranding`](@ref) takes them from the sheet's drawings, except for
Falcon, with the layers equally thick, as the drawings show them.

[Plotting](plotting.md) shows how to draw a conductor's cross-section.

### Resistance and temperature

IEEE 738 takes a conductor's resistance to change linearly between two tabulated values
(§4.4.6, Eq. 33). Which two depends on the temperature: up to 100 °C, the values at 25 °C
and 75 °C; above 100 °C, those at 25 °C and 200 °C, unless the conductor manufacturer
directs otherwise. The resistance used, which [`conductor_resistance`](@ref) returns,
therefore follows one line up to 100 °C and the other above it. The resistance of most
metals rises a little faster than linearly with temperature, so a line slightly
overstates resistance between its two points and understates it beyond them (§4.4.6.1);
switching lines at 100 °C limits how far either is extended.

![Resistance against conductor temperature for ACSR Drake, ACCC/TW Drake and an illustrative case](assets/resistance_curves.svg)

- **ACSR Drake** [8], like the AAC, AAAC and ACAR conductors, has values at 25 °C and
  75 °C only. Ratings and temperatures up to 100 °C use their line; above 100 °C the
  package throws, naming the missing resistance at 200 °C.
- **ACCC/TW Drake** [14] has a 200 °C value that extends its 25–75 °C line (see
  [From data sheets](@ref)), as the standard's §4.6.3 example assumes for ACSR Drake. The
  two lines coincide, and the resistance follows one line up to 200 °C.
- **Illustrative:** ACSR Drake with an invented 200 °C value, 10% above its 25–75 °C
  line, exaggerated to make the effect visible. Where a conductor's 200 °C value lies off
  that line, the two lines differ, and the resistance used jumps at 100 °C, where Eq. (33)
  changes lines. A rating just above 100 °C can then be lower than one just below it.

The figure is drawn by `docs/figures/make_figures.jl`, not when these docs are built.

### In Julia

The conductors, a configuration for each voltage, and the thermal rating of one circuit:

```@example conductors
using ConductorRating, Unitful

# Surface condition: 0.5 is the data sheet's basis; see "Emissivity and absorptivity".
ε, α = 0.5, 0.5

# Outside diameter in inches, AC resistance in Ω/1000 ft, and aluminum and steel mass in
# lb/1000 ft, from the data sheet [8]. Specific heats from IEEE 738 Table 7.
acsr(diameter, r25, r75, aluminum, steel) = Conductor(
    diameter = diameter * u"inch",
    emissivity = ε,
    absorptivity = α,
    resistance = (25u"°C" => r25 * u"Ω" / 1000u"ft", 75u"°C" => r75 * u"Ω" / 1000u"ft"),
    heat_capacity = ConductorRating.IEEE738Equations.heat_capacity((
        aluminum * u"lb" / 1000u"ft" => 955u"J/(kg*K)",
        steel * u"lb" / 1000u"ft" => 476u"J/(kg*K)",  # galvanized steel core
    )),
)
hawk = acsr(0.858, 0.0363, 0.0434, 447.5, 206.5)
drake = acsr(1.108, 0.0219, 0.0262, 746.8, 344.4)
tern = acsr(1.063, 0.0226, 0.0278, 749.0, 146.2)
cardinal = acsr(1.196, 0.0187, 0.0230, 900.1, 328.9)
curlew = acsr(1.245, 0.0173, 0.0213, 974.7, 356.2)
chukar = acsr(1.602, 0.0106, 0.0125, 1686, 387.7)

# kV => (conductor, conductors per phase); one choice per voltage from the table above.
configurations = Dict(69 => (drake, 1), 115 => (drake, 1), 138 => (drake, 1),
                      230 => (curlew, 1), 345 => (cardinal, 2), 500 => (chukar, 3),
                      765 => (tern, 6))

# Thermal rating of one three-phase circuit in MVA. The wind is perpendicular to a line
# with azimuth 90° when `wind_direction` is 0°.
function circuit_rating(kV, weather, time; latitude, elevation, azimuth = 90u"°",
                        temperature = 75u"°C")
    conductor, n = configurations[kV]
    span = Span(; conductor, azimuth, latitude, elevation)
    I = steady_state_rating(IEEE738(), span, weather, time, temperature)
    return ustrip(u"MV*A", sqrt(3) * kV * u"kV" * n * I)
end

summer_afternoon = Weather(air_temperature = 35u"°C", wind_speed = 0.61u"m/s",
                          wind_direction = 0u"°")
time = SolarTime(day_of_year = 200, solar_time = 14u"hr")
circuit_rating(345, summer_afternoon, time; latitude = 40u"°", elevation = 300u"m")
```

### Ratings by voltage

Each configuration under the conditions behind the data sheet's ampacity column: conductor
at 75 °C, 25 °C air, 2 ft/s wind perpendicular to the line, ε = α = 0.5, latitude 30° N,
sea level, clear atmosphere, noon (taken as solar noon) on July 1 [8, note 4]. Under these
conditions the package reproduces the data sheet's ampacities to within 0.3%. Computed
when these docs are built.

```@setup conductors
using Markdown

sheet_weather = Weather(air_temperature = 25u"°C", wind_speed = 2u"ft/s",
                        wind_direction = 0u"°")
sheet_time = SolarTime(day_of_year = 182, solar_time = 12u"hr")
per_conductor(conductor) = ustrip(u"A", steady_state_rating(IEEE738(),
    Span(; conductor, azimuth = 90u"°", latitude = 30u"°", elevation = 0u"m"),
    sheet_weather, sheet_time, 75u"°C"))

rows = [  # kV, configuration, conductor, per phase, data sheet ampacity [8]
    (69, "795 Drake", drake, 1, 910),
    (69, "1033.5 Curlew", curlew, 1, 1040),
    (115, "795 Drake", drake, 1, 910),
    (138, "477 Hawk", hawk, 1, 660),
    (138, "795 Drake", drake, 1, 910),
    (230, "1033.5 Curlew", curlew, 1, 1040),
    (345, "2 × 954 Cardinal", cardinal, 2, 990),
    (500, "3 × 1780 Chukar", chukar, 3, 1455),
    (765, "6 × 795 Tern", tern, 6, 870),
]
lines = map(rows) do (kV, name, conductor, n, sheet)
    I = per_conductor(conductor)
    mva = sqrt(3) * kV * n * I / 1000
    "| $kV | $name | $sheet | $(round(I; digits = 1)) | $(round(Int, mva)) |"
end
header = "| kV | Configuration | Data sheet (A per conductor) | " *
         "This package (A per conductor) | Circuit (MVA) |\n|--:|:--|--:|--:|--:|\n"
table = header * join(lines, "\n")
```

```@example conductors
Markdown.parse(table) # hide
```

The same circuits in MW at unity power factor, next to the ACCC/TW conductors of the same
code word, which the ACCC/TW sheet lists as equivalents of those ACSR sizes [14], at
180 °C, the highest temperature it rates them for. Under these conditions, each ACCC/TW
conductor at 180 °C carries 1.7 to 2 times as much as the ACSR conductor at 75 °C; the
other limits in [Background](@ref) still apply. The ACCC/TW sheet has no conductor named
Tern. The figure is drawn by `docs/figures/make_figures.jl`, not when these docs are
built.

![Thermal rating of one circuit for each configuration, in MW: ACSR at 75 °C and ACCC/TW at 180 °C](assets/ratings_by_voltage.svg)

### Choices left to the user

- **Maximum allowable temperature.** 75 °C is Southwire's continuous rating for ACSR and
  the basis of the data sheet's ampacities; 100 °C is Southwire's emergency rating [10].
  The rating is sensitive to it: Drake in the IEEE 738 worked example is rated 1025 A at
  100 °C and 726 A at 75 °C.
- **Emissivity and absorptivity.** See below; 0.5 matches the data sheet.
- **Location and wind angle.** Latitude sets the sun's position. Without line geometry,
  choose a representative latitude, and an `azimuth` and `wind_direction` that give the
  wind angle you want to assume. With coordinates, see
  [Branches of spans](@ref).
- **Elevation.** See [Elevation](@ref).
- **Weather.** Hourly or seasonal air temperature and wind come from the user's weather
  data; the package does not fetch it.

### Emissivity and absorptivity

- **What they are.** Emissivity ``ε`` is how well the conductor's surface radiates heat,
  and absorptivity ``α`` the fraction of sunlight it absorbs; both run from 0 to 1. A
  higher ``ε`` raises the rating and a higher ``α`` lowers it; the two rise together, so
  the effects partly cancel, with ``α`` mattering more below 75 °C and ``ε`` above 150 °C
  (IEEE 738 §5.4).
- **Change over time.** New bare aluminum starts at 0.2 to 0.4, and both values rise as
  the surface weathers, at a rate that depends on airborne particulates and line voltage.
  The test data cited in IEEE 738 §5.4 do not support values above 0.6 for aged
  conductors. Without measurements, ``α`` is taken equal to ``ε`` or up to 0.2 higher
  (§5.5).
- **Baselines.** The data sheet's ampacities use 0.5 for both [8]. North American practice
  has used 0.5, or 0.7 to 0.9 (§5.4). The IEEE 738 worked example uses 0.8 for both
  (§4.6.1). For ACSR at 75 °C the choice moves the rating by about 6%; emissivity matters
  more at higher conductor temperatures (§5.4).
- **Coatings.** Ceramic coatings raise ``ε`` and lower ``α``: General Cable lists its E3X
  coated conductor at ε = 0.9 and α = 0.2 [8]. In INL's comparison, 795 kcmil Drake ACSS
  costs 108% of ACSR Drake and carries 174% of its continuous capacity; with E3X, 135%
  and 199% [9, Table 2-1]. Robots can coat existing lines, including energized ones. The
  manufacturer reports static ratings up to 25% higher, and INL describes the cost as
  unknown but expected to be below that of reconductoring [9, §2.3.1.10].

## References

1. PJM, "Network Upgrades Status Update", Transmission Expansion Advisory Committee,
   8 October 2025, AEP network upgrades n6263.3, n7017, n7018, n8071.2, n8513.2 and
   n8703.0,
   <https://www.pjm.com/-/media/DotCom/committees-groups/committees/teac/2025/20251008/20251008-item-03---network-upgrades-status-update.pdf>.
2. PJM, RTEP proposal 2021-LTW1-386 (redacted), "Multi-Driver Project: Allen-Williams
   Grove Greenfield Line & Reconductor",
   <https://www.pjm.com/-/media/planning/rtep-dev/expan-plan-process/ferc-order-1000/rtep-proposal-windows/2020-2021-rtep-proposal-window-1-redacted/proposal-2021-ltw1-386-redacted.ashx>.
3. PJM, RTEP proposal 2022-MDW1-91 (redacted), "Lemon Lake - IN Border 345kV",
   <https://www.pjm.com/-/media/planning/rtep-dev/expan-plan-process/ferc-order-1000/rtep-proposal-windows/2022-multi-driver-window-1-redacted/proposal-2022-mdw1-91.ashx>.
4. PJM, RTEP proposal 2020-W1-235 (redacted), "Greenfield 345kV Line",
   <https://www.pjm.com/-/media/planning/rtep-dev/expan-plan-process/ferc-order-1000/rtep-proposal-windows/2020-rtep-proposal-window-1-redacted/2020-w1-235.ashx>.
5. PJM, RTEP proposal 2022-W3-853 (redacted), new 500 kV lines Black Oak–Woodside and
   Woodside–Goose Creek,
   <https://www.pjm.com/-/media/planning/rtep-dev/expan-plan-process/ferc-order-1000/rtep-proposal-windows/2022-window-3-redacted-proposals/proposal-2022-w3-853.ashx>.
6. PJM, RTEP proposal 2024-W1-727 (redacted), "Kammer - 502 Junction 765 kV Line",
   <https://www.pjm.com/-/media/planning/rtep-dev/expan-plan-process/ferc-order-1000/rtep-proposal-windows/2024-window-1-redacted-proposals/Proposal-2024-w1-727-redacted.ashx>.
7. PJM State & Member Training Department, "Power System Elements: Transmission
   Facilities", 2020, "Spacing Required Between Phases at Various Voltage Levels",
   <https://pjm.com/-/media/training/nerc-certifications/trans-exam-materials-2020/power-system-elements/lesson-2-transmission-facilities.ashx>.
8. General Cable (Prysmian), "TransPowr ACSR Bare Overhead Conductor (US)", data sheet,
   physical and electrical properties tables and notes 1–4, accessed 3 December 2026,
   <https://na.prysmian.com/sites/na.prysmian.com/files/media/documents/TransPowr%C2%AE%20ACSR%20Bare%20Overhead%20Conductor%20%28US%29.pdf>.
9. Idaho National Laboratory, *Advanced Conductor Scan Report*, INL/RPT-23-75873,
   December 2023 (Revision 1, April 2024), for the U.S. Department of Energy Office of
   Electricity,
   <https://www.energy.gov/sites/default/files/2024-08/Advanced%20Conductor%20Report%20December%202023.pdf>.
10. Southwire, 795-26/7 ACSR/GA2 Drake, SPEC 80100, product page,
    <https://www.southwire.com/wire-cable/bare-aluminum-overhead-transmission-distribution/acsr/p/10154308>.
11. NERC, Reliability Standard FAC-008-5, *Facility Ratings*, requirement R3.3–R3.4,
    <https://www.nerc.com/pa/Stand/Reliability%20Standards/FAC-008-5.pdf>.
12. General Cable (Prysmian), "TransPowr AAC Bare Overhead Conductor (US)", data sheet,
    mechanical and electrical properties tables and notes 1–3, accessed 7 December 2026,
    <https://na.prysmian.com/sites/na.prysmian.com/files/media/documents/TransPowr%C2%AE%20AAC%20Bare%20Overhead%20Conductor%20%28US%29.pdf>.
13. General Cable (Prysmian), "TransPowr AAAC Bare Overhead Conductor (US)", data sheet,
    mechanical and electrical properties tables and notes 1–6, accessed 7 December 2026,
    <https://na.prysmian.com/sites/na.prysmian.com/files/media/documents/TransPowr%C2%AE%20AAAC%20Bare%20Overhead%20Conductor%20%28US%29.pdf>.
14. General Cable (Prysmian), "TransPowr ACCC/TW Bare Overhead Conductor (Canada)", data
    sheet, construction drawings, mechanical and electrical properties tables and notes
    1–5, accessed 7 December 2026,
    <https://na.prysmian.com/sites/na.prysmian.com/files/media/documents/TransPowr%C2%AE%20ACCC%C2%AE-TW%20Bare%20Overhead%20Conductor%20%28Canada%29.pdf>.
15. General Cable (Prysmian), "TransPowr ACAR Bare Overhead Conductor (US)", data sheet,
    construction drawings, mechanical and electrical properties tables and notes 1–4,
    accessed 8 December 2026,
    <https://na.prysmian.com/sites/na.prysmian.com/files/media/documents/TransPowr%C2%AE%20ACAR%20Bare%20Overhead%20Conductor%20%28US%29.pdf>.
