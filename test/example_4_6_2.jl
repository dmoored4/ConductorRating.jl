# IEEE 738-2023 §4.6.2: with the §4.6.1 conductor and weather, a current of 1000 A gives a
# steady-state conductor temperature of 97.5 °C (printed to 0.1 °C).

T = steady_state_temperature(DRAKE_LINE, EXAMPLE_WEATHER, EXAMPLE_SUN, 1000u"A")
# Compared as plain °C: Unitful's ≈ does not apply `atol` correctly to °C quantities.
@test ustrip(u"°C", T) ≈ 97.5 atol = 0.05

# Consistency: the rating at that temperature is the current we started from.
@test steady_state_rating(DRAKE_LINE, EXAMPLE_WEATHER, EXAMPLE_SUN, T) ≈ 1000u"A" rtol = 1e-9
