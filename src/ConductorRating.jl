"""
    ConductorRating

Thermal ratings of bare overhead conductors. The calculation method is always given
explicitly; [`IEEE738`](@ref) implements IEEE Std 738-2023, and every function cites the
section and equation it implements.

The equation-level functions are public but not exported. IEEE 738's are in
`ConductorRating.IEEE738Equations`.
"""
module ConductorRating

using Dates: DateTime
using Roots: Bisection, find_zero
using Unitful

export RatingMethod, IEEE738
export Conductor, Span, Weather, SolarTime, UTCTime, spans_from_points
export heat_balance, steady_state_rating, steady_state_temperature
export conductor_resistance, sun_position

include("input_checks.jl")
include("inputs.jl")
include("geometry.jl")
include("common.jl")
include("ieee738/IEEE738Equations.jl")
include("ieee738/method.jl")

end
