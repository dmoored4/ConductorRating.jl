# Agent guidance for ConductorRating.jl

ConductorRating.jl computes thermal ratings of bare overhead conductors. The calculation
method is always explicit; `IEEE738()` implements IEEE Std 738-2023, *Calculating the
Current-Temperature Relationship of Bare Overhead Conductors*. This is an implementation
and consistency problem, not a computational one. When goals conflict, rank them:

1. Fidelity to the standard
2. Errors on ambiguous or invalid input
3. Readability: code that can be read side by side with the standard
4. Concision
5. Performance (last; every calculation here is cheap)

The aim is accurate ratings, not deliberately conservative ones; understating a rating
has system costs too. Assumptions the standard itself specifies (e.g. clear atmosphere)
stay as the standard states them.

## Scope

- **Implemented:** IEEE 738 steady state: the §4.4 equations, steady-state rating
  (Eq. 2), steady-state temperature for a given current (§4.1.2); transient and dynamic
  conductor temperature (§4.2.1, §4.3; Eqs. 4, 5 and 34); transient thermal rating
  (§4.2.2); spans from coordinates;
  sun position from solar time (Eqs. 25–29) or from UTC or zoned time via SolarPosition.jl;
  span elevation from the GMTED2010 terrain grid; AAC, AAAC, ACAR, ACSR and ACCC/TW
  conductors from the TransPowr data sheets; cross-section drawing with Makie.
- **Planned:** CIGRE TB 601 as `CIGRE601()`; measured irradiance (IEEE 738 §5.5 direct
  and diffuse, or GHI against its clear-sky value), designed together with `CIGRE601()`;
  Annex C, only if `CIGRE601()` shows both methods need it; once `CIGRE601()` exists, a
  comparison with an independent implementation over a range of conditions.
- **Out of scope:** sag-tension and clearance (their result, the maximum allowable
  conductor temperature, is an input), fault current (§4.2.3), covered conductors
  (Annex F), conductor data beyond one cited data sheet per conductor family (values as
  printed), reading GIS files or terrain maps, fetching weather data, estimating
  irradiance from weather data or imagery (the package uses the estimate), online
  elevation services, power flow.
- **Aim:** a package that reaches the point of having all the functionality it needs.
  Prefer leaving work to other packages over adding features.

## Structure

```
src/ConductorRating.jl         module, exports, includes
src/input_checks.jl            shared checks; each returns a plain number or throws
src/stranding.jl               Stranding (concentric layers of round or trapezoidal
                               wires, of one material or alternating ones); crosssection
src/inputs.jl                  RatingMethod, Conductor, Span, Weather, SolarTime, UTCTime
src/geometry.jl                span azimuth and midpoint, spans_from_points, wind angle
src/terrain.jl                 GMTED2010: span elevation from a terrain grid
src/common.jl                  the main functions every method implements; shared solver
src/ieee738/IEEE738Equations.jl  submodule: one function per IEEE 738 equation
src/ieee738/method.jl          IEEE738 <: RatingMethod and its main-function methods
src/data_sheets/data_sheets.jl     shared by the readers: CSV rows, code-word lookup
src/data_sheets/transpowr_*.jl     TransPowrAAC, TransPowrAAAC, TransPowrACAR,
                                   TransPowrACSR, TransPowrACCC: each reads the CSV of
                                   the same name beside it
src/data_sheets/transpowr_*.csv    each data sheet's tables, every column as printed
ext/ConductorRatingSolarPositionExt.jl   UTCTime sun position via SolarPosition.jl
ext/ConductorRatingMakieExt.jl crosssection: Makie recipe for a conductor's wires
Artifacts.toml                 GMTED2010 grids, one lazy artifact per statistic
data/elevation/build.jl        builds those grids from USGS data (own environment)
docs/figures/make_figures.jl   figures of the Plotting and Conductor data pages, drawn
                               with the Makie extension (own environment; rerun after
                               changing the recipe, the data or the ratings)
gui/                           ConductorRatingGUI: a dashboard (Bonito, CairoMakie) and
                               Quarto reports; own environment, not a dependency of the
                               package. Its uncertainty, sag (gui/src/sag/Sag.jl, kept
                               apart from rating) and emergency timeline are its own,
                               not IEEE 738's. See gui/README.md.
```

Users call the main functions, always with the method first:
`steady_state_rating(IEEE738(), span, weather, time, 100u"°C")`. There is no default
method.

