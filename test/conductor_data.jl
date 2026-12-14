# Concentric-lay stranding and the TransPowr AAC, AAAC, ACAR, ACSR and ACCC/TW data
# sheets.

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

@testset "Alternating materials" begin
    d = 0.1664inch
    core = (material = :aluminum_alloy, count = 7, diameter = d)
    mixed = (material = (:aluminum_alloy, :aluminum), count = (12,), diameter = d)
    outer = (material = :aluminum, count = (18,), diameter = d)
    s = Stranding(wires = [core, mixed, outer])
    @test s.layers[3] == (material = (:aluminum_alloy, :aluminum), count = 12, diameter = d)
    @test CR.outside_diameter(s) ≈ 7d
    wires = CR.strands(s)
    @test [wire.material for wire in wires if wire.layer == 3] ==
          repeat([:aluminum_alloy, :aluminum], 6)
    @test count(wire -> wire.material === :aluminum_alloy, wires) == 13
    # Trapezoidal wires alternate the same way.
    tw = Stranding(wires = [core, (material = (:aluminum, :steel), count = 10,
                                   thickness = d)])
    @test [wire.material for wire in CR.strands(tw) if wire.layer == 3] ==
          repeat([:aluminum, :steel], 5)

    # 11 wires cannot alternate between two materials.
    @test_throws ArgumentError Stranding(wires = [core, (; mixed..., count = (11,))])
    @test_throws ArgumentError Stranding(wires = [core, (; mixed..., material = ())])
    @test_throws ArgumentError Stranding(wires = [core, (; mixed...,
                                                         material = (:aluminum, :copper))])
    @test_throws ArgumentError Stranding(wires = [core, (; mixed...,
                                                         material = [:aluminum, :steel])])
end

@testset "Trapezoidal stranding" begin
    core = (material = :composite, count = 1, diameter = 0.375inch)
    tw = (material = :aluminum, count = (7, 11), thickness = 0.18375inch)
    s = Stranding(wires = [core, tw])
    @test [layer.count for layer in s.layers] == [1, 7, 11]
    @test s.layers[3] == (material = :aluminum, count = 11, thickness = 0.18375inch)
    @test CR.outside_diameter(s) ≈ 0.375inch + 4 * 0.18375inch
    one_by_one = Stranding(wires = [core, (; tw..., count = 7), (; tw..., count = 11)])
    @test one_by_one.layers == s.layers

    wires = CR.strands(s)
    @test length(wires) == 19
    @test [wire.layer for wire in wires] == [1; fill(2, 7); fill(3, 11)]
    @test wires[1].diameter == 0.375inch
    # Each layer's sectors fill its ring, from the core to the outside diameter.
    for (layer, R) in ((2, 0.1875inch), (3, 0.37125inch))
        sectors = [wire for wire in wires if wire.layer == layer]
        @test all(wire.inner_radius ≈ R for wire in sectors)
        @test all(wire.outer_radius ≈ R + 0.18375inch for wire in sectors)
        @test sum(wire.angles[2] - wire.angles[1] for wire in sectors) ≈ 2π
        @test all(hypot(wire.x, wire.y) ≈ R + 0.18375inch / 2 for wire in sectors)
    end
    @test CR.per_strand(s, [1, 2, 3]) == [1; fill(2, 7); fill(3, 11)]

    # Round wires may be laid around trapezoidal ones.
    round_outside = Stranding(wires = [core, tw, (material = :aluminum, count = (24,),
                                                   diameter = 0.1inch)])
    @test CR.outside_diameter(round_outside) ≈ CR.outside_diameter(s) + 0.2inch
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

    tw = (material = :aluminum, count = (7, 11), thickness = 0.18375inch)
    # Trapezoidal wires need something to be laid around.
    @test_throws ArgumentError Stranding(wires = [tw])
    @test_throws ArgumentError Stranding(wires = [steel, (; tw..., thickness = 0.18)])
    @test_throws DomainError Stranding(wires = [steel, (; tw..., thickness = -0.1inch)])
    @test_throws ArgumentError Stranding(wires = [steel, (; tw..., count = (7, 0))])
    @test_throws ArgumentError Stranding(wires = [steel, (; tw..., diameter = 0.1inch)])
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

    @test Stranding(drake).layers == Stranding(wires = drake_wires).layers

    c = Conductor(drake; emissivity = 0.5, absorptivity = 0.5)
    @test c.name == "Drake (795.0 kcmil 26/7 ACSR)"
    @test c.diameter == 1.108inch
    @test c.stranding.layers == Stranding(drake).layers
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

