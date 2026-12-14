# ConductorRating GUI

A dashboard, served from Julia, for seeing how a line's rating changes with the weather
and how certain that weather is. A study is a set of lines and a set of weather cases;
every line is rated under every weather case.

![The rating and sag page: a Drake 230 kV span with its conductor's sag bands, its lowest point, and the rating over the uncertain inputs](assets/rating-and-sag.png)

The page, for a study of two lines (Drake 230 kV on a steel monopole, Arbutus 138 kV on a
wood H-frame) under two weather cases. The **Rating and sag** plot shows the selected
scenario's span at its operating current, with the other weather case drawn fainter.
The uncertainty is in the weather and in the conductor's surface, from the certainty
sliders; the numbers are the GUI's illustrative values, not a design.

| Sensitivity | Emergency timeline |
|:--|:--|
| ![Each input swept over its range, with the slope at the entered value and each input's share of the rating's variance](assets/sensitivity.png) | ![Current and conductor temperature through a contingency, by IEEE 738's steps and by an ODE solver](assets/emergency-timeline.png) |

```
julia gui/run.jl
```

opens it in your browser at <http://localhost:8080>. The first run installs this folder's
environment (Bonito, CairoMakie, OrdinaryDiffEq), which takes a few minutes. It stops by
itself about half a minute after its last browser tab closes (a reload does not stop it),
or with Ctrl-C. `share.sh` serves it over a temporary public link until Ctrl-C (it needs
`cloudflared`).

**What it computes.** For each line under each weather case:

- **The rating as a distribution.** The steady-state rating by IEEE 738 (ConductorRating),
  on a clear day, at the weather entered; then for 2000 draws of the uncertain weather
  and conductor surface, giving its 95% range.
- **Its sensitivity to each input.** The rating as each input is swept with the others
  as entered, the slope at the entered value, and each input's share of the rating's
  variance over the draws.
- **Sag and clearance at an operating current.** Each draw of the weather gives a
  conductor temperature at the line's operating current, and so a sag. The span is
  drawn with the band of conductor positions, beside the distribution of its lowest point
  against the required clearance.
- **Operating, emergency and post-emergency.** At the weather entered, from the operating
  current's steady temperature: the short-term (15 min) and long-term (4 h) emergency
  ratings that reach the emergency temperature, applied in turn, then the normal rating
  while the conductor cools. The temperature is stepped by IEEE 738 and integrated by an
  adaptive ODE solver (OrdinaryDiffEq), and the two are compared.

## Using it

- **Left: the inputs**, in sections that open and close.
  - Each **line**: a conductor from the TransPowr data sheets (family, then code word),
    its surface (emissivity and absorptivity, with one **certainty slider** for both),
    voltage and conductors per phase, maximum and
    emergency temperatures, operating current (empty: the median rating), location, and
    its structure and sag inputs. Choosing a structure fills in its span, attachment
    height and clearance.
  - Each **weather case**: air temperature, wind speed and wind angle to the line, each
    with a **certainty slider** from low to high and its 95% range under it; the day of
    the year and the solar time.
  - **Settings**: the number of draws and their seed, the emergency durations, the
    IEEE 738 time step, and the units results are shown in.
- **Every change runs the study again** (a run takes well under a second), so the
  results on screen always belong to the inputs on screen. An input that cannot be used
  clears the results, and the message says which input and why.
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
- **Ratings are per conductor**; power is √3 × voltage × current × conductors per phase.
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
