class_name DayNightCurve
extends Resource
## Cores e intensidades ao longo do dia. Gradientes/curvas usam a posição hora/24 (0..1).
## Lido por Atmosphere; a Fase 5 acrescenta dormir e eventos, sem mudar este formato.

@export_group("Sol")
@export var sunrise_hour: float = 6.0
@export var sunset_hour: float = 19.5
## Elevação máxima do sol ao meio-dia (graus).
@export var max_sun_elevation: float = 62.0
## Direção (graus, em torno de Y) de onde o sol nasce.
@export var sun_azimuth: float = -35.0
@export var sun_color: Gradient
@export var sun_energy: Curve
@export var moon_energy: float = 0.25
@export var moon_color: Color = Color(0.55, 0.65, 0.95)

@export_group("Céu")
@export var sky_top: Gradient
@export var sky_horizon: Gradient
## 0 de dia, 1 à noite (estrelas, lua).
@export var night_amount: Curve

@export_group("Ambiente e névoa")
@export var ambient_energy: Curve
@export var fog_color: Gradient
@export var fog_density: Curve
## Névoa de vale (densidade por altura): forte no amanhecer.
@export var fog_height_density: Curve


static func hour_to_offset(hour: float) -> float:
	return fposmod(hour, 24.0) / 24.0


## Fração do arco diurno (0 no nascer, 1 no pôr); fora do dia < 0 ou > 1.
func day_fraction(hour: float) -> float:
	return (fposmod(hour, 24.0) - sunrise_hour) / (sunset_hour - sunrise_hour)


func is_sun_up(hour: float) -> bool:
	var f := day_fraction(hour)
	return f > 0.0 and f < 1.0


## Direção PARA o sol (vetor unitário do mundo). Abaixo do horizonte à noite.
func sun_direction(hour: float) -> Vector3:
	var f := day_fraction(hour)
	var elevation := sin(f * PI) * deg_to_rad(max_sun_elevation)
	if f <= 0.0 or f >= 1.0:
		elevation = -deg_to_rad(20.0)
	var azimuth := deg_to_rad(sun_azimuth) + f * PI
	return Vector3(cos(azimuth) * cos(elevation), sin(elevation), sin(azimuth) * cos(elevation))


func sample_color(gradient: Gradient, hour: float, fallback: Color) -> Color:
	return gradient.sample(hour_to_offset(hour)) if gradient != null else fallback


func sample_value(curve: Curve, hour: float, fallback: float) -> float:
	return curve.sample_baked(hour_to_offset(hour)) if curve != null else fallback