@testset "TransPowr AAC and AAAC data sheets" begin
    arbutus = TransPowrAAC("arbutus")
    @test arbutus.code_word == "Arbutus"
    @test arbutus.size == "795.0"
    @test arbutus.class == "AA"
    @test arbutus.wires == (37 => 0.1466inch)
    @test arbutus.outside_diameter == 1.026inch
    @test arbutus.mass ≈ 745.8u"lb" / 1000u"ft"
    @test arbutus.ac_resistance_25 ≈ 0.0226u"Ω" / 1000u"ft"
    @test arbutus.ampacity == 880u"A"
    @test TransPowrAAC("Iris").class == "A, AA"
    @test [layer.count for layer in Stranding(arbutus).layers] == [1, 6, 12, 18]
    @test TransPowrAAC("Bluebonnet").wires == (127 => 0.1660inch)
    @test_throws ArgumentError TransPowrAAC("Drake")
    @test length(CR.TRANSPOWR_AAC) == 50

    c = Conductor(arbutus; emissivity = 0.5, absorptivity = 0.5)
    @test c.name == "Arbutus (795.0 kcmil 37-wire AAC)"
    @test c.diameter == 1.026inch
    # IEEE 738 Table 7 specific heat of aluminum with the sheet's 745.8 lb/kft.
    @test ustrip(u"J/(m*K)", c.heat_capacity) ≈ 1059.9 atol = 0.1
    @test Conductor(TransPowrAAC("Peachbell"); emissivity = 0.5, absorptivity = 0.5).name ==
          "Peachbell (#6 AWG 7-wire AAC)"

    greeley = TransPowrAAAC("Greeley")
    @test greeley.equivalent_acsr_size == "795.0 (Drake)"
    @test greeley.equivalent_aac_size == "795.0"
    @test greeley.outside_diameter == TransPowrACSR("Drake").outside_diameter
    @test greeley.ac_resistance_75 ≈ 0.0263u"Ω" / 1000u"ft"
    @test TransPowrAAAC("Ames").class == "A, AA"
    @test [layer.material for layer in Stranding(greeley).layers] ==
          fill(:aluminum_alloy, 4)
    @test_throws ArgumentError TransPowrAAAC("Arbutus")
    @test length(CR.TRANSPOWR_AAAC) == 14

    # Table 7 has no specific heat for aluminum alloy, so there is no heat capacity
    # unless the user gives one.
    c = Conductor(greeley; emissivity = 0.5, absorptivity = 0.5)
    @test c.name == "Greeley (927.2 kcmil 37-wire AAAC)"
    @test c.heat_capacity === nothing
    span = Span(conductor = c, azimuth = 90u"°", latitude = 30u"°", elevation = 0u"m")
    weather = Weather(air_temperature = 25u"°C", wind_speed = 2u"ft/s",
                      wind_direction = 0u"°")
    time = SolarTime(day_of_year = 182, solar_time = 12u"hr")
    @test_throws ArgumentError transient_temperature(IEEE738(), span, weather, time,
                                                     900u"A", 50u"°C", 10u"minute")
    Cp = 900u"J/(kg*K)"  # illustrative, not a value for the alloy
    c = Conductor(greeley; emissivity = 0.5, absorptivity = 0.5, specific_heat = Cp)
    @test c.heat_capacity ≈ greeley.mass * Cp
    @test_throws ArgumentError Conductor(greeley; emissivity = 0.5, absorptivity = 0.5,
                                         specific_heat = 900)