To add a method (e.g. CIGRE TB 601): add `src/cigre601/` with a `CIGRE601Equations`
submodule and a `method.jl` that defines `CIGRE601 <: RatingMethod` and implements the
main functions for it. Keep it simple: no plug-in framework, no term interfaces, no
shared abstractions beyond what is literally identical between methods (input checks,
span geometry, the bisection solver). Method-specific options live on the method object
(e.g. `IEEE738(atmosphere = :clear)`). If a method needs an input the user did not give,
throw an error that names it.

## Design decisions (2026-12-01)

- **Spans, not lines.** A `Span` has 2D endpoints (latitude, longitude), matching OSM line
  strings, or an azimuth and latitude given directly. A branch is a plain vector of spans
  (no `Branch` type: an alias would fail Julia's type invariance, and power-systems
  packages use the name). Users rate each span and take the minimum.
- **Elevation per span, 500 m default.** The standard's highest-elevation rule is applied
  per span. Most line data is 2D, so a missing elevation becomes 500 m with a warning
  printed once per session (`maxlog = 1`). This is the one physical default. Its error
  (Drake, 100 °C): ratings 1–2% low at sea level, 2–4% high at 1500 m, 4–8% high at
  2500 m; documented on the docs' Elevation page, which computes the table at build
  time. Terrain lookup is opt-in: `GMTED2010(; statistic)` (`:min`, `:mean`, `:median` or
  `:max` per 2′ cell, no default) is passed as a span's `elevation`, and a span takes the
  highest cell along it. `:min` and `:max` are the lowest and highest value in any of
  the four USGS products, which disagree on some coasts, so they bound the others. Each statistic is a whole-world lazy artifact on the GitHub
  release `elevation-data-v1`, so downloading it reveals nothing about line locations.
  The grids are not in git; `data/elevation/build.jl` rebuilds them and rebinds
  `Artifacts.toml`. No online elevation services: they would send possibly sensitive
  line coordinates to a third party.
- **Weather takes a wind direction** (clockwise from North); the angle to each span is
  computed from the span's azimuth.
- **Time inputs describe time only;** location comes from the span. `SolarTime` uses the
  method's own sun equations; `UTCTime` (UTC) and `ZonedDateTime` (local time, passed
  directly) use SolarPosition.jl for any method. A plain `DateTime` has no time zone, so
  it throws.
- **No measured irradiance for now** (`MeasuredSun` was removed; planned work).

## Working rules

- Do what was asked. When asked for feedback, a review, or a plan, give that. Do not
  start implementing, refactoring, or running verification scripts unless asked; offer
  them in one line instead.
- Keep diffs small and focused. Do not add a dependency without asking.
- After every exchange, append an entry to `AI_LOG.md` (see the last section).

## Fidelity to IEEE 738-2023

- The standard is at `references/738-2023.pdf`. It is licensed: never commit it and never
  copy its prose into the repo. Equation numbers, symbols, and coefficients are fine.
  `pdftotext -layout references/738-2023.pdf out.txt` extracts readable text.
- Implement the SI form of each equation only (Eqs. 7, 13, 15, 17, 21, ...). Unitful
  handles US-unit inputs; do not write the US-unit variants.
- Write each equation as printed: same constants, same term order, same clamps. Clamp
  only where the standard says to (Eqs. 23, 25 and 30 have a minimum of 0).
- Exception: where the standard converts °C to K with `+ 273` (Eqs. 13 and 21), convert
  with Unitful (`ustrip(u"K", T)`, i.e. 273.15) and say so in the docstring. Fitted
  constants such as 383.4 in Eq. 13 stay as printed. Tests allow for the small
  difference this makes relative to the printed examples.
- Anything beyond the standard (cloud factors, SolarPosition.jl, terrain data) is
  opt-in, explicitly named, and documented as non-standard. Section 4.5 requires such
  effects to be stated.
- Where a worked example disagrees with its equation, follow the equation and record the
  discrepancy in a comment next to the test.

## Units (Unitful)

- Every dimensional input is a `Unitful.Quantity`, in any compatible unit. A plain
  number given for a dimensional input must throw an error.
- Pattern: convert each input at the top of the function to the SI unit printed next to
  the equation, evaluate the equation verbatim, attach the output unit. Do not carry
  units through empirical curve fits:

  ```julia
  function natural_convection(; air_density, diameter, surface_temperature, air_temperature)
      ρf = ustrip(u"kg/m^3", air_density)
      D0 = ustrip(u"m", diameter)
      ΔT = ustrip(u"K", surface_temperature - air_temperature)
      return 3.645 * ρf^0.5 * D0^0.75 * ΔT^1.25 * u"W/m"  # Eq. (7)
  end
  ```

