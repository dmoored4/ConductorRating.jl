# Span geometry from endpoints, branches of spans, and the default elevation.

point(latitude, longitude) = (latitude = latitude * u"°", longitude = longitude * u"°")

@testset "Azimuth and midpoint from endpoints" begin
    origin = point(0, 0)
    @test ConductorRating.span_azimuth(origin, point(0.01, 0)) ≈ 0u"°" atol = 1e-9u"°"
    @test ConductorRating.span_azimuth(origin, point(0, 0.01)) ≈ 90u"°"
    @test ConductorRating.span_azimuth(origin, point(-0.01, 0)) ≈ 180u"°"
    @test ConductorRating.span_azimuth(origin, point(0, -0.01)) ≈ 270u"°"

    midpoint = ConductorRating.span_midpoint(point(10, 20), point(10.02, 20.02))
    @test midpoint.latitude ≈ 10.01u"°" atol = 1e-5u"°"
    @test midpoint.longitude ≈ 20.01u"°" atol = 1e-5u"°"

    # Across the antimeridian the span still runs East and its midpoint is at ±180°.
    @test ConductorRating.span_azimuth(point(0, 179.99), point(0, -179.99)) ≈ 90u"°"
    @test abs(ConductorRating.span_midpoint(point(0, 179.99), point(0, -179.99)).longitude) ≈
          180u"°"
end

@testset "A span built from endpoints matches one given by azimuth" begin
    # A short East-West span at 30° N rates like the §4.6.1 span. Its great-circle bearing
    # differs from 90° by about 0.001°, which moves the rating by about 1e-6.
    span = Span(conductor = DRAKE, start = point(30, 0), stop = point(30, 0.003),
                elevation = 0u"m")
    @test span.azimuth ≈ 90u"°" atol = 1e-3u"°"
    @test span.latitude ≈ 30u"°" atol = 1e-6u"°"
    @test steady_state_rating(IEEE738(), span, EXAMPLE_WEATHER, EXAMPLE_TIME, 100u"°C") ≈
          steady_state_rating(IEEE738(), DRAKE_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME, 100u"°C") rtol = 1e-5

    # Reversing a span changes no rating, apart from the same tiny bearing difference.
    reversed = Span(conductor = DRAKE, start = point(30, 0.003), stop = point(30, 0),
                    elevation = 0u"m")
    @test steady_state_rating(IEEE738(), reversed, EXAMPLE_WEATHER, EXAMPLE_TIME, 100u"°C") ≈
          steady_state_rating(IEEE738(), span, EXAMPLE_WEATHER, EXAMPLE_TIME, 100u"°C") rtol = 1e-5
end

@testset "Branches: spans from points" begin
    points = [point(38.90, -101.30), point(38.91, -101.29), point(38.92, -101.27)]
    spans = spans_from_points(conductor = DRAKE, points = points, elevation = 1000u"m")
    @test length(spans) == 2
    @test all(span.elevation == 1000u"m" for span in spans)

    spans = spans_from_points(conductor = DRAKE, points = points,
                              elevation = [1000u"m", 1100u"m"])
    @test [span.elevation for span in spans] == [1000u"m", 1100u"m"]

    ratings = steady_state_rating.(IEEE738(), spans, EXAMPLE_WEATHER, EXAMPLE_TIME, 100u"°C")
    @test length(ratings) == 2
    @test minimum(ratings) == ratings[argmin(ratings)]

    @test_throws ArgumentError spans_from_points(conductor = DRAKE, points = points[1:1],
                                                 elevation = 0u"m")
    @test_throws ArgumentError spans_from_points(conductor = DRAKE, points = points,
                                                 elevation = [1000u"m"])
end

@testset "Default elevation warns once" begin
    # Two spans without an elevation produce a single warning.
    @test_logs (:warn, r"elevation not given") begin
        Span(conductor = DRAKE, azimuth = 90u"°", latitude = 30u"°")
        Span(conductor = DRAKE, azimuth = 90u"°", latitude = 30u"°")
    end
    span = @test_logs (:warn,) Span(conductor = DRAKE, azimuth = 90u"°", latitude = 30u"°")
    @test span.elevation == 500u"m"

    points = [point(38.90, -101.30), point(38.91, -101.29), point(38.92, -101.27)]
    spans = @test_logs (:warn,) spans_from_points(conductor = DRAKE, points = points)
    @test all(span.elevation == 500u"m" for span in spans)
end

@testset "Wind direction relative to the span" begin
    @test ConductorRating.wind_conductor_angle(wind_direction = 0u"°", line_azimuth = 90u"°") == 90u"°"
    @test ConductorRating.wind_conductor_angle(wind_direction = 135u"°", line_azimuth = 90u"°") == 45u"°"
    @test ConductorRating.wind_conductor_angle(wind_direction = 270u"°", line_azimuth = 90u"°") == 0u"°"
    @test ConductorRating.wind_conductor_angle(wind_direction = 340u"°", line_azimuth = 10u"°") == 30u"°"

    # Wind along an East-West span cools it less than wind across it.
    along = Weather(air_temperature = 40u"°C", wind_speed = 0.61u"m/s", wind_direction = 90u"°")
    @test steady_state_rating(IEEE738(), DRAKE_SPAN, along, EXAMPLE_TIME, 100u"°C") <
          steady_state_rating(IEEE738(), DRAKE_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME, 100u"°C")
end
