# ConductorRating GUI

A dashboard, served from Julia, for seeing how a line's rating changes with the weather
and how certain that weather is. A study is a set of lines and a set of weather cases;
every line is rated under every weather case.

```
julia gui/run.jl
```

opens it in your browser at <http://localhost:8080>. The first run installs this folder's
environment, which takes a few minutes.

The full description of the page, the uncertainty and sag models, the reports and how
the GUI is built is in the documentation:
[GUI documentation](https://dmoored4.github.io/ConductorRating.jl/dev/gui/).