- Angles: `ustrip(u"°", 90)` silently treats `90` as radians. Every angle input must be
  checked explicitly to be a quantity with angle units (`angle_in_degrees`).
- °C and °F are affine: differences work, sums do not. Convert to plain °C numbers
  before averaging (Eq. 12).
- Dimensionless inputs go through `ustrip(NoUnits, x)`, which throws for dimensional
  quantities. Emissivity and absorptivity are also validated to [0, 1].

## Julia style

- Follow the style guide in the Julia manual: `snake_case` functions, `CamelCase` types,
  4-space indent, lines of 92 characters or fewer.
- Write generic code. Annotate argument types only to dispatch or to reject invalid
  input. No `::Float64`.
- Struct fields use type parameters, not concrete or abstract annotations:
  `struct Conductor{D,E} diameter::D; emissivity::E; ... end`.
- Functions are scalar. Users broadcast with `.` or loop; do not write vectorized
  methods. Structs that are passed whole define `Base.broadcastable(x::T) = Ref(x)`.
- Keyword arguments are not broadcast over by `.`.
- Constructors, `spans_from_points`, and equation functions with more than one argument
  take keyword arguments only, so arguments with the same units cannot be swapped
  silently. The main functions take positional arguments of distinct types (method,
  span, weather, time, temperature or current) so they broadcast.
- No default values for physical properties (diameter, emissivity, absorptivity,
  resistance, mass). The one exception is span elevation (see the design decisions).
  No module-level constants computed from assumed inputs. No global mutable state.
- Throw `ArgumentError` or `DomainError` with a message that says what was received and
  what was expected. Prefer an error over a silent guess, clamp, fold, or extrapolation.
- Signatures, keyword names, and struct fields use descriptive names (`air_temperature`,
  `wind_speed`, `diameter`). Inside function bodies, name local variables after the
  standard's symbols (`Ts`, `Ta`, `D0`, `ρf`, `μf`, `kf`, `NRe`, `Kangle`, `Hc`, `Zc`,
  `Qse`, ...) so the equations read against the PDF.
- Conductor data: every value cites its source (document, table, edition) in a comment.
  Never fill in a value from memory. Properties that depend on surface condition
  (emissivity, absorptivity) are never inferred from conductor type.

## Documentation

Every exported function and type has a docstring that cites section and equation number,
shows the equation, and states the expected units of every argument and of the result:

````julia
"""
    natural_convection(; air_density, diameter, surface_temperature, air_temperature)

Natural convection heat loss per unit length, ``q_{cn}``.

IEEE 738-2023 §4.4.3.1, Eq. (7):

```math
q_{cn} = 3.645 \\, ρ_f^{0.5} \\, D_0^{0.75} \\, (T_s - T_a)^{1.25}
```

Returns W/m.
"""
````

Comments explain why (a choice, an erratum, a clamp the standard requires), not what.
Docstrings inside `IEEE738Equations` must fully qualify `@ref` links to names in the main
module (e.g. `` [`ConductorRating.IEEE738`](@ref) ``).

## Tests

- Every equation is tested against the worked examples in §4.6 and Annex C, at the
  precision printed there. The examples round intermediate values; chained results need a
  looser `rtol`, with a comment saying why.
- Run each worked example with both SI and US-unit inputs.
- Test that invalid or ambiguous inputs throw (`@test_throws`).
- Compare temperatures as plain °C numbers (`ustrip(u"°C", T) ≈ 97.5 atol = 0.05`):
  Unitful's `≈` does not apply `atol` correctly to °C quantities.
- In keyword calls that use the shorthand `f(; x)`, keep the `;`: without it `x` is
  passed positionally.
- Run the suite with `julia --project -e 'using Pkg; Pkg.test()'`.
- Docs build: `julia --project=docs docs/make.jl`. The README validation table is a copy
  of the docs table (`docs/src/validation.md`); regenerate it when results change.

## AI disclosure log

After each exchange with the user, append to `AI_LOG.md`:

- date (YYYY-MM-DD), tool, and model
- the user's prompt, verbatim
- a short summary of what the agent did, including anything done that was not asked for
- ideas or design choices that originated with the agent
- files created or changed

Never edit earlier entries.