end

@testset "TransPowr ACAR data sheet" begin
    acar = TransPowrACAR(size = "1024.5", stranding = "24/13")
    @test acar.size == "1024.5"
    @test acar.aluminum_wires == (24 => 0.1664inch)
    @test acar.alloy_wires == (13 => 0.1664inch)
    @test acar.outside_diameter == 1.165inch
    @test acar.mass ≈ 959u"lb" / 1000u"ft"
    @test acar.alloy_mass_percent ≈ 35.02u"percent"
    @test acar.ac_resistance_75 ≈ 0.0220u"Ω" / 1000u"ft"
    @test acar.ampacity == 1010u"A"
    @test TransPowrACAR(size = "1024.5", stranding = "30/7").ampacity == 1020u"A"
    @test_throws ArgumentError TransPowrACAR(size = "1024.5", stranding = "13/24")
    @test_throws ArgumentError TransPowrACAR(size = 1024.5, stranding = "24/13")
    @test_throws UndefKeywordError TransPowrACAR(size = "1024.5")
    @test length(CR.TRANSPOWR_ACAR) == 29

    # Slightly smaller than 2500 kcmil AAC Lupine and more resistive, both of which lower
    # the rating, yet rated higher; see "TransPowr rows are consistent".
    lupine = TransPowrAAC("Lupine")
    big = TransPowrACAR(size = "2493.0", stranding = "72/19")
    @test big.outside_diameter < lupine.outside_diameter
    @test big.ac_resistance_75 > lupine.ac_resistance_75
    @test big.ampacity > lupine.ampacity

    # The alloy wires fill the center; in 24/13 and 15/4 they alternate with aluminum
    # wires in the layer they half fill, as the sheet's drawings show.
    s = Stranding(acar)
    @test [layer.count for layer in s.layers] == [1, 6, 12, 18]
    @test [layer.material for layer in s.layers] ==
          [:aluminum_alloy, :aluminum_alloy, (:aluminum_alloy, :aluminum), :aluminum]
    fifteen_four = Stranding(TransPowrACAR(size = "503.6", stranding = "15/4"))
    @test [layer.material for layer in fifteen_four.layers] ==
          [:aluminum_alloy, (:aluminum_alloy, :aluminum), :aluminum]
    thirty_seven = Stranding(TransPowrACAR(size = "1024.5", stranding = "30/7"))
    @test [layer.material for layer in thirty_seven.layers] ==
          [:aluminum_alloy, :aluminum_alloy, :aluminum, :aluminum]

    # Table 7 has no specific heat for aluminum alloy.
    c = Conductor(acar; emissivity = 0.5, absorptivity = 0.5)
    @test c.name == "1024.5 kcmil 24/13 ACAR"
    @test c.diameter == 1.165inch
    @test c.heat_capacity === nothing
    Cp = 900u"J/(kg*K)"  # illustrative, not a value for the alloy
    c = Conductor(acar; emissivity = 0.5, absorptivity = 0.5, alloy_specific_heat = Cp)
    @test c.heat_capacity ≈ acar.mass * (0.6498 * 955u"J/(kg*K)" + 0.3502 * Cp)
    @test_throws ArgumentError Conductor(acar; emissivity = 0.5, absorptivity = 0.5,
                                         alloy_specific_heat = 900)
end

