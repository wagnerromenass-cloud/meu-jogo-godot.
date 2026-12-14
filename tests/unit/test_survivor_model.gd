extends "res://tests/framework/test_case.gd"

const ModelScene := preload("res://scenes/player/survivor_model.tscn")

var _model: SurvivorModel


func before_each() -> void:
	_model = ModelScene.instantiate()
	add_child(_model)


func after_each() -> void:
	_model.free()


func test_bone_regions() -> void:
	assert_eq(SurvivorModel.region_for_bone("DEF-head"), &"head")
	assert_eq(SurvivorModel.region_for_bone("DEF-hand.L"), &"skin")
	assert_eq(SurvivorModel.region_for_bone("DEF-f_index.02.R"), &"skin")
	assert_eq(SurvivorModel.region_for_bone("DEF-forearm.R"), &"sleeve")
	assert_eq(SurvivorModel.region_for_bone("DEF-spine.002"), &"shirt")
	assert_eq(SurvivorModel.region_for_bone("DEF-thigh.L"), &"pants")
	assert_eq(SurvivorModel.region_for_bone("DEF-toe.R"), &"boots")
	assert_eq(SurvivorModel.region_for_bone("root"), &"shirt", "padrão")


func test_outfit_mesh_has_vertex_colors_and_keeps_skinning() -> void:
	var mesh := _model.mesh_instance.mesh
	assert_eq(mesh.get_surface_count(), 2)
	var seen: Array[Color] = []
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		assert_eq(colors.size(), vertices.size(), "uma cor por vértice")
		assert_false((arrays[Mesh.ARRAY_BONES] as PackedInt32Array).is_empty(), "mantém ossos")
		for c in colors:
			if not _has_color(seen, c):
				seen.append(c)
	for region: StringName in [&"skin", &"shirt", &"pants", &"boots", &"cap"]:
		assert_true(_has_color(seen, _model.colors[region]), "região %s presente" % region)


func test_outfit_mesh_is_cached_between_instances() -> void:
	var other: SurvivorModel = ModelScene.instantiate()
	add_child(other)
	assert_eq(other.mesh_instance.mesh, _model.mesh_instance.mesh)
	other.free()


func test_game_animation_names_exist_and_loop() -> void:
	var player := _model.animation_player
	for anim_name: StringName in SurvivorModel.ANIMATION_ALIASES.values():
		assert_true(player.has_animation(anim_name), "animação %s" % anim_name)
	for looped in [&"idle", &"walk", &"run"]:
		assert_eq(
			player.get_animation(looped).loop_mode, Animation.LOOP_LINEAR, "%s em loop" % looped
		)


func test_backpack_follows_spine() -> void:
	assert_eq(_model.backpack_attachment.bone_name, "DEF-spine.003")
	assert_true(_model.skeleton.find_bone("DEF-spine.003") >= 0)


## Cores por vértice são guardadas em 8 bits: compara com tolerância.
static func _has_color(list: Array[Color], color: Color) -> bool:
	for c in list:
		if absf(c.r - color.r) + absf(c.g - color.g) + absf(c.b - color.b) < 0.02:
			return true
	return false


func test_aliases_point_to_the_right_pack_animations() -> void:
	var player := _model.animation_player
	var expected := {&"idle": &"Idle", &"walk": &"Walk", &"run": &"Jog_Fwd", &"air": &"Jump"}
	for alias: StringName in expected:
		assert_eq(player.get_animation(alias), player.get_animation(expected[alias]), "%s" % alias)
