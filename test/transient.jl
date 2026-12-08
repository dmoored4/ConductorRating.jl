# IEEE 738-2023 §4.6.3–4.6.5: transient and dynamic temperature of Drake ACSR, with the
# conductor, weather and sun of §4.6.1. Temperature changes are printed to 0.01 °C.
#
# Misprints in these examples; the tests follow the equations:
# - §4.6.3 computes mCp "in accordance with Equation (33)"; it is Eq. (34).
# - §4.6.3, second US step: the substitution uses R = 2.862e-5 Ω/ft and qc = 12.12 W/ft.
#   The values listed just above it, 2.864e-5 Ω/ft and 25.12 W/ft, give the printed
#   0.27 °C; the substituted ones give 0.60 °C.
# - §4.6.5, US step: the substitution divides by 1310, the SI mCp. The US mCp of
#   399.1 J/(ft⋅°C) gives the printed -1.77 °C.
# - §4.6.5 gives qs in W/m² (W/ft²); a heat gain per unit length is in W/m (W/ft).

mCp = TRANSIENT_DRAKE.heat_capacity

@testset "§4.6.3 heat capacity, Eq. (34)" begin
    @test mCp ≈ 1310u"J/(m*K)" rtol = 1e-3
    mCp_us = E.heat_capacity((0.3445u"lb/ft" => 216u"J/(lb*K)",
                              0.7499u"lb/ft" => 433u"J/(lb*K)"))
    @test uconvert(u"J/(ft*K)", mCp_us) ≈ 399.1u"J/(ft*K)" rtol = 1e-3
end

@testset "§4.6.3 transient temperature, Eq. (5)" begin
    # The first two 10 s steps after the current steps from 1025 A to 1200 A, with the
    # printed heat terms.
    first_step = (heat_capacity = 1310u"J/(m*K)", resistance = 9.391e-5u"Ω/m",
                  current = 1200u"A", solar_heat_gain = 22.45u"W/m",
                  convective_heat_loss = 82.10u"W/m", radiated_heat_loss = 39.11u"W/m")
    ΔT = E.temperature_change(; first_step..., time_step = 10u"s")
    @test ΔT ≈ 0.28u"K" atol = 0.005u"K"
    @test E.temperature_rate(; first_step...) * 10u"s" ≈ ΔT
    @test E.temperature_change(heat_capacity = 1310u"J/(m*K)", resistance = 9.398e-5u"Ω/m",
        current = 1200u"A", solar_heat_gain = 22.45u"W/m",
        convective_heat_loss = 82.47u"W/m", radiated_heat_loss = 39.34u"W/m",
        time_step = 10u"s") ≈ 0.27u"K" atol = 0.005u"K"

    # US units; the second step uses the listed values (see the misprints above).
    @test E.temperature_change(heat_capacity = 399.1u"J/(ft*K)",
        resistance = 2.862e-5u"Ω/ft", current = 1200u"A", solar_heat_gain = 6.843u"W/ft",
        convective_heat_loss = 25.00u"W/ft", radiated_heat_loss = 11.94u"W/ft",
        time_step = 10u"s") ≈ 0.28u"K" atol = 0.005u"K"
    @test E.temperature_change(heat_capacity = 399.1u"J/(ft*K)",
        resistance = 2.864e-5u"Ω/ft", current = 1200u"A", solar_heat_gain = 6.843u"W/ft",
        convective_heat_loss = 25.12u"W/ft", radiated_heat_loss = 12.01u"W/ft",
        time_step = 10u"s") ≈ 0.27u"K" atol = 0.005u"K"

    # The same steps computed from the conductor. 100.55 °C is 100 °C plus the two
    # printed steps, each rounded to 0.01 °C.
    T10 = transient_temperature(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME,
                                1200u"A", 100u"°C", 10u"s")
    @test ustrip(u"°C", T10) ≈ 100.28 atol = 0.005
    terms = heat_balance(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME, T10)
    @test terms.convective_heat_loss ≈ 82.47u"W/m" rtol = 1e-3
    @test terms.radiated_heat_loss ≈ 39.34u"W/m" rtol = 2e-3  # 273.15, as in §4.6.1
    @test terms.resistance ≈ 9.398e-5u"Ω/m" rtol = 1e-3
    T20 = transient_temperature(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME,
                                1200u"A", 100u"°C", 20u"s")
    @test ustrip(u"°C", T20) ≈ 100.55 atol = 0.01

    # Held long enough, the conductor reaches the steady-state temperature of 119.6 °C.
    T3h = transient_temperature(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME,
                                1200u"A", 100u"°C", 3u"hr")
    @test ustrip(u"°C", T3h) ≈ 119.6 atol = 0.05
    Tss = steady_state_temperature(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME,
                                   1200u"A")
    @test ustrip(u"°C", T3h) ≈ ustrip(u"°C", Tss) atol = 1e-4
