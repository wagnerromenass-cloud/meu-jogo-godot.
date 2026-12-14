class_name TerrainGenerator
extends RefCounted
## Altura do terreno em qualquer ponto (x, z), determinística pela semente do TerrainConfig.
## Puro: não cria nós; seguro para threads (cada thread usa a sua instância).
## Reutilizado pelos chunks da Fase 2.

const NORMAL_STEP := 0.5

var config: TerrainConfig

var _hills := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _ridges := FastNoiseLite.new()
var _shore := FastNoiseLite.new()


func _init(terrain_config: TerrainConfig) -> void:
	config = terrain_config
	_setup(_hills, config.seed, config.hill_frequency, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 4)
	_setup(_detail, config.seed + 1, config.detail_frequency, FastNoiseLite.TYPE_SIMPLEX, 2)
	_setup(_ridges, config.seed + 2, config.mountain_frequency, FastNoiseLite.TYPE_SIMPLEX, 5)
	_ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_setup(_shore, config.seed + 3, 0.08, FastNoiseLite.TYPE_SIMPLEX, 1)


## Altura (m) no ponto do mundo (x, z).
func height_at(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := _hills.get_noise_2d(x, z) * config.hill_amplitude
	h += _detail.get_noise_2d(x, z) * config.detail_amplitude
	# Terra firme fica sempre acima da água; só a bacia do lago desce abaixo dela.
	h = _smooth_max(h, config.water_level + config.min_land_height, 2.0)
	# Clareira: aplaina em volta do ponto de nascimento.
	var clear_t := _falloff(p.distance_to(config.clearing_center), config.clearing_radius)
	h = lerpf(h, 0.3, clear_t)
	# Montanhas: sobem a partir de mountain_start; cristas por ruído "ridged".
	var mountain_t := smoothstep(
		config.mountain_start, config.mountain_start + config.mountain_width, p.length()
	)
	if mountain_t > 0.0:
		var ridge := 0.55 + 0.45 * _ridges.get_noise_2d(x, z)
		h += mountain_t * mountain_t * config.mountain_height * ridge
	# Lago: bacia com margem irregular.
	var shore_noise := _shore.get_noise_2d(x, z) * config.lake_radius * 0.18
	var lake_dist := p.distance_to(config.lake_center) + shore_noise
	var lake_t := _falloff(lake_dist, config.lake_radius)
	if lake_t > 0.0:
		h = lerpf(h, config.water_level - config.lake_depth, lake_t)
	return h


## Normal da superfície (diferenças centrais).
func normal_at(x: float, z: float) -> Vector3:
	var hl := height_at(x - NORMAL_STEP, z)
	var hr := height_at(x + NORMAL_STEP, z)
	var hd := height_at(x, z - NORMAL_STEP)
	var hu := height_at(x, z + NORMAL_STEP)
	return Vector3(hl - hr, 2.0 * NORMAL_STEP, hd - hu).normalized()


## Inclinação em graus (0 = plano).
func slope_degrees_at(x: float, z: float) -> float:
	return rad_to_deg(acos(clampf(normal_at(x, z).y, -1.0, 1.0)))


func is_under_water(x: float, z: float) -> bool:
	return height_at(x, z) < config.water_level


## Máximo suave (sem quina) entre a e b; k = largura da transição.
static func _smooth_max(a: float, b: float, k: float) -> float:
	var t := clampf(0.5 + 0.5 * (a - b) / k, 0.0, 1.0)
	return lerpf(b, a, t) + k * t * (1.0 - t)


## 1 no centro, 0 a partir do raio, transição suave no último terço.
static func _falloff(distance: float, radius: float) -> float:
	return 1.0 - smoothstep(radius * 0.55, radius, distance)


static func _setup(
	noise: FastNoiseLite, noise_seed: int, frequency: float, type: int, octaves: int
) -> void:
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.noise_type = type as FastNoiseLite.NoiseType
	noise.fractal_octaves = octaves
