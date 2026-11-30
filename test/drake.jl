# The conductor, line, weather and sun of the IEEE 738-2023 §4.6.1 worked example:
# 795 kcmil 26/7 Drake ACSR, 11:00 solar time on June 10 at 30° N, line running East-West
# at sea level, clear atmosphere.

const DRAKE = Conductor(
    diameter = 28.14u"mm",
    emissivity = 0.8,
    absorptivity = 0.8,
    resistance = (25u"°C" => 7.283e-5u"Ω/m", 75u"°C" => 8.688e-5u"Ω/m"),
)

const DRAKE_LINE = OverheadLine(conductor = DRAKE, azimuth = 90u"°", elevation = 0u"m")

const EXAMPLE_WEATHER = Weather(
    air_temperature = 40u"°C",
    wind_speed = 0.61u"m/s",
    wind_angle = 90u"°",
)

const EXAMPLE_SUN = IEEE738Sun(latitude = 30u"°", day_of_year = 161, solar_time = 11u"hr")