end

@testset "§4.6.4 transient thermal rating" begin
    # 1312 A takes the conductor from 100 °C to 125 °C in 15 min. The current is printed
    # to 1 A; half an ampere changes the final temperature by about 0.05 °C.
    T = transient_temperature(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME,
                              1312u"A", 100u"°C", 15u"minute")
    @test ustrip(u"°C", T) ≈ 125 atol = 0.05
    I = transient_rating(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME,
                         125u"°C", 100u"°C", 15u"minute")
    @test ustrip(u"A", I) ≈ 1312 atol = 0.5

    # US inputs. §4.6.3 gives R(200 °C) in SI units only.
    drake_us = Conductor(
        diameter = 1.108u"inch",
        emissivity = 0.8,
        absorptivity = 0.8,
        resistance = (25u"°C" => 2.220e-5u"Ω/ft", 75u"°C" => 2.648e-5u"Ω/ft",
                      200u"°C" => 1.220e-4u"Ω/m"),
        heat_capacity = E.heat_capacity((0.3445u"lb/ft" => 216u"J/(lb*K)",
                                         0.7499u"lb/ft" => 433u"J/(lb*K)")),
    )
    span_us = Span(conductor = drake_us, azimuth = 90u"°", latitude = 30u"°",
                   elevation = 0u"ft")
    weather_us = Weather(air_temperature = 104u"°F", wind_speed = 2.0u"ft/s",
                         wind_direction = 0u"°")
    T_us = transient_temperature(IEEE738(), span_us, weather_us, EXAMPLE_TIME, 1312u"A",
                                 212u"°F", 0.25u"hr")
    @test ustrip(u"°C", T_us) ≈ 125 atol = 0.05
    I_us = transient_rating(IEEE738(), span_us, weather_us, EXAMPLE_TIME, 257u"°F",
                            212u"°F", 0.25u"hr")
    @test ustrip(u"A", I_us) ≈ 1312 atol = 0.5
end

@testset "Transient rating" begin
    rating(duration) = transient_rating(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER,
                                        EXAMPLE_TIME, 125u"°C", 100u"°C", duration)
    # The current it returns brings the conductor to the maximum temperature.
    @test ustrip(u"°C", transient_temperature(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER,
        EXAMPLE_TIME, rating(30u"minute"), 100u"°C", 30u"minute")) ≈ 125 atol = 1e-6
    # Shorter times allow more current; given long enough, the conductor settles, and the
    # rating is the steady-state rating.
    @test rating(5u"minute") > rating(15u"minute") > rating(1u"hr")
    @test rating(5u"hr") ≈ steady_state_rating(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER,
                                               EXAMPLE_TIME, 125u"°C") rtol = 1e-6

    # A rating up to 100 °C needs no R(200 °C) (Eq. 33), even though trial currents above
    # the rating heat the conductor past 100 °C.
    drake = Conductor(; diameter = DRAKE.diameter, emissivity = 0.8, absorptivity = 0.8,
                      resistance = DRAKE.resistance, heat_capacity = mCp)
    span = Span(conductor = drake, azimuth = 90u"°", latitude = 30u"°", elevation = 0u"m")
    I = transient_rating(IEEE738(), span, EXAMPLE_WEATHER, EXAMPLE_TIME, 100u"°C",
                         75u"°C", 15u"minute")
    @test ustrip(u"°C", transient_temperature(IEEE738(), span, EXAMPLE_WEATHER,
        EXAMPLE_TIME, I, 75u"°C", 15u"minute")) ≈ 100 atol = 1e-6
    @test I == transient_rating(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME,
                                100u"°C", 75u"°C", 15u"minute")
    # Above 100 °C it is needed.
    @test_throws ArgumentError transient_rating(IEEE738(), span, EXAMPLE_WEATHER,
                                                EXAMPLE_TIME, 125u"°C", 100u"°C",
                                                15u"minute")
