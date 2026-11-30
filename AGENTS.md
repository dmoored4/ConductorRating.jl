# Agent guidance for IEEE738.jl

IEEE738.jl implements IEEE Std 738-2023, *Calculating the Current-Temperature
Relationship of Bare Overhead Conductors*, in Julia. This is an implementation and
consistency problem, not a computational one. When goals conflict, rank them:

1. Fidelity to the standard
2. Errors on ambiguous or invalid input
3. Readability: code that can be read side by side with the standard
4. Concision
5. Performance (last; every calculation here is cheap)

## Scope (v0.1)

- In: the §4.4 equations needed for steady state; steady-state thermal rating (Eq. 2);
  steady-state conductor temperature for a given current (§4.1.2); a conductor library.
- Out for now: transient and dynamic cases (§4.2, §4.3, Eqs. 3–5, 34), Annex C, Annex F.
- Solar has two methods. The IEEE 738 method (Eqs. 24–32) is the reference and is tested
  pass/fail against §4.6.1. The SolarPosition.jl method (a package extension) supplies sun
  position from a DateTime and location and is reported beside it for comparison only.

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
- Anything beyond the standard (cloud factors, measured irradiance, a more accurate sun
  position, precipitation cooling) is opt-in, explicitly named, and documented as
  non-standard. Section 4.5 requires such effects to be stated.
- Where a worked example disagrees with its equation, follow the equation and record the
  discrepancy in a comment next to the test.

## Units (Unitful)

- Every dimensional input is a `Unitful.Quantity`, in any compatible unit. A plain
  number given for a dimensional input must throw an error.
- Pattern: convert each input at the top of the function to the SI unit printed next to
  the equation, evaluate the equation verbatim, attach the output unit. Do not carry
  units through empirical curve fits. Illustrative:

  ```julia
  function natural_convection(; air_density, diameter, surface_temperature, air_temperature)
      ρf = ustrip(u"kg/m^3", air_density)
      D0 = ustrip(u"m", diameter)
      ΔT = ustrip(u"K", surface_temperature - air_temperature)
      return 3.645 * ρf^0.5 * D0^0.75 * ΔT^1.25 * u"W/m"  # Eq. (7)
  end
  ```

- Angles: `ustrip(u"°", 90)` silently treats `90` as radians. Every angle input must be
  checked explicitly to be a quantity with angle units.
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
  `struct Conductor{L,E} diameter::L; emissivity::E; ... end`.
- Functions are scalar. Users broadcast with `.` or loop; do not write vectorized
  methods. Structs that are passed whole define `Base.broadcastable(x::T) = Ref(x)`.
- Keyword arguments are not broadcast over by `.`. Keep inputs that users sweep (weather,
  temperatures, times) out of keyword arguments, or bundle them.
- Constructors, and functions with more than one argument, take keyword arguments only,
  so arguments with the same units (e.g. `Ts` and `Ta`) cannot be swapped silently. The
  exceptions are the problem-level functions (`heat_balance`, `steady_state_rating`,
  `steady_state_temperature`, `solar_heat_gain(line, sun)`): their positional arguments
  have distinct types, and they must broadcast.
- No default values for physical properties (diameter, emissivity, absorptivity,
  elevation, resistance, mass). No module-level constants computed from assumed inputs.
  No global mutable state.
- Throw `ArgumentError` or `DomainError` with a message that says what was received and
  what was expected. Prefer an error over a silent guess, clamp, fold, or extrapolation.
- Signatures, keyword names, and struct fields use descriptive names (`air_temperature`,
  `wind_speed`, `diameter`). Inside function bodies, name local variables after the
  standard's symbols (`Ts`, `Ta`, `D0`, `ρf`, `μf`, `kf`, `NRe`, `Kangle`, `Hc`, `Zc`,
  `Qse`, ...) so the equations read against the PDF.
- Conductor library: every value cites its source (document, table, edition) in a
  comment. Never fill in a value from memory. Properties that depend on surface condition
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
q_{cn} = 3.645 \\, \\rho_f^{0.5} \\, D_0^{0.75} \\, (T_s - T_a)^{1.25}
```

# Arguments
- `air_density` (``ρ_f``): air density at the film temperature (mass/volume), Eq. (15)
- `diameter` (``D_0``): conductor outside diameter (length)
- `surface_temperature` (``T_s``), `air_temperature` (``T_a``)

Returns power per unit length in W/m.
"""
````

Comments explain why (a choice, an erratum, a clamp the standard requires), not what.

## Tests

- Every equation is tested against the worked examples in §4.6 and Annex C, at the
  precision printed there. The examples round intermediate values; chained results need a
  looser `rtol`, with a comment saying why.
- Run each worked example with both SI and US-unit inputs.
- The docs include a side-by-side table for §4.6.1, computed at docs build time: printed
  value, IEEE 738 method, SolarPosition.jl method. Only the IEEE 738 method is pass/fail.
- Test that invalid or ambiguous inputs throw (`@test_throws`).
- Compare temperatures as plain °C numbers (`ustrip(u"°C", T) ≈ 97.5 atol = 0.05`):
  Unitful's `≈` does not apply `atol` correctly to °C quantities.
- Docs build: `julia --project=docs docs/make.jl`. The README validation table is a copy
  of the docs table; regenerate it when results change.
- Run the suite with `julia --project -e 'using Pkg; Pkg.test()'`.

## AI disclosure log

After each exchange with the user, append to `AI_LOG.md`:

- date (YYYY-MM-DD), tool, and model
- the user's prompt, verbatim
- a short summary of what the agent did, including anything done that was not asked for
- ideas or design choices that originated with the agent
- files created or changed

Never edit earlier entries.
