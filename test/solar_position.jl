# The SolarPosition.jl method is not part of IEEE 738, so it is not tested against the
# printed example. These tests check that the extension passes SolarPosition.jl's result
# through correctly.

utc_datetime = DateTime(2023, 6, 10, 11)
sun = SolarPositionSun(utc_datetime = utc_datetime, latitude = 30u"°", longitude = 0u"°")

expected = SolarPosition.solar_position(SolarPosition.Observer(30.0, 0.0), utc_datetime)
position = sun_position(sun)
@test position.altitude == expected.elevation * u"°"
@test position.azimuth == expected.azimuth * u"°"

# Near the §4.6.1 conditions, so close to the IEEE 738 method but not identical.
@test steady_state_rating(DRAKE_LINE, EXAMPLE_WEATHER, sun, 100u"°C") ≈ 1025u"A" rtol = 1e-2

night = SolarPositionSun(utc_datetime = DateTime(2023, 6, 10, 0), latitude = 30u"°",
                         longitude = 0u"°")
@test sun_position(night).altitude == 0u"°"
