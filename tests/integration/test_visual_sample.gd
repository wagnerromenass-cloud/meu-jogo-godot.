extends "res://tests/framework/test_case.gd"

const SampleScene := preload("res://scenes/world/visual_sample.tscn")
const PlayerScene := preload("res://scenes/player/player.tscn")

var _sample: VisualSample


func before_each() -> void:
	_sample = SampleScene.instantiate()
	add_child(_sample)


func after_each() -> void:
	Settings.set_quality(Settings.DEFAULT_QUALITY, false)
	_sample.free()


func test_world_is_built_with_all_parts() -> void:
	assert_not_null(_sample.terrain.mesh)
	assert_not_null(_sample.backdrop.mesh)
	assert_true(_sample.terrain_shape.shape is HeightMapShape3D)
	assert_true(_sample.vegetation.instance_count > 1000)
	assert_not_null(_sample.get_node_or_null("%PlayerSpawn"))
	var cfg := _sample.terrain_config
	assert_almost_eq(_sample.water.position.y, cfg.water_level, 0.001)
	assert_almost_eq(_sample.water.position.x, cfg.lake_center.x, 0.001)


func test_collision_layer_is_world() -> void:
	var body: StaticBody3D = _sample.get_node("TerrainBody")
	assert_eq(body.collision_layer, PhysicsLayers.WORLD)


func test_player_lands_on_terrain_at_spawn() -> void:
	var player: Player = PlayerScene.instantiate()
	add_child(player)
	var spawn: Node3D = _sample.get_node("%PlayerSpawn")
	player.global_position = spawn.global_position
	await wait_physics_frames(60)
	var ground := _sample.ground_height(player.global_position.x, player.global_position.z)
	assert_true(player.is_on_floor(), "apoiado no chão")
	assert_almost_eq(player.global_position.y, ground, 0.15)
	player.free()


func test_quality_change_updates_water_and_vegetation() -> void:
	Settings.set_quality(&"high", false)
	var high_count := _sample.vegetation.instance_count
	Settings.set_quality(&"economy", false)
	assert_eq(int(_sample.water_material.get_shader_parameter(&"quality")), 0)
	assert_true(_sample.vegetation.instance_count < high_count)


func test_atmosphere_follows_hour() -> void:
	var atm := _sample.atmosphere
	atm.follow_world_clock = false
	atm.set_hour(12.0)
	assert_true(atm.sun.visible)
	assert_true(atm.sun.light_energy > 1.0)
	var noon_ambient := atm.environment.environment.ambient_light_energy
	atm.set_hour(1.0)
	assert_false(atm.sun.visible, "sol some à noite")
	assert_true(atm.moon.visible, "lua aparece à noite")
	assert_true(atm.environment.environment.ambient_light_energy < noon_ambient)
	# Luz vem de cima ao meio-dia: a luz aponta para baixo (-Z local = direção da luz).
	atm.set_hour(12.0)
	assert_true(atm.sun.global_transform.basis.z.y > 0.8)


func test_foliage_fill_is_weaker_at_night() -> void:
	var atm := _sample.atmosphere
	atm.follow_world_clock = false
	atm.set_hour(12.0)
	var day_fill := atm.current_foliage_fill
	atm.set_hour(1.0)
	var night_fill := atm.current_foliage_fill
	assert_true(day_fill > 0.05, "copas recebem preenchimento de dia")
	assert_true(night_fill < day_fill * 0.5, "preenchimento cai à noite")


func test_atmosphere_applies_preset() -> void:
	var atm := _sample.atmosphere
	Settings.set_quality(&"economy", false)
	assert_false(atm.sun.shadow_enabled)
	assert_false(atm.environment.environment.glow_enabled)
	Settings.set_quality(&"high", false)
	assert_true(atm.sun.shadow_enabled)
	assert_almost_eq(atm.sun.directional_shadow_max_distance, 50.0, 0.01)
