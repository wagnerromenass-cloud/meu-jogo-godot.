extends "res://tests/framework/test_case.gd"

const CONFIG := preload("res://data/world/terrain_sample.tres")

var _gen: TerrainGenerator


func before_each() -> void:
	_gen = TerrainGenerator.new(CONFIG)


func test_deterministic_for_same_seed() -> void:
	var other := TerrainGenerator.new(CONFIG)
	for p in [Vector2(0, 0), Vector2(13.5, -7.25), Vector2(-50, 40), Vector2(200, -300)]:
		assert_eq(_gen.height_at(p.x, p.y), other.height_at(p.x, p.y))


func test_other_seed_changes_terrain() -> void:
	var cfg: TerrainConfig = CONFIG.duplicate()
	cfg.seed = CONFIG.seed + 99
	var other := TerrainGenerator.new(cfg)
	var differs := false
	for i in 20:
		var x := -40.0 + i * 4.0
		if absf(_gen.height_at(x, 30.0) - other.height_at(x, 30.0)) > 0.05:
			differs = true
	assert_true(differs)


func test_lake_center_is_under_water_and_deep_enough() -> void:
	var c := CONFIG.lake_center
	assert_true(_gen.is_under_water(c.x, c.y))
	assert_true(_gen.height_at(c.x, c.y) < CONFIG.water_level - 1.5, "lago com profundidade")


func test_land_outside_lake_stays_above_water() -> void:
	var half := CONFIG.playable_size * 0.5
	var lake_reach := CONFIG.lake_radius * 1.25
	for zi in 33:
		for xi in 33:
			var x := -half + xi * 4.0
			var z := -half + zi * 4.0
			if Vector2(x, z).distance_to(CONFIG.lake_center) < lake_reach:
				continue
			assert_true(
				_gen.height_at(x, z) > CONFIG.water_level + 0.2, "terra seca em (%s, %s)" % [x, z]
			)


func test_clearing_is_flat_and_walkable() -> void:
	var c := CONFIG.clearing_center
	for p in [Vector2.ZERO, Vector2(2, 0), Vector2(0, -2), Vector2(-2, 2)]:
		assert_true(_gen.slope_degrees_at(c.x + p.x, c.y + p.y) < 8.0, "clareira plana")
	assert_almost_eq(_gen.height_at(c.x, c.y), 0.3, 0.05)


func test_mountains_rise_beyond_playable_area() -> void:
	var inner := _gen.height_at(0.0, -20.0)
	var far := 0.0
	for angle in 8:
		var dir := Vector2.RIGHT.rotated(angle * TAU / 8.0)
		far += _gen.height_at(dir.x * 250.0, dir.y * 250.0)
	assert_true(far / 8.0 > inner + 25.0, "montanhas ao redor: média %.1f m" % (far / 8.0))


func test_normal_is_unit_and_up_on_flat_ground() -> void:
	var c := CONFIG.clearing_center
	var n := _gen.normal_at(c.x, c.y)
	assert_almost_eq(n.length(), 1.0, 0.0001)
	assert_true(n.y > 0.99)
