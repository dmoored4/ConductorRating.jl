# Span geometry from endpoint coordinates, and the angle between wind and span.

"""
    span_azimuth(start, stop)

Azimuth of the span from `start` to `stop`, clockwise from North, from 0° to 360°: the
initial great-circle bearing. Endpoints are `(latitude = …, longitude = …)` in degrees.

Reversing the span changes the azimuth by 180°, which changes no rating.
"""
function span_azimuth(start, stop)
    φ1, λ1 = endpoint_degrees("start", start)
    φ2, λ2 = endpoint_degrees("stop", stop)
    (φ1, λ1) == (φ2, λ2) && throw(ArgumentError("`start` and `stop` are the same point"))
    Δλ = λ2 - λ1
    y = sind(Δλ) * cosd(φ2)
    x = cosd(φ1) * sind(φ2) - sind(φ1) * cosd(φ2) * cosd(Δλ)
    return mod(atand(y, x), 360) * u"°"
end

"""
    span_midpoint(start, stop)

Great-circle midpoint of the span as `(; latitude, longitude)` in degrees, with longitude
from -180° to 180°.
"""
function span_midpoint(start, stop)
    φ1, λ1 = endpoint_degrees("start", start)
    φ2, λ2 = endpoint_degrees("stop", stop)
    Δλ = λ2 - λ1
    Bx = cosd(φ2) * cosd(Δλ)
    By = cosd(φ2) * sind(Δλ)
    φm = atand(sind(φ1) + sind(φ2), sqrt((cosd(φ1) + Bx)^2 + By^2))
    λm = λ1 + atand(By, cosd(φ1) + Bx)
    return (latitude = φm * u"°", longitude = (mod(λm + 180, 360) - 180) * u"°")
end

function endpoint_degrees(name, point)
    if !(point isa NamedTuple && sort(collect(keys(point))) == [:latitude, :longitude])
        throw(ArgumentError(
            "`$name` must be `(latitude = …, longitude = …)` in degrees (elevation is given " *
            "on the span); got $(repr(point))"))
    end
    return latitude_degrees(point.latitude), longitude_degrees(point.longitude)
end

"""
    spans_from_points(; conductor, points, elevation = nothing)

The spans between consecutive `points`, e.g. the vertices of an OpenStreetMap line
string: `n` points give `n - 1` spans.

# Keywords
- `conductor`: the [`Conductor`](@ref) on every span.
- `points`: endpoints `(latitude = …, longitude = …)` in degrees, in order along the
  line. GeoJSON and many GIS tools list longitude first; check the order when converting.
- `elevation`: one value for every span, a vector with one value per span, a terrain
  map such as [`GMTED2010`](@ref), or omitted (500 m, with a warning; see
  [`Span`](@ref)).
"""
function spans_from_points(; conductor, points, elevation = nothing)
    length(points) >= 2 || throw(ArgumentError("`points` needs at least two points"))
    n = length(points) - 1
    elevations = elevation isa AbstractVector ? elevation : fill(elevation, n)
    length(elevations) == n || throw(ArgumentError(
        "`elevation` has $(length(elevations)) values for $n spans"))
    return [Span(; conductor, start, stop, elevation = e)
            for (start, stop, e) in zip(points[begin:end-1], points[begin+1:end], elevations)]
end

"""
    wind_conductor_angle(; wind_direction, line_azimuth)

Angle between the wind and the conductor axis, from 0° (parallel) to 90°
(perpendicular), as IEEE 738 Eq. (19) requires. Both angles are clockwise from North.
The wind direction may be the direction the wind blows from or towards; the result is
the same.
"""
function wind_conductor_angle(; wind_direction, line_azimuth)
    wind = angle_in_degrees("wind_direction", wind_direction)
    line = angle_in_degrees("line_azimuth", line_azimuth)
    difference = mod(wind - line, 180)
    return min(difference, 180 - difference) * u"°"
end
