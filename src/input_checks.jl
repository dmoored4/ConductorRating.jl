# Input checks shared by the equation functions and the constructors. Each one either
# returns a plain number in the unit the equations use, or throws.

"""
    angle_in_degrees(name, angle)

Return `angle` as a plain number of degrees. `angle` must carry `°` or `rad` units:
Unitful treats a plain number as radians, so a bare `90` would otherwise become 5157°.
"""
function angle_in_degrees(name, angle)
    if angle isa Quantity && unit(angle) in (u"°", u"rad")
        return ustrip(u"°", angle)
    end
    throw(ArgumentError("`$name` must be an angle with units, e.g. 90u\"°\"; got $(repr(angle))"))
end

"""
    fraction(name, value)

Return a dimensionless `value` that must lie between 0 and 1 (emissivity, absorptivity).
"""
function fraction(name, value)
    x = ustrip(NoUnits, value)
    0 <= x <= 1 || throw(DomainError(value, "`$name` must be between 0 and 1"))
    return x
end

"""
    require_dimension(name, value, example_unit)

Return `value` if it has the same dimension as `example_unit`, otherwise throw.
"""
function require_dimension(name, value, example_unit)
    dimension(value) == dimension(example_unit) && return value
    throw(ArgumentError("`$name` must have units compatible with $example_unit; got $(repr(value))"))
end

"""
    temperature_rise(surface_temperature, air_temperature)

Return ``T_s - T_a`` in kelvin as a plain number. The heat-loss equations assume the
conductor is at least as warm as the air, so a negative difference throws.
"""
function temperature_rise(surface_temperature, air_temperature)
    ΔT = ustrip(u"K", surface_temperature - air_temperature)
    if ΔT < 0
        throw(DomainError(surface_temperature,
            "surface temperature is below the air temperature ($air_temperature)"))
    end
    return ΔT
end

function wind_angle_degrees(wind_angle)
    ϕ = angle_in_degrees("wind_angle", wind_angle)
    if !(0 <= ϕ <= 90)
        throw(DomainError(wind_angle,
            "the angle between wind and conductor axis must be between 0° and 90° (§4.4.3.8)"))
    end
    return ϕ
end

function azimuth_degrees(name, azimuth)
    Z = angle_in_degrees(name, azimuth)
    0 <= Z <= 360 || throw(DomainError(azimuth, "`$name` must be between 0° and 360°"))
    return Z
end

function latitude_degrees(latitude)
    Lat = angle_in_degrees("latitude", latitude)
    -90 <= Lat <= 90 || throw(DomainError(latitude, "latitude must be between -90° and 90°"))
    return Lat
end

function longitude_degrees(longitude)
    Lon = angle_in_degrees("longitude", longitude)
    if !(-180 <= Lon <= 180)
        throw(DomainError(longitude, "longitude must be between -180° and 180°"))
    end
    return Lon
end

function check_day_of_year(day_of_year)
    day_of_year isa Integer && 1 <= day_of_year <= 366 && return day_of_year
    throw(DomainError(day_of_year, "`day_of_year` must be an integer from 1 to 366"))
end

function solar_hours(solar_time)
    t = ustrip(u"hr", solar_time)
    0 <= t < 24 || throw(DomainError(solar_time, "`solar_time` must be in [0, 24) hours"))
    return t
end

function check_irradiance_factor(irradiance_factor)
    factor = ustrip(NoUnits, irradiance_factor)
    factor >= 0 || throw(DomainError(irradiance_factor, "`irradiance_factor` cannot be negative"))
    return factor
end
