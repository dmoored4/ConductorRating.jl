module IEEE738SolarPositionExt

using IEEE738: IEEE738, SolarPositionSun, latitude_degrees, longitude_degrees
using SolarPosition: Observer, solar_position
using Unitful: @u_str

# Sun position from SolarPosition.jl's default algorithm. Its azimuth is clockwise from
# North, the same convention as IEEE 738 §4.4.5.
function IEEE738.solarposition_altitude_azimuth(sun::SolarPositionSun)
    observer = Observer(float(latitude_degrees(sun.latitude)),
                        float(longitude_degrees(sun.longitude)))
    position = solar_position(observer, sun.utc_datetime)
    # Eq. (25): solar altitude is limited to a minimum of 0° at night.
    return (altitude = max(position.elevation, 0) * u"°", azimuth = position.azimuth * u"°")
end

end