@testset "TransPowr ACCC/TW data sheet" begin
    drake = TransPowrACCC("drake")
    @test drake.code_word == "Drake"
    @test drake.former_code_word === nothing
    @test drake.size == "1026"
    @test drake.equivalent_acsr_size == "795"
    @test drake.aluminum_wires == 18
    @test drake.core_diameter == 0.375inch
    @test drake.outside_diameter == 1.11inch
    @test drake.aluminum_area ≈ 0.8055inch^2
    @test drake.core_mass ≈ 89u"lb" / 1000u"ft"
    @test drake.rated_strength_uls == 48000u"lbf"
    @test drake.ac_resistance_75 ≈ 0.0205u"Ω" / 1000u"ft"
    @test drake.ampacity_180 == 1770u"A"
    @test TransPowrACCC("Oceanside").former_code_word == "Ostrich"
    @test TransPowrACCC("Waco").equivalent_acsr_size === nothing
    @test TransPowrACCC("Hawk").rated_strength_uls === nothing
    @test TransPowrACCC("corpus christi").size == "1103"
    @test_throws ArgumentError TransPowrACCC("Drake/ACCC/TW")
    @test length(CR.TRANSPOWR_ACCC) == 29
    @test allunique(lowercase(row.code_word) for row in CR.TRANSPOWR_ACCC)

    s = Stranding(drake)
    @test [layer.count for layer in s.layers] == [1, 7, 11]
    @test [layer.material for layer in s.layers] == [:composite, :aluminum, :aluminum]
    @test CR.outside_diameter(s) ≈ drake.outside_diameter
    @test [layer.count for layer in Stranding(TransPowrACCC("Hawk")).layers] == [1, 6, 10]
    @test [layer.count for layer in Stranding(TransPowrACCC("Chukar II")).layers] ==
          [1, 6, 10, 14]
    @test [layer.count for layer in Stranding(TransPowrACCC("Bluebird")).layers] ==
          [1, 7, 11, 15]

    c = Conductor(drake; emissivity = 0.5, absorptivity = 0.5)
    @test c.name == "Drake (1026 kcmil 18/1 ACCC/TW)"
    @test c.diameter == 1.11inch
    @test c.stranding.layers == s.layers
    # Table 7 has no specific heat for the composite core.
    @test c.heat_capacity === nothing
    span = Span(conductor = c, azimuth = 90u"°", latitude = 30u"°", elevation = 0u"m")
    weather = Weather(air_temperature = 25u"°C", wind_speed = 2u"ft/s",
                      wind_direction = 0u"°")
    time = SolarTime(day_of_year = 182, solar_time = 12u"hr")
    @test_throws ArgumentError transient_temperature(IEEE738(), span, weather, time,
                                                     900u"A", 50u"°C", 10u"minute")
    # The resistance at 200 °C, which IEEE 738 needs above 100 °C, is not on the sheet:
    # the line through its 25 °C and 75 °C values (0.0171 and 0.0205 Ω/kft), extended.
    @test first(c.resistance[3]) == 200u"°C"
    @test last(c.resistance[3]) ≈ 0.0290u"Ω" / 1000u"ft"
    @test ustrip(u"A", steady_state_rating(IEEE738(), span, weather, time, 180u"°C")) ≈
          1770 atol = 5
    Cp = 800u"J/(kg*K)"  # illustrative, not a value for the core
    c = Conductor(drake; emissivity = 0.5, absorptivity = 0.5, core_specific_heat = Cp)
    @test c.heat_capacity ≈ drake.aluminum_mass * 955u"J/(kg*K)" + drake.core_mass * Cp
    @test_throws ArgumentError Conductor(drake; emissivity = 0.5, absorptivity = 0.5,
                                         core_specific_heat = 800)

    # The sheet's drawing of the 36/1 construction does not show its layers consistently.
    falcon = TransPowrACCC("Falcon")
    @test falcon.aluminum_wires == 36
    @test_throws ArgumentError Stranding(falcon)
    c = Conductor(falcon; emissivity = 0.5, absorptivity = 0.5)
    @test c.stranding === nothing
    @test c.name == "Falcon (2045 kcmil 36/1 ACCC/TW)"
end

