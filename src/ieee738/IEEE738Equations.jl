"""
    ConductorRating.IEEE738Equations

The equations of IEEE Std 738-2023, one function each, named after the quantity they
compute. Each docstring gives the section and equation number. Inputs are Unitful
quantities in any compatible unit; outputs are SI.

Most users call the main functions with [`ConductorRating.IEEE738`](@ref) instead.
"""
module IEEE738Equations

using Unitful
using ..ConductorRating: angle_in_degrees, check_day_of_year, fraction, latitude_degrees,
                         solar_hours, temperature_rise, wind_angle_degrees

include("air.jl")
include("convection.jl")
include("radiation.jl")
include("solar.jl")
include("resistance.jl")
include("transient.jl")

# Every equation function is public but not exported (Julia 1.11 `public`).
@static if VERSION >= v"1.11"
    eval(Meta.parse("public " * join([
        "film_temperature", "air_viscosity", "air_density", "air_thermal_conductivity",
        "reynolds_number", "wind_direction_factor", "natural_convection",
        "forced_convection_low_reynolds", "forced_convection_high_reynolds",
        "convective_heat_loss", "radiated_heat_loss", "solar_declination", "hour_angle",
        "solar_altitude", "solar_azimuth_variable", "solar_azimuth_constant",
        "solar_azimuth", "solar_heat_intensity", "solar_elevation_factor",
        "solar_incidence_angle", "solar_heat_gain", "interpolated_resistance",
        "temperature_rate", "temperature_change", "heat_capacity"], ", ")))
end

end
