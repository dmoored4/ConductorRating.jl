# UTCTime and ZonedDateTime use SolarPosition.jl, which is not part of IEEE 738, so they
# are not tested against the printed example. These tests check that the extension passes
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

# A ZonedDateTime is local time, which SolarPosition.jl converts to UTC: 07:00 in New York
# (EDT, UTC−4) is 11:00 UTC.
local_time = ZonedDateTime(2023, 6, 10, 7, tz"America/New_York")
@test sun_position(IEEE738(), span, local_time) == position
local_rating = steady_state_rating(IEEE738(), span, EXAMPLE_WEATHER, local_time, 100u"°C")
@test steady_state_rating.(IEEE738(), [span, span], EXAMPLE_WEATHER, local_time,
                           100u"°C") == [local_rating, local_rating]

# A DateTime has no time zone, so it is refused unless wrapped in UTCTime, and UTCTime
# refuses a ZonedDateTime.
@test_throws ArgumentError sun_position(IEEE738(), span, datetime)
@test_throws ArgumentError UTCTime(local_time)
@test_throws ArgumentError sun_position(IEEE738(), DRAKE_SPAN, local_time)
