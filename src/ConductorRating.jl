"""
    ConductorRating

Thermal ratings of bare overhead conductors. The calculation method is always given
explicitly; [`IEEE738`](@ref) implements IEEE Std 738-2023, and every function cites the
section and equation it implements.

The equation-level functions are public but not exported. IEEE 738's are in
`ConductorRating.IEEE738Equations`.
"""
module ConductorRating

using Dates: AbstractDateTime, DateTime
using LazyArtifacts: LazyArtifacts, @artifact_str
using Mmap: Mmap
using Roots: Bisection, find_zero
using Unitful

export RatingMethod, IEEE738
export Conductor, Span, Weather, SolarTime, UTCTime, spans_from_points, GMTED2010
export Stranding, TransPowrAAC, TransPowrAAAC, TransPowrACAR, TransPowrACSR, TransPowrACCC
export crosssection, crosssection!
export heat_balance, steady_state_rating, steady_state_temperature
export transient_temperature, transient_rating
export conductor_resistance, sun_position
export listed_conductors

# Public but not exported. The `public` keyword exists from Julia 1.11, so it is parsed
# only there.
@static if VERSION >= v"1.11"
    eval(Meta.parse("public IEEE738Equations, solar_heat_gain, span_azimuth, " *
                    "span_midpoint, highest_elevation, wind_conductor_angle, strands"))
end

include("input_checks.jl")
include("stranding.jl")
include("inputs.jl")
include("geometry.jl")
include("terrain.jl")
include("common.jl")
include("ieee738/IEEE738Equations.jl")
include("ieee738/method.jl")
include("data_sheets/data_sheets.jl")
include("data_sheets/transpowr_aac.jl")
include("data_sheets/transpowr_aaac.jl")
include("data_sheets/transpowr_acar.jl")
include("data_sheets/transpowr_acsr.jl")
include("data_sheets/transpowr_accc.jl")

# Data-sheet entries, each with a `Stranding` method, which the Makie recipe draws.
const DataSheetEntry = Union{TransPowrAAC,TransPowrAAAC,TransPowrACAR,TransPowrACSR,
                             TransPowrACCC}

end
