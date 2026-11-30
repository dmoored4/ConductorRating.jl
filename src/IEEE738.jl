"""
    IEEE738

Steady-state current-temperature calculations for bare overhead conductors following
IEEE Std 738-2023. Every function cites the section and equation it implements.

Not exported, but documented and public: the equation-level functions such as
`IEEE738.natural_convection`, for checking individual terms against the standard.
"""
module IEEE738

using Dates: DateTime
using Roots: Bisection, find_zero
using Unitful

export Conductor, OverheadLine, Weather, IEEE738Sun, SolarPositionSun
export heat_balance, steady_state_rating, steady_state_temperature
export conductor_resistance, sun_position, wind_conductor_angle

include("input_checks.jl")
include("types.jl")
include("air.jl")
include("convection.jl")
include("radiation.jl")
include("solar.jl")
include("resistance.jl")
include("steady_state.jl")

end
