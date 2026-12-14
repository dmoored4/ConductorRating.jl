# How the rating changes with each uncertain input, for the Sensitivity plot. Both views
# are this GUI's own, not IEEE 738's:
#
# - Sweeps: the rating as one input varies, the others at their entered values, and its
#   slope at the entered value (a central difference). Each input is swept over the 95%
#   range of its widest spread (certainty 0), whatever its certainty, so the slope shows
#   even for an exact input; ε and α over 0 to 1.
# - Shares of the rating's variance over the draws already made: for each input, the
#   variance of the rating's mean given that input, over the variance of the rating (a
#   first-order Sobol index, estimated from the given draws). The mean given the input
#   is a straight line fitted within each of 20 bins of equal count along it: bin means
#   alone understate a curved response, where the outer bins are wide. Emissivity and
#   absorptivity are correlated, so they share one: binned on the combination of the two
#   that best predicts the rating (least squares). What the shares leave is interaction,
#   and noise (about 40 / draws).

const SWEEP_POINTS = 41
const SHARE_BINS = 20

"""
    variance_share(x, y) -> Float64

The share of the variance of `y` explained by `x` alone: the variance of the mean of
`y` given `x`, a straight line fitted to `y` in each of `SHARE_BINS` bins of equal count
along `x` (at least 20 points each), over the variance of `y`.
"""
function variance_share(x, y)
    n = length(y)
    total = var(y; corrected = false)
    total > 0 || return 0.0
    fitted = similar(y, Float64)
    for g in Iterators.partition(sortperm(x), cld(n, clamp(n ÷ 20, 1, SHARE_BINS)))
        X = [ones(length(g)) x[g]]
        fitted[g] = X * (X \ y[g])
    end
    return var(fitted; corrected = false) / total
end

"""
    sensitivity(study, line, case, draws, ratings) -> (; inputs, shares, spread)

`inputs`: for air temperature (°C), wind speed (m/s), wind angle (°), emissivity and
absorptivity, its sweep `xs` and the `ratings` there (A), the `entered` value, its 95%
range (`range95`, the same value twice when exact) and the `slope` at the entered value,
in A per `per` (`per_text` names it). `shares`: the share of the variance of `ratings`
due to the air temperature, the wind speed, the wind angle and the surface (ε and α
together), each 0 for an exact input. `spread`: whether the ratings vary at all.
"""
function sensitivity(study, line, case, draws, ratings)
    x0 = [ustrip(u"°C", case.air_temperature), ustrip(u"m/s", case.wind_speed),
        ustrip(u"°", case.wind_angle), line.emissivity, line.absorptivity]
    T, V, φ, ε, α = x0
    rate(i, v) = rating_at(study, line, case, (j == i ? v : x0[j] for j in 1:5)...)
    certainty = (case.air_temperature_certainty, case.wind_speed_certainty,
        case.wind_angle_certainty, line.surface_certainty, line.surface_certainty)
    dT = Z95 * air_temperature_sd(certainty[1])
    dV = Z95 * wind_speed_log_sd(certainty[2])
    dφ = min(Z95 * wind_angle_sd(certainty[3]), 180)
    ds = Z95 * surface_log_odds_sd(certainty[4])
    surface_range(x) = ds == 0 || !(0 < x < 1) ? (x, x) :
        (logistic(logit(x) - ds), logistic(logit(x) + ds))
    widest(key) = Z95 * getfield(WIDEST_SPREAD, key)
    specs = [
        (; key = :air_temperature, label = "Air temperature",
            xs = range(T - widest(:air_temperature), T + widest(:air_temperature);
                length = SWEEP_POINTS),
            range95 = (T - dT, T + dT), step = 1.0, bounds = (-Inf, Inf), per = 1.0,
            per_text = "K"),
        (; key = :wind_speed, label = "Wind speed",
            xs = V > 0 ? V .* exp.(range(-widest(:wind_speed), widest(:wind_speed);
                length = SWEEP_POINTS)) : range(0, 2; length = SWEEP_POINTS),
            range95 = (V * exp(-dV), V * exp(dV)), step = V > 0 ? 0.05V : 0.01,
            bounds = (0.0, Inf), per = 1.0, per_text = "m/s"),
        (; key = :wind_angle, label = "Wind angle to the line",
            xs = range(φ - 180, φ + 180; length = 73), range95 = (φ - dφ, φ + dφ),
            step = 1.0, bounds = (-Inf, Inf), per = 10.0, per_text = "10°"),
        (; key = :emissivity, label = "Emissivity ε",
            xs = range(0, 1; length = SWEEP_POINTS),
            range95 = surface_range(ε), step = 0.01, bounds = (0.0, 1.0), per = 0.1,
            per_text = "0.1"),
        (; key = :absorptivity, label = "Absorptivity α",
            xs = range(0, 1; length = SWEEP_POINTS), range95 = surface_range(α),
            step = 0.01, bounds = (0.0, 1.0), per = 0.1, per_text = "0.1"),
    ]
    inputs = map(enumerate(specs)) do (i, spec)
        a = max(x0[i] - spec.step, first(spec.bounds))
        b = min(x0[i] + spec.step, last(spec.bounds))
        slope = (rate(i, b) - rate(i, a)) / (b - a) * spec.per
        (; spec..., ratings = [rate(i, x) for x in spec.xs], entered = x0[i], slope)
    end
    share(i, x) = certainty[i] == 10 ? 0.0 : variance_share(x, ratings)
    surface = if certainty[4] == 10
        0.0
    else
        X = [draws.emissivity draws.absorptivity ones(length(ratings))]
        b = X \ ratings
        variance_share(X[:, 1:2] * b[1:2], ratings)
    end
    shares = (; air_temperature = share(1, draws.air_temperature),
        wind_speed = share(2, draws.wind_speed), wind_angle = share(3, draws.wind_angle),
        surface)
    return (; inputs, shares, spread = var(ratings; corrected = false) > 0)
end
