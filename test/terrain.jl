# Span elevation from terrain maps. The lookup is tested on a synthetic global grid of 1°
# cells, where every value can be checked by hand; the downloaded GMTED2010 grids are
# then checked for consistency between statistics.

# Zero-based column and row of the 1° cell holding a point, in the synthetic layout.
synthetic_cell(latitude, longitude) =
    (floor(Int, longitude + 180), floor(Int, 90 - latitude))

function synthetic_terrain(cells; north = 90, rows = 180)
    grid = fill(Int16(10), 360, rows)
    for ((latitude, longitude), value) in cells
        column, row = synthetic_cell(latitude, longitude)
        grid[column+1, row+1] = value
    end
    layout = (west = -180.0, north = Float64(north), cell = 1.0, nodata = typemin(Int16))
    return ConductorRating.GMTED2010(:max, grid, layout)
end

terrain = synthetic_terrain([
    (40.5, -74.5) => 200,   # the cell 40–41° N, 75–74° W
    (40.5, -73.5) => 50,    # east of it
    (41.5, -73.5) => 300,   # north-east of it
    (41.5, -74.5) => 900,   # north of it
    (0.5, 179.5) => 70,     # west of the antimeridian
    (0.5, -179.5) => 80,    # east of the antimeridian
    (70.5, -40.5) => typemin(Int16),  # no data
])

@testset "Point lookup" begin
    @test terrain(latitude = 40.5u"°", longitude = -74.5u"°") === 200.0u"m"
    @test terrain(latitude = 40.01u"°", longitude = -74.99u"°") == 200u"m"
    @test terrain(latitude = 0.5u"°", longitude = 180u"°") == 80u"m"  # wraps to -180°
    @test terrain(latitude = 0.5u"°", longitude = -180u"°") == 80u"m"
    @test_throws ArgumentError terrain(latitude = 70.5u"°", longitude = -40.5u"°")
    @test_throws ArgumentError terrain(latitude = 40.5, longitude = -74.5)
    @test_throws DomainError terrain(latitude = 91u"°", longitude = 0u"°")
    @test repr(terrain) == "GMTED2010(statistic = :max)"
end

@testset "Highest cell along a span" begin
    highest(start, stop) = ConductorRating.highest_elevation(terrain, point(start...),
                                                             point(stop...))
    @test highest((40.2, -74.8), (40.3, -74.6)) == 200u"m"  # within one cell
    @test highest((40.5, -74.5), (41.5, -74.5)) == 900u"m"  # north-south, two cells
    # A diagonal through the cells holding 200, 50 and 300, passing beside the corner
    # cell holding 900: the corner cell is not part of the span.
    @test highest((40.2, -74.6), (41.6, -73.2)) == 300u"m"
    @test highest((41.6, -73.2), (40.2, -74.6)) == 300u"m"
    @test highest((0.5, 179.9), (0.5, -179.9)) == 80u"m"  # across the antimeridian
    @test highest((70.5, -41.5), (70.6, -41.2)) == 10u"m"
    @test_throws ArgumentError highest((70.5, -41.5), (70.5, -40.5))  # into no data
end

@testset "Coverage" begin
    # GMTED2010's layout: 84° N to 56° S.
    limited = synthetic_terrain([]; north = 84, rows = 140)
    @test limited(latitude = 83.5u"°", longitude = 0u"°") == 10u"m"
    @test limited(latitude = -55.5u"°", longitude = 0u"°") == 10u"m"
    @test_throws ArgumentError limited(latitude = 84.5u"°", longitude = 0u"°")
    @test_throws ArgumentError limited(latitude = -56.5u"°", longitude = 0u"°")
end

@testset "Spans with a terrain map" begin
    span = Span(conductor = DRAKE, start = point(40.2, -74.6), stop = point(41.6, -73.2),
                elevation = terrain)
    @test span.elevation == 300u"m"
    span = Span(conductor = DRAKE, azimuth = 90u"°", latitude = 40.5u"°",
                longitude = -74.5u"°", elevation = terrain)
    @test span.elevation == 200u"m"
    @test_throws ArgumentError Span(conductor = DRAKE, azimuth = 90u"°",
                                    latitude = 40.5u"°", elevation = terrain)

    spans = spans_from_points(conductor = DRAKE, elevation = terrain,
                              points = [point(40.5, -74.5), point(40.6, -74.4),
                                        point(41.5, -74.4)])
    @test [span.elevation for span in spans] == [200u"m", 900u"m"]

    # The map's value rates exactly like the same elevation given directly.
    given = Span(conductor = DRAKE, azimuth = 90u"°", latitude = 40.5u"°",
                 elevation = 200u"m")
    rating(span) = steady_state_rating(IEEE738(), span, EXAMPLE_WEATHER, EXAMPLE_TIME,
                                       100u"°C")
    @test rating(span) ≈ rating(given) rtol = 1e-12
end

@testset "GMTED2010 statistic" begin
    @test_throws ArgumentError GMTED2010(statistic = :mode)
    @test_throws ArgumentError GMTED2010(statistic = "max")
    @test_throws UndefKeywordError GMTED2010()
end

@testset "GMTED2010 grids" begin
    # Downloads each grid the first time.
    low, average, middle, high = (GMTED2010(; statistic).grid
                                  for statistic in (:min, :mean, :median, :max))
    # Greenland is missing from min, median and max, in the same cells.
    nodata = typemin(Int16)
    @test count(==(nodata), high) == 603094
    @test (low .== nodata) == (middle .== nodata) == (high .== nodata)
    @test nodata ∉ average

    # Elsewhere min ≤ mean ≤ max and min ≤ median ≤ max: min and max are taken from all
    # four products, which disagree on some coasts.
    has_data = high .!= nodata
    @test all(low[has_data] .<= average[has_data] .<= high[has_data])
    @test all(low[has_data] .<= middle[has_data] .<= high[has_data])

    # Bounds, not values: Everest's cell rises above 8000 m, the Dead Sea's lies below
    # sea level, the central Pacific is at sea level, 85° N is outside the coverage, and
    # Nuuk, Greenland, is missing from max but not from mean. So is Greenland's southern
    # tip, south of 60° N, where the minimum product has data but the maximum does not.
    @test GMTED2010(statistic = :max)(latitude = 27.988u"°", longitude = 86.925u"°") >
          8000u"m"
    @test GMTED2010(statistic = :min)(latitude = 31.5u"°", longitude = 35.5u"°") < 0u"m"
    @test GMTED2010(statistic = :mean)(latitude = 0u"°", longitude = -150u"°") == 0u"m"
    @test_throws ArgumentError GMTED2010(statistic = :mean)(latitude = 85u"°",
                                                            longitude = 0u"°")
    @test_throws ArgumentError GMTED2010(statistic = :max)(latitude = 64.18u"°",
                                                           longitude = -51.72u"°")
    @test GMTED2010(statistic = :mean)(latitude = 64.18u"°", longitude = -51.72u"°") >
          0u"m"
    @test_throws ArgumentError GMTED2010(statistic = :min)(latitude = 59.9u"°",
                                                           longitude = -43.6u"°")
end
