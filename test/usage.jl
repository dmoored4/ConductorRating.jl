rating = steady_state_rating(IEEE738(), DRAKE_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME, 100u"°C")

@testset "Any compatible units give the same answer" begin
    drake_mixed = Conductor(
        diameter = 2.814u"cm",
        emissivity = 0.8,
        absorptivity = 0.8,
        resistance = (298.15u"K" => 0.07283u"Ω/km", 167u"°F" => 8.688e-5u"Ω/m"),
    )
    span = Span(conductor = drake_mixed, azimuth = π / 2 * u"rad", latitude = 30u"°",
                elevation = 0u"ft")
    weather = Weather(air_temperature = 104u"°F", wind_speed = 2.196u"km/hr",
                      wind_direction = 0u"°")
    @test steady_state_rating(IEEE738(), span, weather, EXAMPLE_TIME, 212u"°F") ≈
          rating rtol = 1e-9
end

@testset "Broadcasting" begin
    weathers = [Weather(air_temperature = T, wind_speed = 0.61u"m/s", wind_direction = 0u"°")
                for T in (30u"°C", 40u"°C")]
    ratings = steady_state_rating.(IEEE738(), DRAKE_SPAN, weathers, EXAMPLE_TIME, 100u"°C")
    @test ratings[2] ≈ rating
    @test ratings[1] > ratings[2]

    @test length(steady_state_rating.(IEEE738(), DRAKE_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME,
                                      [90, 100]u"°C")) == 2
    @test E.wind_direction_factor.([0, 45, 90]u"°")[3] ≈ 1
end

@testset "Zero wind uses natural convection only (§4.4.3)" begin
    args = (diameter = 28.14u"mm", surface_temperature = 100u"°C", air_temperature = 40u"°C")
    still = E.convective_heat_loss(; args..., wind_speed = 0u"m/s", wind_angle = 90u"°",
                                   elevation = 0u"m")
    ρf = E.air_density(elevation = 0u"m", film_temperature = 70u"°C")
    @test still == E.natural_convection(; args..., air_density = ρf)
end

@testset "Atmosphere and non-standard irradiance factor" begin
    qs = ConductorRating.solar_heat_gain(IEEE738(), DRAKE_SPAN, EXAMPLE_TIME)
    industrial = IEEE738(atmosphere = :industrial)
    cloudy = IEEE738(irradiance_factor = 0.5)
    @test ConductorRating.solar_heat_gain(industrial, DRAKE_SPAN, EXAMPLE_TIME) < qs
    @test ConductorRating.solar_heat_gain(cloudy, DRAKE_SPAN, EXAMPLE_TIME) ≈ qs / 2
end

@testset "Night" begin
    night = SolarTime(day_of_year = 161, solar_time = 1u"hr")
    @test sun_position(IEEE738(), DRAKE_SPAN, night).altitude == 0u"°"
    @test ConductorRating.solar_heat_gain(IEEE738(), DRAKE_SPAN, night) == 0u"W/m"
    # Table 5's A is positive, so the industrial atmosphere needs night set to 0 (§4.4.5).
    industrial = IEEE738(atmosphere = :industrial)
    @test ConductorRating.solar_heat_gain(industrial, DRAKE_SPAN, night) == 0u"W/m"
    @test E.solar_heat_intensity(0u"°"; atmosphere = :industrial) == 0u"W/m^2"
end

@testset "Higher elevation lowers the rating" begin
    high = Span(conductor = DRAKE, azimuth = 90u"°", latitude = 30u"°", elevation = 2500u"m")
    @test steady_state_rating(IEEE738(), high, EXAMPLE_WEATHER, EXAMPLE_TIME, 100u"°C") < rating
end

@static if VERSION >= v"1.11"
    @testset "Public but not exported" begin
        @test Base.ispublic(ConductorRating, :IEEE738Equations)
        @test Base.ispublic(ConductorRating, :span_azimuth)
        @test Base.ispublic(E, :natural_convection)
        @test Base.ispublic(E, :heat_capacity)
        @test !Base.isexported(ConductorRating, :span_azimuth)
    end
end
