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
    @test_throws ArgumentError Conductor(; diameter = 28.14u"mm", emissivity = 0.8,
                                         absorptivity = 0.8, resistance,
                                         heat_capacity = 1310)
    @test_throws ArgumentError Conductor(; diameter = 28.14u"mm", emissivity = 0.8,
                                         absorptivity = 0.8, resistance,
                                         heat_capacity = 955u"J/(kg*K)")
    @test_throws DomainError Conductor(; diameter = 28.14u"mm", emissivity = 0.8,
                                       absorptivity = 0.8, resistance,
                                       heat_capacity = -1310u"J/(m*K)")
end

@testset "Span" begin
    start = (latitude = 30u"°", longitude = 0u"°")
    stop = (latitude = 30u"°", longitude = 0.003u"°")
    # Exactly one of: endpoints, or azimuth and latitude.
    @test_throws ArgumentError Span(conductor = DRAKE, elevation = 0u"m")
    @test_throws ArgumentError Span(; conductor = DRAKE, start, stop, azimuth = 90u"°",
                                    latitude = 30u"°", elevation = 0u"m")
    @test_throws ArgumentError Span(; conductor = DRAKE, start, elevation = 0u"m")
    @test_throws ArgumentError Span(conductor = DRAKE, azimuth = 90u"°", elevation = 0u"m")
    @test_throws ArgumentError Span(; conductor = DRAKE, start, stop = start, elevation = 0u"m")
    # Endpoints are 2D and carry angle units.
    @test_throws ArgumentError Span(; conductor = DRAKE, start = (30, 0), stop,
                                    elevation = 0u"m")
    @test_throws ArgumentError Span(; conductor = DRAKE, start = (start..., elevation = 10u"m"),
                                    stop, elevation = 0u"m")
    @test_throws ArgumentError Span(conductor = DRAKE, azimuth = 90, latitude = 30u"°",
                                    elevation = 0u"m")
    @test_throws DomainError Span(conductor = DRAKE, azimuth = 400u"°", latitude = 30u"°",
                                  elevation = 0u"m")
    @test_throws DomainError Span(conductor = DRAKE, azimuth = 90u"°", latitude = 95u"°",
                                  elevation = 0u"m")
    @test_throws ArgumentError Span(conductor = DRAKE, azimuth = 90u"°", latitude = 30u"°",
                                    elevation = 500)
    @test_throws ArgumentError Span(conductor = "Drake", azimuth = 90u"°", latitude = 30u"°",
                                    elevation = 0u"m")
end

@testset "Weather" begin
    # A plain number would be read as radians.
    @test_throws ArgumentError Weather(air_temperature = 40u"°C", wind_speed = 0.61u"m/s",
                                       wind_direction = 90)
    @test_throws DomainError Weather(air_temperature = 40u"°C", wind_speed = 0.61u"m/s",
                                     wind_direction = 400u"°")
    @test_throws DomainError Weather(air_temperature = 40u"°C", wind_speed = -1u"m/s",
                                     wind_direction = 90u"°")
    @test_throws ArgumentError Weather(air_temperature = 40, wind_speed = 0.61u"m/s",
                                       wind_direction = 90u"°")
end

@testset "Time and method" begin
    @test_throws DomainError SolarTime(day_of_year = 400, solar_time = 11u"hr")
    @test_throws DomainError SolarTime(day_of_year = 161.0, solar_time = 11u"hr")
    @test_throws Unitful.DimensionError SolarTime(day_of_year = 161, solar_time = 11)
    @test_throws DomainError SolarTime(day_of_year = 161, solar_time = 24u"hr")
    @test_throws ArgumentError UTCTime("2023-06-10T11:00")

    @test_throws ArgumentError IEEE738(atmosphere = :urban)
    @test_throws DomainError IEEE738(irradiance_factor = -0.5)
end

