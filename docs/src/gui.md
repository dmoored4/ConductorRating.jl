# GUI

The repository's `gui` folder holds a dashboard for seeing how a line's rating changes
with the weather, and how certain that weather is. It is a package of its own,
ConductorRatingGUI, served from Julia to the browser; ConductorRating does not depend on
it.

```
julia gui/run.jl
```

opens it at `http://localhost:8080`. The first run installs its environment, which takes
a few minutes.

A study is a set of **lines** and a set of **weather cases**, and every line is rated
under every weather case:

- A line is a conductor from the [data sheets](conductors.md), its surface (emissivity
  and absorptivity, with one certainty for both), voltage, temperature limits, operating
  current and location, and an illustrative structure and span for its sag.
- A weather case is an air temperature, a wind speed and a wind angle to the line, each
  with a certainty from low to high, and a day of the year and a solar time. Every
  weather case is a clear day.

For each scenario the GUI shows:

- the steady-state rating at the weather entered, and its distribution over 2000 draws
  of the uncertain weather and surface;
- how the rating changes with each uncertain input, and each input's share of its
  spread;
- at the line's operating current, the conductor's temperature for each draw, and so
  the sag of its span against the required clearance;
- the short- and long-term emergency ratings, and the conductor's temperature through a
  contingency and back, by IEEE 738's time steps and by an adaptive ODE solver.

A study saves as a Quarto report that reruns it when rendered, and opens again in the
GUI.

!!! warning "Beyond IEEE 738"
    The rating is IEEE 738 as this package computes it. The rest is the GUI's own and is
    stated in each report's Method section: the distributions of the weather (drawn
    independently) and of the surface (emissivity and absorptivity correlated), the
    sensitivity estimates, the resistance at 200 °C extended from the data sheet's
    25–75 °C line where none is entered, and a simple sag model (one level span, linear
    thermal and elastic strain, no creep or knee point). The structures' spans, heights and
    clearances and the starting moduli and expansions are illustrative, not from a
    standard or a data sheet. The sags are indicative, not for design.

