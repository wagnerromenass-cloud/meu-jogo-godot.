class_name Atmosphere
extends Node3D
## Luz e clima visual: sol, lua, céu, névoa, luz ambiente e vento, guiados pela hora do
## WorldClock e pelo preset de qualidade. Só ajusta propriedades (nada é criado por frame).

## Recalcula quando a hora andar mais que isso (h). 0,01 h ≈ 0,5 s de jogo.
const HOUR_EPSILON := 0.01
const WIND_UPDATE_INTERVAL := 0.1

@export var curve: DayNightCurve
## false = usa `fixed_hour` (screenshots, testes, cenas de menu).
@export var follow_world_clock: bool = true
@export_range(0.0, 24.0) var fixed_hour: float = 10.0
@export var base_wind_strength: float = 1.0
@export var wind_direction: Vector2 = Vector2(1.0, 0.35)
## Preenchimento de luz das copas (fração do albedo) com luz ambiente máxima.
@export var foliage_fill: float = 0.18

var current_hour: float = -1.0
var current_foliage_fill: float = 0.0

var _wind_timer: float = 0.0
var _sky_material: ShaderMaterial

@onready var environment: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $Sun
@onready var moon: DirectionalLight3D = $Moon


func _ready() -> void:
	_sky_material = environment.environment.sky.sky_material as ShaderMaterial
	moon.shadow_enabled = false
	apply_preset(Settings.get_preset())
	Settings.quality_changed.connect(apply_preset)
	RenderingServer.global_shader_parameter_set(&"wind_direction", wind_direction.normalized())
	set_hour(_target_hour())


func _exit_tree() -> void:
	if Settings.quality_changed.is_connected(apply_preset):
		Settings.quality_changed.disconnect(apply_preset)


func _process(delta: float) -> void:
	var hour := _target_hour()
	if absf(hour - current_hour) > HOUR_EPSILON:
		set_hour(hour)
	_wind_timer += delta
	if _wind_timer >= WIND_UPDATE_INTERVAL:
		_wind_timer = 0.0
		var t := Time.get_ticks_msec() * 0.001
		var gust := 0.75 + 0.25 * sin(t * 0.21) + 0.15 * sin(t * 0.67)
		RenderingServer.global_shader_parameter_set(&"wind_strength", base_wind_strength * gust)


## Aplica a iluminação de uma hora (0–24).
func set_hour(hour: float) -> void:
	current_hour = hour
	var env := environment.environment
	var sun_dir := curve.sun_direction(hour)
	var sun_up := curve.is_sun_up(hour)
	_point_light(sun, sun_dir)
	sun.light_color = curve.sample_color(curve.sun_color, hour, Color.WHITE)
	sun.light_energy = curve.sample_value(curve.sun_energy, hour, 1.0) if sun_up else 0.0
	sun.visible = sun_up
	var moon_dir := (-sun_dir).normalized()
	moon_dir.y = absf(moon_dir.y) + 0.35
	moon_dir = moon_dir.normalized()
	_point_light(moon, moon_dir)
	var night := curve.sample_value(curve.night_amount, hour, 0.0)
	moon.light_color = curve.moon_color
	moon.light_energy = curve.moon_energy * night
	moon.visible = night > 0.05

	_sky_material.set_shader_parameter(&"sun_direction", sun_dir)
	_sky_material.set_shader_parameter(&"moon_direction", moon_dir)
	_sky_material.set_shader_parameter(&"sun_color", sun.light_color)
	_sky_material.set_shader_parameter(&"night_amount", night)
	var top := curve.sample_color(curve.sky_top, hour, Color(0.24, 0.45, 0.78))
	var horizon := curve.sample_color(curve.sky_horizon, hour, Color(0.72, 0.82, 0.9))
	_sky_material.set_shader_parameter(&"top_color", top)
	_sky_material.set_shader_parameter(&"horizon_color", horizon)
	_sky_material.set_shader_parameter(&"cloud_light", horizon.lerp(Color.WHITE, 0.6))
	_sky_material.set_shader_parameter(&"cloud_shadow", top.lerp(horizon, 0.5).darkened(0.25))

	env.ambient_light_energy = curve.sample_value(curve.ambient_energy, hour, 1.0)
	current_foliage_fill = foliage_fill * env.ambient_light_energy * (1.0 - night * 0.8)
	RenderingServer.global_shader_parameter_set(&"foliage_fill", current_foliage_fill)
	env.fog_light_color = curve.sample_color(curve.fog_color, hour, horizon)
	env.fog_density = curve.sample_value(curve.fog_density, hour, 0.004)
	env.fog_height_density = curve.sample_value(curve.fog_height_density, hour, 0.0)


## Aplica as opções do preset (sombras, nuvens, pós-processamento).
func apply_preset(preset: QualityPreset) -> void:
	var env := environment.environment
	sun.shadow_enabled = preset.shadows_enabled
	sun.directional_shadow_max_distance = preset.shadow_distance
	_sky_material.set_shader_parameter(&"cloud_layers", preset.cloud_layers)
	env.glow_enabled = preset.post_processing
	env.adjustment_enabled = preset.post_processing


func _target_hour() -> float:
	return WorldClock.time_of_day if follow_world_clock else fixed_hour


## Aponta a luz direcional para que ela venha de `to_light` (direção para a fonte).
static func _point_light(light: DirectionalLight3D, to_light: Vector3) -> void:
	var forward := -to_light.normalized()
	var up := Vector3.UP if absf(forward.y) < 0.99 else Vector3.FORWARD
	light.basis = Basis.looking_at(forward, up)