end

@testset "§4.6.5 dynamic temperature" begin
    # Midnight, air at 25 °C, wind 2.1 m/s at 62° to the East-West line, 678 A.
    weather = Weather(air_temperature = 25u"°C", wind_speed = 2.1u"m/s",
                      wind_direction = 28u"°")
    midnight = SolarTime(day_of_year = 161, solar_time = 0u"hr")
    terms = heat_balance(IEEE738(), TRANSIENT_SPAN, weather, midnight, 50u"°C")
    @test terms.convective_heat_loss ≈ 63.31u"W/m" rtol = 1e-3
    # 273.15 instead of 273 raises qr by 0.15% at these temperatures.
    @test terms.radiated_heat_loss ≈ 12.01u"W/m" rtol = 2e-3
    @test terms.solar_heat_gain == 0u"W/m"
    @test terms.resistance ≈ 7.986e-5u"Ω/m" rtol = 1e-3

    # The example's single 60 s step, for illustration; §4.2.1 asks for 10 s or less.
    @test E.temperature_change(heat_capacity = 1310u"J/(m*K)", resistance = 7.986e-5u"Ω/m",
        current = 678u"A", solar_heat_gain = 0u"W/m", convective_heat_loss = 63.31u"W/m",
        radiated_heat_loss = 12.01u"W/m", time_step = 60u"s") ≈ -1.77u"K" atol = 0.005u"K"
    @test E.temperature_change(heat_capacity = 399.1u"J/(ft*K)",
        resistance = 2.434e-5u"Ω/ft", current = 678u"A", solar_heat_gain = 0u"W/ft",
        convective_heat_loss = 19.29u"W/ft", radiated_heat_loss = 3.670u"W/ft",
        time_step = 60u"s") ≈ -1.77u"K" atol = 0.005u"K"
    ΔT = E.temperature_change(; heat_capacity = mCp, terms.resistance, current = 678u"A",
        terms.solar_heat_gain, terms.convective_heat_loss, terms.radiated_heat_loss,
        time_step = 60u"s")
    @test 50 + ustrip(u"K", ΔT) ≈ 48.23 atol = 0.005

    # A time series is a chain of intervals: two 10 s samples equal one 20 s interval.
    samples = accumulate(1:2; init = 100.0u"°C") do T, _
        transient_temperature(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME,
                              1200u"A", T, 10u"s")
    end
    @test samples[2] == transient_temperature(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER,
                                              EXAMPLE_TIME, 1200u"A", 100u"°C", 20u"s")
    @inferred transient_temperature(IEEE738(), TRANSIENT_SPAN, weather, midnight, 678u"A",
                                    50.0u"°C", 1u"s")
end

@testset "Conductor below the air temperature (not part of IEEE 738)" begin
    # A de-energized line at midnight, after the air warms from 25 °C to 26 °C, starts at
    # the air temperature and, with no heat in or out, stays there.
    warmer = Weather(air_temperature = 26u"°C", wind_speed = 2.1u"m/s",
                     wind_direction = 28u"°")
    midnight = SolarTime(day_of_year = 161, solar_time = 0u"hr")
    T = transient_temperature(IEEE738(), TRANSIENT_SPAN, warmer, midnight, 0u"A", 25u"°C",
                              1u"minute")
    @test ustrip(u"°C", T) == 26
    # With current, it heats up from the air temperature.
    @test transient_temperature(IEEE738(), TRANSIENT_SPAN, warmer, midnight, 678u"A",
                                25u"°C", 1u"minute") ==
          transient_temperature(IEEE738(), TRANSIENT_SPAN, warmer, midnight, 678u"A",
                                26u"°C", 1u"minute")
    # The steady-state functions still need the conductor at least as warm as the air.
    @test_throws DomainError heat_balance(IEEE738(), TRANSIENT_SPAN, warmer, midnight,
                                          25u"°C")
end

@testset "Time steps" begin
    @test transient_temperature(IEEE738(), TRANSIENT_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME,
                                1200u"A", 100u"°C", 0u"s") == 100u"°C"
    # Equal steps no longer than `time_step`; 0.1 h is 36 steps of 10 s, not 37 after
    # floating-point rounding.
    @test ConductorRating.equal_time_steps(15u"s", 10u"s") == (2, 7.5u"s")
    @test first(ConductorRating.equal_time_steps(0.1u"hr", 10u"s")) == 36
end
