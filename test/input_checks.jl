# Ambiguous or invalid inputs throw rather than guess.

resistance = (25u"°C" => 7.283e-5u"Ω/m", 75u"°C" => 8.688e-5u"Ω/m")

@testset "Conductor" begin
    @test_throws ArgumentError Conductor(; diameter = 0.02814, emissivity = 0.8,
                                         absorptivity = 0.8, resistance)
    @test_throws DomainError Conductor(; diameter = -1u"mm", emissivity = 0.8,
                                       absorptivity = 0.8, resistance)
    @test_throws DomainError Conductor(; diameter = 28.14u"mm", emissivity = 1.2,
                                       absorptivity = 0.8, resistance)
    @test_throws DomainError Conductor(; diameter = 28.14u"mm", emissivity = 0.8,
                                       absorptivity = -0.1, resistance)
    @test_throws ArgumentError Conductor(; diameter = 28.14u"mm", emissivity = 0.8,
                                         absorptivity = 0.8,
                                         resistance = 25u"°C" => 7.283e-5u"Ω/m")
    @test_throws ArgumentError Conductor(; diameter = 28.14u"mm", emissivity = 0.8,
                                         absorptivity = 0.8,
                                         resistance = (25 => 7.283e-5u"Ω/m",))
    @test_throws UndefKeywordError Conductor(; diameter = 28.14u"mm", resistance)
end

@testset "OverheadLine and Weather" begin
    @test_throws ArgumentError OverheadLine(conductor = DRAKE, azimuth = 90, elevation = 0u"m")
    @test_throws ArgumentError OverheadLine(conductor = DRAKE, azimuth = 90u"°", elevation = 0)
    @test_throws ArgumentError OverheadLine(conductor = "Drake", azimuth = 90u"°",
                                            elevation = 0u"m")

    # A plain number would be read as radians.
    @test_throws ArgumentError Weather(air_temperature = 40u"°C", wind_speed = 0.61u"m/s",
                                       wind_angle = 90)
    @test_throws DomainError Weather(air_temperature = 40u"°C", wind_speed = 0.61u"m/s",
                                     wind_angle = 120u"°")
    @test_throws DomainError Weather(air_temperature = 40u"°C", wind_speed = -1u"m/s",
                                     wind_angle = 90u"°")
    @test_throws ArgumentError Weather(air_temperature = 40, wind_speed = 0.61u"m/s",
                                       wind_angle = 90u"°")
end

@testset "Sun" begin
    @test_throws ArgumentError IEEE738Sun(latitude = 30u"°", day_of_year = 161,
                                          solar_time = 11u"hr", atmosphere = :urban)
    @test_throws DomainError IEEE738Sun(latitude = 30u"°", day_of_year = 400,
                                        solar_time = 11u"hr")
    @test_throws DomainError IEEE738Sun(latitude = 30u"°", day_of_year = 161.0,
                                        solar_time = 11u"hr")
    @test_throws Unitful.DimensionError IEEE738Sun(latitude = 30u"°", day_of_year = 161,
                                                   solar_time = 11)
    @test_throws DomainError IEEE738Sun(latitude = 30u"°", day_of_year = 161,
                                        solar_time = 24u"hr")
    @test_throws DomainError IEEE738Sun(latitude = 95u"°", day_of_year = 161,
                                        solar_time = 11u"hr")
    @test_throws DomainError IEEE738Sun(latitude = 30u"°", day_of_year = 161,
                                        solar_time = 11u"hr", irradiance_factor = -0.5)
    @test_throws ArgumentError SolarPositionSun(utc_datetime = "2023-06-10T11:00",
                                                latitude = 30u"°", longitude = 0u"°")
end

@testset "Equations" begin
    # Above 100 °C, §4.4.6 interpolates to R(200 °C), which DRAKE does not have.
    @test_throws ArgumentError conductor_resistance(DRAKE, 120u"°C")

    @test_throws DomainError I7.natural_convection(air_density = 1.029u"kg/m^3",
        diameter = 28.14u"mm", surface_temperature = 30u"°C", air_temperature = 40u"°C")
    @test_throws Unitful.DimensionError I7.reynolds_number(diameter = 0.02814,
        air_density = 1.029u"kg/m^3", wind_speed = 0.61u"m/s",
        air_viscosity = 2.043e-5u"kg/(m*s)")

    # At 41 °C in sun, solar heating exceeds cooling: there is no rating.
    @test_throws DomainError steady_state_rating(DRAKE_LINE, EXAMPLE_WEATHER, EXAMPLE_SUN,
                                                 41u"°C")
end

@testset "Resistance data" begin
    # A resistance entered in the wrong unit (Ω/km value given as Ω/m scale) makes the
    # interpolation negative.
    bad = Conductor(diameter = 28.14u"mm", emissivity = 0.8, absorptivity = 0.8,
                    resistance = (25u"°C" => 72.83u"Ω/km", 75u"°C" => 8.688e-5u"Ω/m"))
    @test_throws DomainError conductor_resistance(bad, 100u"°C")
end
