# IEEE 738-2023 §4.6.1, steady-state thermal rating of Drake ACSR at 100 °C.
#
# Expected values are as printed in the standard. Unless a comment says otherwise,
# rtol = 1e-3 matches their four significant figures. Two choices make some values
# differ slightly from the printed ones:
# - The °C to K conversion in Eqs. (13) and (21) uses 273.15 (via Unitful), not 273.
# - Intermediate values are not rounded; the printed example rounds them before reuse.

Ts = 100u"°C"
Ta = 40u"°C"
D0 = 28.14u"mm"

@testset "§4.6.1.2 air properties" begin
    Tfilm = E.film_temperature(surface_temperature = Ts, air_temperature = Ta)
    @test Tfilm == 70u"°C"
    @test E.air_density(elevation = 0u"m", film_temperature = Tfilm) ≈ 1.029u"kg/m^3" rtol = 1e-3
    @test E.air_viscosity(Tfilm) ≈ 2.043e-5u"kg/(m*s)" rtol = 1e-3
    @test E.air_thermal_conductivity(Tfilm) ≈ 0.02945u"W/(m*K)" rtol = 1e-3
end

@testset "§4.6.1.3 convective heat loss" begin
    Tfilm = E.film_temperature(surface_temperature = Ts, air_temperature = Ta)
    ρf = E.air_density(elevation = 0u"m", film_temperature = Tfilm)
    μf = E.air_viscosity(Tfilm)
    kf = E.air_thermal_conductivity(Tfilm)

    @test E.natural_convection(air_density = ρf, diameter = D0, surface_temperature = Ts,
                               air_temperature = Ta) ≈ 42.42u"W/m" rtol = 1e-3

    # The standard computes 865 from ρf and μf rounded to four figures.
    NRe = E.reynolds_number(diameter = D0, air_density = ρf, wind_speed = 0.61u"m/s",
                            air_viscosity = μf)
    @test NRe ≈ 865 rtol = 2e-3

    @test E.wind_direction_factor(90u"°") ≈ 1

    # The example's symbolic line for Eq. (9) shows 1.05 in place of 1.01; its numeric
    # substitution uses 1.01, as Eq. (9) does.
    qc1 = E.forced_convection_low_reynolds(wind_direction_factor = 1, reynolds_number = NRe,
        air_thermal_conductivity = kf, surface_temperature = Ts, air_temperature = Ta)
    @test qc1 ≈ 82.10u"W/m" rtol = 1e-3

    qc2 = E.forced_convection_high_reynolds(wind_direction_factor = 1, reynolds_number = NRe,
        air_thermal_conductivity = kf, surface_temperature = Ts, air_temperature = Ta)
    @test qc2 ≈ 77.06u"W/m" rtol = 1e-3

    qc = E.convective_heat_loss(diameter = D0, surface_temperature = Ts, air_temperature = Ta,
                                wind_speed = 0.61u"m/s", wind_angle = 90u"°",
                                elevation = 0u"m")
    @test qc == qc1
end

@testset "§4.6.1.4 radiated heat loss" begin
    # 273.15 instead of 273 raises qr by about 0.12%.
    qr = E.radiated_heat_loss(diameter = D0, emissivity = 0.8, surface_temperature = Ts,
                              air_temperature = Ta)
    @test qr ≈ 39.11u"W/m" rtol = 2e-3
end

