rating = steady_state_rating(DRAKE_LINE, EXAMPLE_WEATHER, EXAMPLE_SUN, 100u"°C")

@testset "Any compatible units give the same answer" begin
    drake_mixed = Conductor(
        diameter = 2.814u"cm",
        emissivity = 0.8,
        absorptivity = 0.8,
        resistance = (298.15u"K" => 0.07283u"Ω/km", 167u"°F" => 8.688e-5u"Ω/m"),
    )
    line = OverheadLine(conductor = drake_mixed, azimuth = π / 2 * u"rad", elevation = 0u"ft")
    weather = Weather(air_temperature = 104u"°F", wind_speed = 2.196u"km/hr",
                      wind_angle = 90u"°")
    @test steady_state_rating(line, weather, EXAMPLE_SUN, 212u"°F") ≈ rating rtol = 1e-9
end

@testset "Broadcasting" begin
    weathers = [Weather(air_temperature = T, wind_speed = 0.61u"m/s", wind_angle = 90u"°")
                for T in (30u"°C", 40u"°C")]
    ratings = steady_state_rating.(DRAKE_LINE, weathers, EXAMPLE_SUN, 100u"°C")
    @test ratings[2] ≈ rating
    @test ratings[1] > ratings[2]

    @test length(steady_state_rating.(DRAKE_LINE, EXAMPLE_WEATHER, EXAMPLE_SUN,
                                      [90, 100]u"°C")) == 2
    @test I7.wind_direction_factor.([0, 45, 90]u"°")[3] ≈ 1
end

@testset "Wind angle" begin
    @test wind_conductor_angle(wind_direction = 0u"°", line_azimuth = 90u"°") == 90u"°"
    @test wind_conductor_angle(wind_direction = 135u"°", line_azimuth = 90u"°") == 45u"°"
    @test wind_conductor_angle(wind_direction = 270u"°", line_azimuth = 90u"°") == 0u"°"
    @test wind_conductor_angle(wind_direction = 340u"°", line_azimuth = 10u"°") == 30u"°"
end

@testset "Zero wind uses natural convection only (§4.4.3)" begin
    args = (diameter = 28.14u"mm", surface_temperature = 100u"°C", air_temperature = 40u"°C")
    still = I7.convective_heat_loss(; args..., wind_speed = 0u"m/s", wind_angle = 90u"°",
                                    elevation = 0u"m")
    ρf = I7.air_density(elevation = 0u"m", film_temperature = 70u"°C")
    @test still == I7.natural_convection(; args..., air_density = ρf)
end

@testset "Atmosphere and non-standard irradiance factor" begin
    industrial = IEEE738Sun(latitude = 30u"°", day_of_year = 161, solar_time = 11u"hr",
                            atmosphere = :industrial)
    cloudy = IEEE738Sun(latitude = 30u"°", day_of_year = 161, solar_time = 11u"hr",
                        irradiance_factor = 0.5)
    qs = I7.solar_heat_gain(DRAKE_LINE, EXAMPLE_SUN)
    @test I7.solar_heat_gain(DRAKE_LINE, industrial) < qs
    @test I7.solar_heat_gain(DRAKE_LINE, cloudy) ≈ qs / 2
end

@testset "Night" begin
    night = IEEE738Sun(latitude = 30u"°", day_of_year = 161, solar_time = 1u"hr")
    @test sun_position(night).altitude == 0u"°"
    @test I7.solar_heat_gain(DRAKE_LINE, night) == 0u"W/m"
end

@testset "Above 100 °C uses R(200 °C) (§4.4.6)" begin
    # R(200 °C) from §4.6.3 of the standard.
    hot_drake = Conductor(
        diameter = 28.14u"mm",
        emissivity = 0.8,
        absorptivity = 0.8,
        resistance = (25u"°C" => 7.283e-5u"Ω/m", 75u"°C" => 8.688e-5u"Ω/m",
                      200u"°C" => 1.220e-4u"Ω/m"),
    )
    @test conductor_resistance(hot_drake, 200u"°C") == 1.220e-4u"Ω/m"
    @test conductor_resistance(hot_drake, 100u"°C") ≈ 9.391e-5u"Ω/m" rtol = 1e-3

    # §4.6.3: at 1200 A the conductor settles at 119.6 °C.
    hot_line = OverheadLine(conductor = hot_drake, azimuth = 90u"°", elevation = 0u"m")
    T = steady_state_temperature(hot_line, EXAMPLE_WEATHER, EXAMPLE_SUN, 1200u"A")
    @test ustrip(u"°C", T) ≈ 119.6 atol = 0.05
end