![The rating and sag page: a Drake 230 kV span with its conductor's sag bands, its lowest point, and the rating over the uncertain inputs](assets/gui/rating-and-sag.png)

The page, for a study of two lines (Drake 230 kV on a steel monopole, Arbutus 138 kV on a
wood H-frame) under two weather cases. The **Rating and sag** plot shows the selected
scenario's span at its operating current, with the other weather case drawn fainter.
The uncertainty is in the weather and in the conductor's surface, from the certainty
sliders; the numbers are the GUI's illustrative values, not a design.

| Sensitivity | Emergency timeline |
|:--|:--|
| ![Each input swept over its range, with the slope at the entered value and each input's share of the rating's variance](assets/gui/sensitivity.png) | ![Current and conductor temperature through a contingency, by IEEE 738's steps and by an ODE solver](assets/gui/emergency-timeline.png) |

## Using it

- **A new session is empty.** **Load the example study** fills in a line and a weather
  case; **Add line** and **Add weather case** start one to fill in yourself (later ones
  copy the last), and **Load example** adds the example's. What is still needed is listed
  in the center until the study can be run.
- **Left: the inputs**, in sections that open and close; a closed one states its main
  values. The ⓘ by a label explains the field: hover over it, or tab to it. Inputs
  seldom changed are folded under **More**, with their values beside it; the fold opens
  by itself when something in it is wrong or still needed.
  - Each **line**: a conductor from the TransPowr data sheets (family, then code word),
    its surface (emissivity and absorptivity, with one **certainty slider** for both),
    voltage and conductors per phase, maximum and
    emergency temperatures, operating current (empty: the median rating), location, and
    its structure and sag inputs. Choosing a structure fills in its span, attachment
    height and clearance.
  - Each **weather case**: air temperature, wind speed and wind angle to the line, each
    with a **certainty slider** from low to high and its 95% range under it; the day of
    the year and the solar time. The **Preset** menu fills it in: summer day or night,
    spring or fall day, winter day or night. The presets are illustrative, not from a
    standard or a climate record, and for northern latitudes. All have the same wind,
    0.61 m/s across the line, so two of them differ by air temperature and sun only.
  - **Settings**: the number of draws and their seed, the emergency durations, the
    IEEE 738 time step, and the units results are shown in. **Ratings in** shows
    ratings and currents as the line's three-phase power (MVA, the default) or as the
    current per conductor; the other is given beside it in the summary.
- **Every change runs the study again** (a run takes well under a second), so the
  results on screen always belong to the inputs on screen. An input that cannot be used
  clears the results, and the message says which input and why; the field is marked in
  red where one input is at fault, and a click on the message goes to it.
- **Center, Outputs tab:** one of three plots, and the results table under it.
  - *Rating and sag*: the selected scenario's span at the operating current, the
    distribution of its lowest point, and the distribution of its rating, with the
    line's other weather cases drawn fainter behind it. The **Current** slider above it
    sets the line's operating current; **Median** goes back to the median rating.
  - *Ratings*: the rating distributions of every scenario.
  - *Emergency timeline*: current and conductor temperature through the contingency,
    for each of the line's weather cases; the ODE solver's curve is drawn for the
    selected one.
  - *Sensitivity*: the rating as each uncertain input is swept with the others as
    entered (the selected scenario's entered value as a dot, its 95% range shaded, the
    slope there above each panel; the line's other weather cases fainter), and the
    share of the selected scenario's rating variance due to each input.
  Click a row of the table to select its scenario.
- **Center, Inputs tab:** a line as entered: its conductor's cross-section, to scale,
  and its span at the reference, maximum and emergency temperatures.
- **Right:** the scenario matrix (lines by weather cases: click a cell to select its
  scenario), the summary of the selected scenario and its line, and the activity log.
- **Save .qmd…** writes the study as a Quarto report with the scenarios and outputs
  ticked in its dialog (the choice is kept for next time); **Open…** reads one back (or
  a TOML file of inputs).
- **Docs** opens the documentation's GUI page, served from `docs/build` (build it with
  `julia --project=docs docs/make.jl`).

## What is assumed

Everything below is this GUI's, not IEEE 738's, and is stated in every report's Method
section.

- **Clear day.** IEEE 738's clear atmosphere; no measured or reduced irradiance.
- **Uncertain weather.** Independent draws: air temperature normal (standard deviation
  up to 8 K), wind speed lognormal about the value entered as its median (log standard
  deviation up to 0.8), wind angle wrapped normal (standard deviation up to 120°, close
  to any direction). Certainty 10 is exact; the spread falls linearly from 0 to 10.
- **Uncertain surface.** Emissivity and absorptivity logit-normal about the values
  entered as medians (log-odds standard deviation up to 1.5, one certainty for both),
  their log-odds correlated by the Settings' correlation (0.9 in the template: a
  judgment, not a published value), independent of the weather.
- **Sensitivity.** Sweeps over each input's widest 95% range (ε and α over 0 to 1), one
  input at a time; variance shares are first-order Sobol indices estimated by binning
  the draws (a straight line within each bin), ε and α binned together on their
  least-squares combination. What is left is interaction and noise (about 40 /
  samples).
- **Resistance above 100 °C.** IEEE 738 needs the resistance at 200 °C there. Where the
  sheet gives none and none is entered, the sheet's 25–75 °C line is extended, as
  ConductorRating does for ACCC/TW, and the line's notes say so.
- **Ratings are the line's three-phase power**, or the current per conductor when
  Settings says so; power is √3 × voltage × current × conductors per phase. This is
  apparent power (MVA): real power is MW = MVA × power factor (at 0.95, 100 MVA
  carries 95 MW). The power factor is the system's, not the conductor's, so the GUI
  does not take one.
- **Sag** (the `Sag` module, kept apart from the rating): one level span over flat
  ground, a catenary, linear thermal expansion and elastic strain from a tension at a
  reference temperature. No creep, nonlinear stress-strain, ACSR knee point, ice, wind
  load, inclined or ruling spans. Indicative, not for design.
- **Structures and starting values.** The structures' spans, heights and clearances, and
  the template's elastic moduli and thermal expansions, are illustrative and unverified:
  enter the line's own.
- **Emergency timeline** at the weather entered, not over the uncertain weather. It needs
  the conductor's heat capacity: AAAC, ACAR and ACCC/TW need a specific heat entered.

## Reports

A report is `templates/report.qmd` with the study's inputs written into its first code
cell, as TOML, and a section for each line, weather case and scenario. Rendering it
(`quarto render study.qmd`) reruns the study, so a report holds its inputs, its method
and its results in one file. Render it from a folder whose Julia environment has
ConductorRatingGUI and CairoMakie (see the comment at the top of the template).

## How it is built

The GUI calls ConductorRating's public API for every rating; ConductorRating itself has
no GUI code and no new dependencies. Inside this package:

| File | What |
|---|---|
| `src/fields.jl` | the field types, units and parsing of text inputs |
| `src/study.jl` | the fields of lines, weather cases and settings; `read_study`, `run_study` |
| `src/conductors.jl` | the conductors of each data sheet, the 200 °C resistance |
| `src/uncertainty.jl` | the distributions, the certainty sliders' 95% ranges |
| `src/dynamic.jl` | the emergency timeline, by IEEE 738 steps and by the ODE solver |
| `src/sag/Sag.jl` | structures and sag, a submodule apart from the rating |
| `src/outputs.jl`, `src/plots.jl` | the table, summaries and plots, for the page and reports |
| `src/report.jl` | reports: writing and reading the `.qmd` |
| `src/state.jl` | a session's state and every action on it (`handle!`), no browser needed |
| `src/view.jl`, `src/style.css` | the page; every control sends one event to `handle!` |

Plots are drawn by CairoMakie as SVG images, the same figures a report shows. Run the
tests with `julia --project=gui -e 'using Pkg; Pkg.test()'`.