# Checks each row's columns against each other, which catches most transcription errors.
@testset "TransPowr rows are consistent" begin
    # The sheets' ampacity notes (ACSR and ACCC/TW note 4, AAC note 2, ACAR note 3, AAAC
    # note 5):
    # 75 °C (and 180 °C for ACCC/TW), 25 °C air, 2 ft/s crosswind, 30° N, sea level,
    # East-West line, clear atmosphere, noon on July 1 (taken as solar noon); ε = α = 0.5
    # for a standard conductor, ε = 0.9 and α = 0.2 for E3X.
    weather = Weather(air_temperature = 25u"°C", wind_speed = 2u"ft/s",
                      wind_direction = 0u"°")
    time = SolarTime(day_of_year = 182, solar_time = 12u"hr")
    function rating(entry, ε, α, temperature = 75u"°C")
        conductor = Conductor(entry; emissivity = ε, absorptivity = α)
        span = Span(; conductor, azimuth = 90u"°", latitude = 30u"°", elevation = 0u"m")
        return steady_state_rating(IEEE738(), span, weather, time, temperature)
    end
    area(wires) = first(wires) * π / 4 * last(wires)^2
    # 60 Hz reactances at 1 ft (note 5 of the ACSR and ACCC/TW sheets): ωμ₀/2π ⋅
    # ln(1 ft / GMR), and ln(1 ft / r) / (ω 2π ε₀) with r the outside radius, which shows
    # the capacitive reactance to be in MΩ⋅kft.
    ω, μ0, ε0 = 2π * 60u"Hz", 4π * 1e-7u"H/m", 8.8541878128e-12u"F/m"
    inductive_reactance(e) = ω * μ0 / 2π * log(1u"ft" / e.gmr)
    capacitive_reactance(e) = log(1u"ft" / (e.outside_diameter / 2)) / (ω * 2π * ε0)
    sheets = ((TransPowrAAC, CR.TRANSPOWR_AAC), (TransPowrAAAC, CR.TRANSPOWR_AAAC),
              (TransPowrACAR, CR.TRANSPOWR_ACAR), (TransPowrACSR, CR.TRANSPOWR_ACSR))
    @testset "$T" for (T, rows) in sheets
        for row in rows
            e = CR.data_sheet_entry(T, row)
            stranding = Stranding(e)
            # Wire diameters are printed to 0.0001 in, the outside diameter to 0.001 in,
            # and areas to 4 significant figures.
            @test CR.outside_diameter(stranding) ≈ e.outside_diameter atol = 0.001inch
            wire_area = sum(area(l.count => l.diameter) for l in stranding.layers)
            @test wire_area ≈ e.area rtol = 0.002
            @test e.dc_resistance_20 < e.ac_resistance_25 < e.ac_resistance_75
            @test inductive_reactance(e) ≈ e.inductive_reactance rtol = 0.005
            @test capacitive_reactance(e) ≈ e.capacitive_reactance rtol = 0.005
            if e isa TransPowrACSR
                @test area(e.aluminum_wires) ≈ e.aluminum_area rtol = 0.002
                # Note 2: totals may differ slightly from the sum of the components.
                @test e.aluminum_mass + e.steel_mass ≈ e.mass rtol = 0.002
                @test e.aluminum_mass / e.mass ≈ e.aluminum_mass_percent atol = 0.002
                @test e.rated_strength_ga2 < e.rated_strength_ga3 < e.rated_strength_ga5
            end
            if e isa TransPowrACAR
                @test last(e.aluminum_wires) == last(e.alloy_wires)
                @test area(e.aluminum_wires) ≈ e.aluminum_area rtol = 0.002
                @test e.aluminum_mass_percent + e.alloy_mass_percent ≈
                      100u"percent" atol = 0.02u"percent"
                wires = CR.strands(stranding)
                @test count(wire -> wire.material === :aluminum_alloy, wires) ==
                      first(e.alloy_wires)
            end
            code_word = e isa TransPowrACAR ? nothing : e.code_word  # ACAR has none
            code_word == "-None-" && continue
            if code_word == "Sparate"
                # The sheet's 170 A is 7.8% below the 183 A computed, and 15 A below
                # Sparrow (#2 6/1, 185 A), whose diameter and resistance are nearly the
                # same; its E3X ampacity is 15 A below Sparrow's too. Left as printed.
                @test ustrip(u"A", rating(e, 0.5, 0.5)) ≈ 183.3 atol = 0.1
                @test ustrip(u"A", rating(e, 0.9, 0.2)) ≈ 198.6 atol = 0.1
            elseif e isa TransPowrACAR
                # The sheet's ACAR ampacities are 0.2% to 4.2% above those computed from
                # its own diameters and resistances, more so for larger conductors; the
                # other sheets' are not. 2493 kcmil 72/19 ACAR (1.821 in, 0.0099 Ω/kft at
                # 75 °C) is rated 1750 A, but 2500 kcmil AAC Lupine (1.823 in,
                # 0.00963 Ω/kft) only 1710 A, although less resistance at the same
                # diameter can only raise the rating. Left as printed.
                for (computed, printed) in ((rating(e, 0.5, 0.5), e.ampacity),
                                            (rating(e, 0.9, 0.2), e.ampacity_e3x))
                    @test -0.045 < computed / printed - 1 < 0.005
                end
            else
                # Ampacities are printed to the nearest 5 A.
                @test rating(e, 0.5, 0.5) ≈ e.ampacity atol = 2.5u"A" rtol = 0.012
                @test rating(e, 0.9, 0.2) ≈ e.ampacity_e3x atol = 2.5u"A" rtol = 0.012
            end
        end
    end
    @testset "TransPowrACCC" begin
        for row in CR.TRANSPOWR_ACCC
            e = CR.data_sheet_entry(TransPowrACCC, row)
            # Areas are printed to 0.0001 in², masses to 1 lb/kft. The core takes the
            # area the aluminum leaves, and the trapezoidal wires fill 91–95% of the ring
            # around it.
            @test e.area - e.aluminum_area ≈ π / 4 * e.core_diameter^2 atol = 1e-4inch^2
            ring = π / 4 * (e.outside_diameter^2 - e.core_diameter^2)
            @test 0.90 < e.aluminum_area / ring < 0.96
            # Note 2: totals may differ slightly from the sum of the components; each of
            # the three masses is rounded, so they may disagree by up to 1.5 lb/kft.
            @test e.aluminum_mass + e.core_mass ≈ e.mass atol = 1.5u"lb" / 1000u"ft"
            if e.rated_strength_uls !== nothing
                @test e.rated_strength < e.rated_strength_uls
            end
            @test e.dc_resistance_20 < e.ac_resistance_25 < e.ac_resistance_75
            @test inductive_reactance(e) ≈ e.inductive_reactance rtol = 0.005
            @test capacitive_reactance(e) ≈ e.capacitive_reactance rtol = 0.005
            @test rating(e, 0.5, 0.5) ≈ e.ampacity atol = 2.5u"A" rtol = 0.012
            @test rating(e, 0.9, 0.2) ≈ e.ampacity_e3x atol = 2.5u"A" rtol = 0.012
            # At 180 °C, with the resistance at 200 °C extended from 25 °C and 75 °C.
            T = 180u"°C"
            @test rating(e, 0.5, 0.5, T) ≈ e.ampacity_180 atol = 2.5u"A" rtol = 0.012
            @test rating(e, 0.9, 0.2, T) ≈ e.ampacity_180_e3x atol = 2.5u"A" rtol = 0.012
        end
    end
end

@testset "Listed conductors" begin
    # Every listed name is accepted by its own reader, and no name is listed twice.
    for T in (TransPowrAAC, TransPowrAAAC, TransPowrACAR, TransPowrACSR, TransPowrACCC)
        names = listed_conductors(T)
        @test !isempty(names) && allunique(names)
        @test all(name -> T(name) isa T, names)
    end
    # The ACSR sheet's 124 code words, without its row with no code word.
    @test length(listed_conductors(TransPowrACSR)) == 124
    @test !("-None-" in listed_conductors(TransPowrACSR))
    # ACAR conductors have no code words: they are named by size and stranding.
    @test "1024.5 24/13" in listed_conductors(TransPowrACAR)
    @test TransPowrACAR("1024.5 24/13").size == "1024.5"
    @test_throws ArgumentError TransPowrACAR("1024.5")
    @test_throws ArgumentError TransPowrACAR("1024.5 99/99")
end
