# IEEE 738-2023 §4.6.2: with the §4.6.1 conductor and weather, a current of 1000 A gives a
# steady-state conductor temperature of 97.5 °C (printed to 0.1 °C).

T = steady_state_temperature(IEEE738(), DRAKE_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME, 1000u"A")
# Compared as plain °C: Unitful's ≈ does not apply `atol` correctly to °C quantities.
@test ustrip(u"°C", T) ≈ 97.5 atol = 0.05

# Consistency: the rating at that temperature is the current we started from.
@test steady_state_rating(IEEE738(), DRAKE_SPAN, EXAMPLE_WEATHER, EXAMPLE_TIME, T) ≈
      1000u"A" rtol = 1e-9

# §4.6.3: at 1200 A the conductor settles at 119.6 °C. Above 100 °C, Eq. (33) needs
# R(200 °C); the standard gives 1.220e-4 Ω/m for this example.
hot_drake = Conductor(
    diameter = 28.14u"mm",
    emissivity = 0.8,
    absorptivity = 0.8,
    resistance = (25u"°C" => 7.283e-5u"Ω/m", 75u"°C" => 8.688e-5u"Ω/m",
                  200u"°C" => 1.220e-4u"Ω/m"),
)
hot_span = Span(conductor = hot_drake, azimuth = 90u"°", latitude = 30u"°", elevation = 0u"m")
T_hot = steady_state_temperature(IEEE738(), hot_span, EXAMPLE_WEATHER, EXAMPLE_TIME, 1200u"A")
@test ustrip(u"°C", T_hot) ≈ 119.6 atol = 0.05
