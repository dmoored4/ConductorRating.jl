using ConductorRating
using Test
using Unitful

using Aqua
using Dates: DateTime
using SolarPosition: SolarPosition
using TimeZones: ZonedDateTime, @tz_str

const E = ConductorRating.IEEE738Equations  # the unexported equation-level functions

include("drake.jl")

@testset "ConductorRating.jl" begin
    @testset "§4.6.1 worked example" begin
        include("example_4_6_1.jl")
    end
    @testset "§4.6.2 worked example" begin
        include("example_4_6_2.jl")
    end
    @testset "§4.6.3–4.6.5 transient and dynamic worked examples" begin
        include("transient.jl")
    end
    @testset "Spans and geometry" begin
        include("spans.jl")
    end
    @testset "Elevation from terrain maps" begin
        include("terrain.jl")  # uses `point` from spans.jl
    end
    @testset "Stranding and data-sheet conductors" begin
        include("conductor_data.jl")
    end
    @testset "Input checks" begin
        include("input_checks.jl")
    end
    @testset "Units and broadcasting" begin
        include("usage.jl")
    end
    @testset "SolarPosition.jl extension" begin
        include("solar_position.jl")
    end
    @testset "Aqua" begin
        Aqua.test_all(ConductorRating)
    end
end
