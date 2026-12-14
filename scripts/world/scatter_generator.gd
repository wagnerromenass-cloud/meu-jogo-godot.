class_name ScatterGenerator
extends RefCounted
## Distribui instâncias de uma VegetationSpecies numa área, respeitando água, inclinação, altura,
## máscara de ruído e clareira. Puro e determinístico (mesma semente → mesmas transformações).

var generator: TerrainGenerator
var world_seed: int

var _mask := FastNoiseLite.new()


func _init(terrain_generator: TerrainGenerator, seed_value: int) -> void:
	generator = terrain_generator
	world_seed = seed_value
	_mask.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_mask.fractal_octaves = 2


## Transformações (com índice do modelo em `variants`) para `species` dentro de `rect`.
## `density_scale` multiplica a densidade (presets). Retorna {"transforms", "variants"}.
func scatter(species: VegetationSpecies, rect: Rect2, density_scale: float = 1.0) -> Dictionary:
	var transforms: Array[Transform3D] = []
	var variants := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, species.id, rect.position])
	_mask.seed = world_seed + hash(species.id)
	_mask.frequency = species.noise_frequency
	var cfg := generator.config
	var attempts := int(roundf(rect.get_area() / 100.0 * species.density * density_scale))
	var variant_count := maxi(species.scenes.size() + species.meshes.size(), 1)
	for i in attempts:
		var x := rect.position.x + rng.randf() * rect.size.x
		var z := rect.position.y + rng.randf() * rect.size.y
		# Consome sempre os mesmos números por tentativa (determinismo independe das rejeições).
		var yaw := rng.randf() * TAU
		var scale_t := rng.randf()
		var variant := rng.randi() % variant_count
		if not _accepts(species, x, z, cfg):
			continue
		var normal := generator.normal_at(x, z)
		var up := Vector3.UP.lerp(normal, species.align_to_normal).normalized()
		var basis := _basis_from_up(up).rotated(up, yaw)
		var s := lerpf(species.scale_min, species.scale_max, scale_t)
		var origin := Vector3(x, generator.height_at(x, z) - species.sink, z)
		transforms.append(Transform3D(basis.scaled_local(Vector3.ONE * s), origin))
		variants.append(variant)
	return {"transforms": transforms, "variants": variants}


func _accepts(species: VegetationSpecies, x: float, z: float, cfg: TerrainConfig) -> bool:
	if species.clearing_margin > 0.0:
		var d := Vector2(x, z).distance_to(cfg.clearing_center)
		if d < cfg.clearing_radius + species.clearing_margin:
			return false
	if species.noise_min > 0.0:
		var n := _mask.get_noise_2d(x, z) * 0.5 + 0.5
		if n < species.noise_min:
			return false
	var h := generator.height_at(x, z)
	if h < cfg.water_level + species.min_height_above_water or h > species.max_height:
		return false
	return generator.slope_degrees_at(x, z) <= species.max_slope_degrees


static func _basis_from_up(up: Vector3) -> Basis:
	if up.is_equal_approx(Vector3.UP):
		return Basis.IDENTITY
	var axis := Vector3.UP.cross(up).normalized()
	return Basis(axis, Vector3.UP.angle_to(up))
