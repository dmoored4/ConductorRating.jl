# UTCTime uses SolarPosition.jl, which is not part of IEEE 738, so it is not tested
# against the printed example. These tests check that the extension passes
# SolarPosition.jl's result through correctly.

datetime = DateTime(2023, 6, 10, 11)
span = Span(conductor = DRAKE, azimuth = 90u"°", latitude = 30u"°", longitude = 0u"°",
            elevation = 0u"m")

expected = SolarPosition.solar_position(SolarPosition.Observer(30.0, 0.0), datetime)
position = sun_position(IEEE738(), span, UTCTime(datetime))
@test position.altitude == expected.elevation * u"°"
@test position.azimuth == expected.azimuth * u"°"

# Near the §4.6.1 conditions, so close to the IEEE 738 method but not identical.
@test steady_state_rating(IEEE738(), span, EXAMPLE_WEATHER, UTCTime(datetime), 100u"°C") ≈
      1025u"A" rtol = 1e-2

@test sun_position(IEEE738(), span, UTCTime(DateTime(2023, 6, 10, 0))).altitude == 0u"°"

# A span given by azimuth and latitude alone has no longitude to locate the sun.
@test_throws ArgumentError sun_position(IEEE738(), DRAKE_SPAN, UTCTime(datetime))
