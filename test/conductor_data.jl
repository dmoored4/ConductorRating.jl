# Concentric-lay stranding and the TransPowr ACSR data sheet.

const CR = ConductorRating
inch = u"inch"
drake_wires = [(material = :steel, count = 7, diameter = 0.1360inch),
               (material = :aluminum, count = 26, diameter = 0.1749inch)]

@testset "Stranding" begin
    s = Stranding(wires = drake_wires)
    @test [layer.count for layer in s.layers] == [1, 6, 10, 16]
    @test [layer.material for layer in s.layers] == [:steel, :steel, :aluminum, :aluminum]
    # 3 steel wires and 4 aluminum wires across; the data sheet prints 1.108 in.
    @test ustrip(inch, CR.outside_diameter(s)) ≈ 3 * 0.1360 + 4 * 0.1749
    explicit = Stranding(wires = [drake_wires[1], (; drake_wires[2]..., count = (10, 16))])
    @test explicit.layers == s.layers

    wires = CR.strands(s)
    @test length(wires) == 33
    @test (wires[1].x, wires[1].y) == (0inch, 0inch)
    @test [wire.layer for wire in wires] == [1; fill(2, 6); fill(3, 10); fill(4, 16)]
    # Wires touch but do not overlap, and the outer ones reach the outside diameter.
    gaps = [hypot(a.x - b.x, a.y - b.y) - (a.diameter + b.diameter) / 2
            for (i, a) in enumerate(wires) for b in wires[i+1:end]]
    @test minimum(gaps) > -1e-9inch
    @test maximum(hypot(w.x, w.y) + w.diameter / 2 for w in wires) ≈
          CR.outside_diameter(s) / 2

    @test CR.per_strand(s, [1, 2, 3, 4]) == [1; fill(2, 6); fill(3, 10); fill(4, 16)]
    @test CR.per_strand(s, 1:33) == collect(1:33)
    @test_throws ArgumentError CR.per_strand(s, [1, 2, 3])

    # Groups of different wire sizes: 8 aluminum wires around one larger steel wire.
    grouse = Stranding(wires = [(material = :steel, count = 1, diameter = 0.1670inch),
                                (material = :aluminum, count = 8, diameter = 0.1000inch)])
    @test [layer.count for layer in grouse.layers] == [1, 8]
    alloy = Stranding(wires = [(material = :aluminum_alloy, count = 19, diameter = 3u"mm")])
    @test [layer.count for layer in alloy.layers] == [1, 6, 12]
end

@testset "Stranding input checks" begin
    steel = drake_wires[1]
    @test_throws ArgumentError Stranding(wires = [])
    @test_throws ArgumentError Stranding(wires = [(; steel..., material = :copper)])
    @test_throws ArgumentError Stranding(wires = [(material = :steel, count = 7)])
    @test_throws ArgumentError Stranding(wires = [(steel, 7, 0.136inch)])
    @test_throws ArgumentError Stranding(wires = [(; steel..., count = 0)])
    @test_throws ArgumentError Stranding(wires = [(; steel..., count = 7.0)])
    @test_throws ArgumentError Stranding(wires = [(; steel..., diameter = 0.136)])
    @test_throws DomainError Stranding(wires = [(; steel..., diameter = -0.136inch)])
    # 8 wires cannot be laid as 1, 6, 12, ... around a center wire.
    @test_throws ArgumentError Stranding(wires = [(; steel..., count = 8)])
    # 30 aluminum wires do not fit in one layer around the core.
    one_layer = (; drake_wires[2]..., count = (30,))
    @test_throws ArgumentError Stranding(wires = [steel, one_layer])
end

@testset "Conductor with stranding and name" begin
    resistance = (25u"°C" => 0.0219u"Ω" / 1000u"ft", 75u"°C" => 0.0262u"Ω" / 1000u"ft")
    stranding = Stranding(wires = drake_wires)
    c = Conductor(; diameter = 1.108inch, emissivity = 0.5, absorptivity = 0.5,
                  resistance, stranding, name = "Drake")
    @test c.stranding === stranding
    @test c.name == "Drake"
    @test Conductor(; diameter = 1.108inch, emissivity = 0.5, absorptivity = 0.5,
                    resistance).stranding === nothing
    @test_throws ArgumentError Conductor(; diameter = 1.2inch, emissivity = 0.5,
                                         absorptivity = 0.5, resistance, stranding)
    @test_throws ArgumentError Conductor(; diameter = 1.108inch, emissivity = 0.5,
                                         absorptivity = 0.5, resistance,
                                         stranding = drake_wires)
    @test_throws ArgumentError Conductor(; diameter = 1.108inch, emissivity = 0.5,
                                         absorptivity = 0.5, resistance, name = :Drake)
end

