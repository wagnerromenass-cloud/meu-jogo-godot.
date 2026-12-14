extends "res://tests/framework/test_case.gd"

const CONFIG := preload("res://data/world/terrain_sample.tres")

var _gen: TerrainGenerator
var _scatter: ScatterGenerator


func before_each() -> void:
	_gen = TerrainGenerator.new(CONFIG)
	_scatter = ScatterGenerator.new(_gen, 42)


func _species(density: float) -> VegetationSpecies:
	var s := VegetationSpecies.new()
	s.id = &"teste"
	s.meshes = [BoxMesh.new(), BoxMesh.new()] as Array[Mesh]
	s.density = density
	s.max_slope_degrees = 90.0
	s.min_height_above_water = 0.0
	s.max_height = 1000.0
	return s


func test_deterministic() -> void:
	var s := _species(20.0)
	var area := Rect2(-30, -30, 40, 40)
	var a := _scatter.scatter(s, area)
	var b := ScatterGenerator.new(TerrainGenerator.new(CONFIG), 42).scatter(s, area)
	assert_eq(a["transforms"], b["transforms"])
	assert_eq(a["variants"], b["variants"])


func test_count_follows_density_and_scale() -> void:
	var s := _species(10.0)
	var area := Rect2(-40, 20, 20, 20)
	var full: Array = _scatter.scatter(s, area, 1.0)["transforms"]
	var half: Array = _scatter.scatter(s, area, 0.5)["transforms"]
	assert_eq(full.size(), 40, "sem exclusões: 400 m² × 10/100 m²")
	assert_eq(half.size(), 20)


func test_respects_water_and_area() -> void:
	var s := _species(30.0)
	s.min_height_above_water = 0.3
	var c := CONFIG.lake_center
	var area := Rect2(c.x - 25, c.y - 25, 50, 50)
	var result: Array[Transform3D] = _scatter.scatter(s, area)["transforms"]
	assert_true(result.size() > 0)
	for t in result:
		assert_true(area.has_point(Vector2(t.origin.x, t.origin.z)), "dentro da área")
		assert_true(
			_gen.height_at(t.origin.x, t.origin.z) >= CONFIG.water_level + 0.3, "fora d'água"
		)


func test_respects_slope_and_clearing() -> void:
	var s := _species(30.0)
	s.max_slope_degrees = 10.0
	s.clearing_margin = 2.0
	var result: Array[Transform3D] = _scatter.scatter(s, Rect2(-64, -64, 128, 128))["transforms"]
	var limit := CONFIG.clearing_radius + 2.0
	for t in result:
		assert_true(_gen.slope_degrees_at(t.origin.x, t.origin.z) <= 10.0)
		assert_true(Vector2(t.origin.x, t.origin.z).distance_to(CONFIG.clearing_center) >= limit)


func test_scale_range_sink_and_variants() -> void:
	var s := _species(20.0)
	s.scale_min = 0.5
	s.scale_max = 0.8
	s.sink = 0.25
	var result := _scatter.scatter(s, Rect2(-30, 20, 30, 30))
	var transforms: Array[Transform3D] = result["transforms"]
	var variants: PackedInt32Array = result["variants"]
	assert_eq(variants.size(), transforms.size())
	assert_true(variants.has(0) and variants.has(1), "usa as duas variantes")
	for t in transforms:
		var sc := t.basis.get_scale().x
		assert_true(sc >= 0.5 - 0.001 and sc <= 0.8 + 0.001, "escala %s" % sc)
		assert_almost_eq(t.origin.y, _gen.height_at(t.origin.x, t.origin.z) - 0.25, 0.0001)


func test_noise_mask_reduces_count() -> void:
	var s := _species(20.0)
	var area := Rect2(-60, -60, 100, 100)
	var all_count: int = (_scatter.scatter(s, area)["transforms"] as Array).size()
	s.noise_min = 0.6
	var masked: int = (_scatter.scatter(s, area)["transforms"] as Array).size()
	assert_true(masked < all_count * 0.7, "máscara forma manchas: %d de %d" % [masked, all_count])
	assert_true(masked > 0)
