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

end
