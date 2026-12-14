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

The [GUI's README](https://github.com/dmoored4/ConductorRating.jl/blob/main/gui/README.md)
describes each part of the page and how it is built.