@testset "§4.6.1.5 solar heat gain" begin
    δ = E.solar_declination(161)
    @test δ ≈ 23.0u"°" atol = 0.05u"°"

    ω = E.hour_angle(11u"hr")
    @test ω == -15u"°"

    Hc = E.solar_altitude(latitude = 30u"°", declination = δ, hour_angle = ω)
    @test Hc ≈ 74.9u"°" atol = 0.05u"°"

    # The example computes χ with δ rounded to 23.0°, giving -2.24; unrounded δ gives -2.248.
    χ = E.solar_azimuth_variable(latitude = 30u"°", declination = δ, hour_angle = ω)
    @test χ ≈ -2.24 rtol = 5e-3
    @test E.solar_azimuth_constant(ω, χ) == 180u"°"

    Zc = E.solar_azimuth(latitude = 30u"°", declination = δ, hour_angle = ω)
    @test Zc ≈ 114u"°" atol = 0.5u"°"

    Qs = E.solar_heat_intensity(Hc; atmosphere = :clear)
    @test Qs ≈ 1027u"W/m^2" rtol = 1e-3

    @test E.solar_elevation_factor(0u"m") == 1

    θ = E.solar_incidence_angle(solar_altitude = Hc, solar_azimuth = Zc, line_azimuth = 90u"°")
    @test θ ≈ 76.2u"°" atol = 0.05u"°"

    qs = E.solar_heat_gain(absorptivity = 0.8, heat_intensity = Qs, incidence_angle = θ,
                           diameter = D0)
    @test qs ≈ 22.45u"W/m" rtol = 1e-3

    @test sun_position(IEEE738(), DRAKE_SPAN, EXAMPLE_TIME) == (altitude = Hc, azimuth = Zc)
    @test ConductorRating.solar_heat_gain(IEEE738(), DRAKE_SPAN, EXAMPLE_TIME) ≈ qs
end

@testset "§4.6.1.6 resistance at 100 °C" begin
    @test conductor_resistance(IEEE738(), DRAKE, 100u"°C") ≈ 9.391e-5u"Ω/m" rtol = 1e-3
end

@testset "§4.6.1.7 steady-state thermal rating" begin
    terms = heat_balance(IEEE738(), DRAKE_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME, Ts)
    @test terms.convective_heat_loss ≈ 82.10u"W/m" rtol = 1e-3
    @test terms.radiated_heat_loss ≈ 39.11u"W/m" rtol = 2e-3
    @test terms.solar_heat_gain ≈ 22.45u"W/m" rtol = 1e-3
    @test terms.resistance ≈ 9.391e-5u"Ω/m" rtol = 1e-3

    rating = steady_state_rating(IEEE738(), DRAKE_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME, Ts)
    @test rating ≈ 1025u"A" rtol = 1e-3
end

@testset "§4.6.1 with US customary inputs" begin
    # The same example with the inputs the standard gives in US units. Results are
    # compared with the printed US values. The printed US values come from rounded
    # intermediates of their own (e.g. NRe = 863), hence rtol = 2e-3.
    drake_us = Conductor(
        diameter = 1.108u"inch",
        emissivity = 0.8,
        absorptivity = 0.8,
        resistance = (25u"°C" => 2.220e-5u"Ω/ft", 75u"°C" => 2.648e-5u"Ω/ft"),
    )
    span_us = Span(conductor = drake_us, azimuth = 90u"°", latitude = 30u"°",
                   elevation = 0u"ft")
    weather_us = Weather(air_temperature = 40u"°C", wind_speed = 2.0u"ft/s",
                         wind_direction = 0u"°")

    terms = heat_balance(IEEE738(), span_us, weather_us, EXAMPLE_TIME, Ts)
    @test uconvert(u"W/ft", terms.convective_heat_loss) ≈ 25.00u"W/ft" rtol = 2e-3
    @test uconvert(u"W/ft", terms.radiated_heat_loss) ≈ 11.94u"W/ft" rtol = 2e-3
    @test uconvert(u"W/ft", terms.solar_heat_gain) ≈ 6.843u"W/ft" rtol = 2e-3
    @test uconvert(u"Ω/ft", terms.resistance) ≈ 2.862e-5u"Ω/ft" rtol = 2e-3

    @test steady_state_rating(IEEE738(), span_us, weather_us, EXAMPLE_TIME, Ts) ≈
          1025u"A" rtol = 2e-3
end