@testset "Equations" begin
    # Above 100 °C, §4.4.6 interpolates to R(200 °C), which DRAKE does not have.
    @test_throws ArgumentError conductor_resistance(IEEE738(), DRAKE, 120u"°C")

    # A resistance entered in the wrong unit makes the interpolation negative.
    bad = Conductor(diameter = 28.14u"mm", emissivity = 0.8, absorptivity = 0.8,
                    resistance = (25u"°C" => 72.83u"Ω/km", 75u"°C" => 8.688e-5u"Ω/m"))
    @test_throws DomainError conductor_resistance(IEEE738(), bad, 100u"°C")

    @test_throws DomainError E.natural_convection(air_density = 1.029u"kg/m^3",
        diameter = 28.14u"mm", surface_temperature = 30u"°C", air_temperature = 40u"°C")
    @test_throws Unitful.DimensionError E.reynolds_number(diameter = 0.02814,
        air_density = 1.029u"kg/m^3", wind_speed = 0.61u"m/s",
        air_viscosity = 2.043e-5u"kg/(m*s)")

    # At 41 °C in sun, solar heating exceeds cooling: there is no rating.
    @test_throws DomainError steady_state_rating(IEEE738(), DRAKE_SPAN, EXAMPLE_WEATHER,
                                                 EXAMPLE_TIME, 41u"°C")
end

@testset "Transient temperature" begin
    transient(span, current, initial_temperature, duration; kwargs...) =
        transient_temperature(IEEE738(), span, EXAMPLE_WEATHER, EXAMPLE_TIME, current,
                              initial_temperature, duration; kwargs...)
    # DRAKE has no heat capacity.
    @test_throws ArgumentError transient(DRAKE_SPAN, 1200u"A", 100u"°C", 10u"s")
    # §4.2.1: time steps of 10 s or less.
    @test_throws DomainError transient(TRANSIENT_SPAN, 1200u"A", 100u"°C", 60u"s";
                                       time_step = 60u"s")
    @test_throws DomainError transient(TRANSIENT_SPAN, 1200u"A", 100u"°C", 60u"s";
                                       time_step = 0u"s")
    @test_throws DomainError transient(TRANSIENT_SPAN, 1200u"A", 100u"°C", -10u"s")
    @test_throws DomainError transient(TRANSIENT_SPAN, -1200u"A", 100u"°C", 10u"s")
    @test_throws Unitful.DimensionError transient(TRANSIENT_SPAN, 1200u"A", 100, 10u"s")
    @test_throws Unitful.DimensionError transient(TRANSIENT_SPAN, 1200u"A", 100u"°C", 10)

    @test_throws ArgumentError E.heat_capacity(())
    @test_throws Unitful.DimensionError E.heat_capacity((955u"J/(kg*K)" => 1.116u"kg/m",))
end

@testset "Transient rating" begin
    rating(Tmax, Ti, duration; span = TRANSIENT_SPAN) =
        transient_rating(IEEE738(), span, EXAMPLE_WEATHER, EXAMPLE_TIME, Tmax, Ti, duration)
    # The maximum temperature comes first; swapped or equal temperatures throw.
    @test_throws ArgumentError rating(100u"°C", 125u"°C", 15u"minute")
    @test_throws ArgumentError rating(100u"°C", 100u"°C", 15u"minute")
    @test_throws DomainError rating(125u"°C", 100u"°C", 0u"s")
    @test_throws DomainError rating(125u"°C", 100u"°C", -15u"minute")
    # With no current, the sun alone warms the conductor from 40 °C past 41 °C.
    @test_throws DomainError rating(41u"°C", 40u"°C", 1u"hr")
    # DRAKE has no heat capacity.
    @test_throws ArgumentError rating(125u"°C", 100u"°C", 15u"minute"; span = DRAKE_SPAN)
    @test_throws Unitful.DimensionError rating(125, 100u"°C", 15u"minute")
    @test_throws Unitful.DimensionError rating(125u"°C", 100u"°C", 15)
end