@testset "TransPowr ACSR data sheet" begin
    drake = TransPowrACSR("drake")
    @test drake.code_word == "Drake"
    @test drake.size == "795.0"
    @test !drake.high_strength_stranding
    @test drake.aluminum_wires == (26 => 0.1749inch)
    @test drake.steel_wires == (7 => 0.1360inch)
    @test drake.outside_diameter == 1.108inch
    @test drake.dc_resistance_20 ≈ 0.0213u"Ω" / 1000u"ft"
    @test drake.ac_resistance_75 ≈ 0.0262u"Ω" / 1000u"ft"
    @test drake.rated_strength_ga2 == 31500u"lbf"
    @test drake.ampacity == 910u"A"
    @test drake.capacitive_reactance ≈ 0.4818u"MΩ" * 1000u"ft"
    @test TransPowrACSR("Grouse").high_strength_stranding
    @test TransPowrACSR("Wood Duck").aluminum_wires == (30 => 0.1420inch)
    @test_throws ArgumentError TransPowrACSR("Drak")
    @test_throws ArgumentError TransPowrACSR("-None-")
    @test length(CR.TRANSPOWR_ACSR) == 125
    @test allunique(lowercase(row.code_word) for row in CR.TRANSPOWR_ACSR)

    c = Conductor(drake; emissivity = 0.5, absorptivity = 0.5)
    @test c.name == "Drake (795.0 kcmil 26/7 ACSR)"
    @test c.diameter == 1.108inch
    # IEEE 738 Table 7 specific heats with the sheet's masses (746.8 and 344.4 lb/kft).
    @test ustrip(u"J/(m*K)", c.heat_capacity) ≈ 1305.3 atol = 0.1
    @test Conductor(TransPowrACSR("Turkey"); emissivity = 0.5, absorptivity = 0.5).name ==
          "Turkey (#6 AWG 6/1 ACSR)"
    @test_throws UndefKeywordError Conductor(drake; emissivity = 0.5)
    hawk_drake = Conductor.(TransPowrACSR.(["Hawk", "Drake"]); emissivity = 0.5,
                            absorptivity = 0.5)
    @test [c.diameter for c in hawk_drake] == [0.858inch, 1.108inch]
    @test Conductor.(drake; emissivity = 0.5, absorptivity = 0.5) isa Conductor
    span = Span(conductor = c, azimuth = 90u"°", latitude = 30u"°", elevation = 0u"m")
    weather = Weather(air_temperature = 25u"°C", wind_speed = 2u"ft/s",
                      wind_direction = 0u"°")
    time = SolarTime(day_of_year = 182, solar_time = 12u"hr")
    # The sheet gives no resistance at 200 °C, which IEEE 738 needs above 100 °C.
    @test_throws ArgumentError steady_state_rating(IEEE738(), span, weather, time,
                                                   150u"°C")
end

# Checks each row's columns against each other, which catches most transcription errors.
@testset "TransPowr ACSR rows are consistent" begin
    # Note 4 of the sheet: 75 °C, 25 °C air, 2 ft/s crosswind, 30° N, sea level,
    # East-West line, clear atmosphere, noon on July 1 (taken as solar noon); ε = α = 0.5
    # for a standard conductor, ε = 0.9 and α = 0.2 for E3X.
    weather = Weather(air_temperature = 25u"°C", wind_speed = 2u"ft/s",
                      wind_direction = 0u"°")
    time = SolarTime(day_of_year = 182, solar_time = 12u"hr")
    function rating(entry, ε, α)
        conductor = Conductor(entry; emissivity = ε, absorptivity = α)
        span = Span(; conductor, azimuth = 90u"°", latitude = 30u"°", elevation = 0u"m")
        return steady_state_rating(IEEE738(), span, weather, time, 75u"°C")
    end
    area(wires) = first(wires) * π / 4 * last(wires)^2
    for row in CR.TRANSPOWR_ACSR
        e = CR.data_sheet_entry(row)
        stranding = Conductor(e; emissivity = 0.5, absorptivity = 0.5).stranding
        # Wire diameters are printed to 0.0001 in, the outside diameter to 0.001 in, and
        # areas to 4 significant figures.
        @test CR.outside_diameter(stranding) ≈ e.outside_diameter atol = 0.001inch
        @test area(e.aluminum_wires) ≈ e.aluminum_area rtol = 0.002
        @test area(e.aluminum_wires) + area(e.steel_wires) ≈ e.area rtol = 0.002
        # Note 2: totals may differ slightly from the sum of the components.
        @test e.aluminum_mass + e.steel_mass ≈ e.mass rtol = 0.002
        @test e.aluminum_mass / e.mass ≈ e.aluminum_mass_percent atol = 0.002
        @test e.dc_resistance_20 < e.ac_resistance_25 < e.ac_resistance_75
        @test e.rated_strength_ga2 < e.rated_strength_ga3 < e.rated_strength_ga5
        # 60 Hz reactances at 1 ft (note 5): ωμ₀/2π ⋅ ln(1 ft / GMR), and
        # ln(1 ft / r) / (ω 2π ε₀) with r the outside radius, which shows the capacitive
        # reactance to be in MΩ⋅kft.
        ω, μ0, ε0 = 2π * 60u"Hz", 4π * 1e-7u"H/m", 8.8541878128e-12u"F/m"
        @test ω * μ0 / 2π * log(1u"ft" / e.gmr) ≈ e.inductive_reactance rtol = 0.005
        @test log(1u"ft" / (e.outside_diameter / 2)) / (ω * 2π * ε0) ≈
              e.capacitive_reactance rtol = 0.005
        e.code_word == "-None-" && continue
        if e.code_word == "Sparate"
            # The sheet's 170 A is 7.8% below the 183 A computed, and 15 A below Sparrow
            # (#2 6/1, 185 A), whose diameter and resistance are nearly the same; its E3X
            # ampacity is 15 A below Sparrow's too. Left as printed.
            @test ustrip(u"A", rating(e, 0.5, 0.5)) ≈ 183.3 atol = 0.1
            @test ustrip(u"A", rating(e, 0.9, 0.2)) ≈ 198.6 atol = 0.1
        else
            # Ampacities are printed to the nearest 5 A.
            @test rating(e, 0.5, 0.5) ≈ e.ampacity atol = 2.5u"A" rtol = 0.012
            @test rating(e, 0.9, 0.2) ≈ e.ampacity_e3x atol = 2.5u"A" rtol = 0.012
        end
    end
end
