# Uncertain inputs: each has a certainty from 0 (low) to 10 (exact), set with a slider.
# The certainty scales the spread of a distribution chosen to suit the input; the value
# entered is its center (mean or median). These distributions and their widest spreads
# are choices of this GUI, not of IEEE 738.
#
#   air temperature   normal, mean T, standard deviation up to 8 K
#   wind speed        lognormal, median V, log standard deviation up to 0.8
#                     (never negative, and skewed: calm spells and gusts)
#   wind angle        wrapped normal on the circle, mean φ, standard deviation up to
#                     120° (at certainty 0 the density varies by less than a factor
#                     of 1.3 around the circle: close to any direction)
#   emissivity and    logit-normal (normal in log(x / (1 - x)), so always between 0 and
#   absorptivity      1), median ε and α, log-odds standard deviation up to 1.5 (at
#                     certainty 0, a 95% range of 0.05 to 0.95). IEEE 738 §5.4 gives no
#                     distribution: this spread is a judgment, wide enough to cover its
#                     values, one certainty for both; their log-odds are correlated by
#                     the study's correlation (§5.4: α is generally a little above ε)
#
# The weather and the surface are independent of each other, and the three weather
# inputs of each other. Every sample is five standard normal draws from the study's
# seed: three for the weather, two for the surface. Every weather case and every line
# uses the same draws, so scenarios differ by their inputs, not by chance.

const WIDEST_SPREAD = (; air_temperature = 8.0, wind_speed = 0.8, wind_angle = 120.0,
    surface = 1.5)

spread(certainty) = (10 - certainty) / 10

# The standard deviation (K, log, °) of each input at a certainty.
air_temperature_sd(c) = WIDEST_SPREAD.air_temperature * spread(c)
wind_speed_log_sd(c) = WIDEST_SPREAD.wind_speed * spread(c)
wind_angle_sd(c) = WIDEST_SPREAD.wind_angle * spread(c)
surface_log_odds_sd(c) = WIDEST_SPREAD.surface * spread(c)

logit(x) = log(x / (1 - x))
logistic(y) = 1 / (1 + exp(-y))

const Z95 = 1.959963984540054   # the 97.5% point of the standard normal

"""
    certainty_range(key, value, certainty) -> String

The 95% range of an uncertain input, in the unit it was entered in: shown next to its
slider and in the report. `value` is the quantity entered; for the surface, the
emissivity and absorptivity entered, `(ε, α)`.
"""
function certainty_range(key, value, certainty)
    certainty == 10 && return "exact"
    fmt(x) = format_number(round(x; sigdigits = 3))
    if key == "surface_certainty"
        all(x -> 0 < x < 1, value) || return "needs ε and α above 0 and below 1"
        ds = Z95 * surface_log_odds_sd(certainty)
        r(x) = "$(fmt(logistic(logit(x) - ds))) to $(fmt(logistic(logit(x) + ds)))"
        return "95%: ε $(r(value[1])), α $(r(value[2]))"
    end
    unit = unit_text(Unitful.unit(value))
    if key == "air_temperature_certainty"
        T = ustrip(u"°C", value)
        d = Z95 * air_temperature_sd(certainty)
        u = Unitful.unit(value)
        lo, hi = ustrip(u, (T - d) * u"°C"), ustrip(u, (T + d) * u"°C")
        return "95%: $(fmt(lo)) to $(fmt(hi)) $(unit)"
    elseif key == "wind_speed_certainty"
        V = ustrip(value)
        V > 0 || return "needs a wind speed above 0"
        f = exp(Z95 * wind_speed_log_sd(certainty))
        return "95%: $(fmt(V / f)) to $(fmt(V * f)) $(unit)"
    elseif key == "wind_angle_certainty"
        d = Z95 * wind_angle_sd(certainty)
        d >= 180 && return "95%: any direction"
        φ = ustrip(u"°", value)
        return "95%: $(fmt(φ - d))° to $(fmt(φ + d))°"
    end
    throw(ArgumentError("no uncertainty for $(repr(key))"))
end

"""
    standard_draws(n, seed) -> Matrix

The study's random numbers: `n` samples (columns) of five independent standard normal
draws (rows 1–3 for the weather, 4–5 for the surface).
"""
standard_draws(n, seed) = randn(Random.Xoshiro(seed), 5, n)

"""
    weather_samples(case, z) -> (; air_temperature, wind_speed, wind_angle)

The draws of the weather case's uncertain inputs from the standard draws `z`, as plain
numbers in °C, m/s and degrees (the wind angle in [0°, 360°)). With every certainty at
10, all draws are the entered values.
"""
function weather_samples(case, z)
    T = ustrip(u"°C", case.air_temperature)
    V = ustrip(u"m/s", case.wind_speed)
    φ = ustrip(u"°", case.wind_angle)
    σV = wind_speed_log_sd(case.wind_speed_certainty)
    if V <= 0 && σV > 0
        throw(ArgumentError("$(case.name): a wind speed of 0 cannot be uncertain " *
            "(its spread is a factor of the speed); give a speed above 0, or set " *
            "Wind speed certainty to 10 (exact)"))
    end
    σT = air_temperature_sd(case.air_temperature_certainty)
    return (; air_temperature = T .+ σT .* z[1, :],
        wind_speed = V .* exp.(σV .* z[2, :]),
        wind_angle = mod.(φ .+ wind_angle_sd(case.wind_angle_certainty) .* z[3, :], 360))
end

"""
    surface_samples(line, z, correlation) -> (; emissivity, absorptivity)

The draws of the line's emissivity and absorptivity from the standard draws `z`: each
logit-normal about the value entered, by the line's surface certainty, their log-odds
correlated by `correlation`. At certainty 10, all draws are the entered values.
"""
function surface_samples(line, z, correlation)
    ε, α = line.emissivity, line.absorptivity
    σ = surface_log_odds_sd(line.surface_certainty)
    n = size(z, 2)
    σ == 0 && return (; emissivity = fill(ε, n), absorptivity = fill(α, n))
    all(x -> 0 < x < 1, (ε, α)) || throw(ArgumentError("$(line.name): an emissivity " *
        "or absorptivity of 0 or 1 cannot be uncertain (its spread is on the log-odds " *
        "scale); give values above 0 and below 1, or set the surface's Certainty to " *
        "10 (exact)"))
    ρ = correlation
    zε = z[4, :]
    zα = ρ .* zε .+ sqrt(1 - ρ^2) .* z[5, :]
    return (; emissivity = logistic.(logit(ε) .+ σ .* zε),
        absorptivity = logistic.(logit(α) .+ σ .* zα))
end
