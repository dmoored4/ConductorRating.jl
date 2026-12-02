# The inputs of the IEEE 738-2023 §4.6.1 worked example: 795 kcmil 26/7 Drake ACSR on a
# line running East-West at sea level, 30° N, 11:00 solar time on June 10, clear
# atmosphere, 0.61 m/s wind perpendicular to the line.

const DRAKE = Conductor(
    diameter = 28.14u"mm",
    emissivity = 0.8,
    absorptivity = 0.8,
    resistance = (25u"°C" => 7.283e-5u"Ω/m", 75u"°C" => 8.688e-5u"Ω/m"),
)

const DRAKE_SPAN = Span(conductor = DRAKE, azimuth = 90u"°", latitude = 30u"°",
                        elevation = 0u"m")

# Wind from the North is perpendicular to an East-West span.
const EXAMPLE_WEATHER = Weather(
    air_temperature = 40u"°C",
    wind_speed = 0.61u"m/s",
    wind_direction = 0u"°",
)

const EXAMPLE_TIME = SolarTime(day_of_year = 161, solar_time = 11u"hr")

# §4.6.3 adds what transient calculations need: R(200 °C), taking resistance to rise
# linearly above 100 °C, and the heat capacity from the nominal masses of the steel core
# and the aluminum strands, with the specific heats of Table 7 (Eq. 34).
const TRANSIENT_DRAKE = Conductor(
    diameter = 28.14u"mm",
    emissivity = 0.8,
    absorptivity = 0.8,
    resistance = (25u"°C" => 7.283e-5u"Ω/m", 75u"°C" => 8.688e-5u"Ω/m",
                  200u"°C" => 1.220e-4u"Ω/m"),
    heat_capacity = E.heat_capacity((0.5126u"kg/m" => 476u"J/(kg*K)",  # galvanized steel
                                     1.116u"kg/m" => 955u"J/(kg*K)")),  # aluminum
)

const TRANSIENT_SPAN = Span(conductor = TRANSIENT_DRAKE, azimuth = 90u"°",
                            latitude = 30u"°", elevation = 0u"m")
