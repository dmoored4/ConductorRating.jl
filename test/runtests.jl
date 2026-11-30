using IEEE738
using Test
using Unitful

using Aqua
using Dates: DateTime
using SolarPosition: SolarPosition

const I7 = IEEE738  # for the unexported equation-level functions

include("drake.jl")

@testset "IEEE738.jl" begin
    @testset "§4.6.1 worked example" begin
        include("example_4_6_1.jl")
    end
    @testset "§4.6.2 worked example" begin
        include("example_4_6_2.jl")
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
        Aqua.test_all(IEEE738)
    end
end
