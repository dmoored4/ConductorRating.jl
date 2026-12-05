module ConductorRatingSolarPositionExt

using ConductorRating: ConductorRating, latitude_degrees, longitude_degrees
using SolarPosition: Observer, solar_position
using Unitful: @u_str

# Sun position from SolarPosition.jl's default algorithm, for a DateTime in UTC or a
# ZonedDateTime, which SolarPosition.jl converts to UTC. Its azimuth is clockwise from
# North, the same convention as IEEE 738 §4.4.5.
function ConductorRating.solarposition_altitude_azimuth(latitude, longitude, datetime)
    observer = Observer(float(latitude_degrees(latitude)), float(longitude_degrees(longitude)))
    position = solar_position(observer, datetime)
    # Altitude is limited to a minimum of 0° at night, as IEEE 738 Eq. (25) specifies.
    return (altitude = max(position.elevation, 0) * u"°", azimuth = position.azimuth * u"°")
end

end
