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
