extends "res://tests/framework/test_case.gd"

const CONFIG := preload("res://data/world/terrain_sample.tres")
const TREES := preload("res://data/vegetation/common_trees.tres")
const GRASS := preload("res://data/vegetation/grass_carpet.tres")
const HIGH := preload("res://data/config/quality_high.tres")
const ECONOMY := preload("res://data/config/quality_economy.tres")

var _layer: VegetationLayer
var _scatter: ScatterGenerator
var _area := Rect2(-64, -64, 128, 128)


func before_each() -> void:
	_scatter = ScatterGenerator.new(TerrainGenerator.new(CONFIG), CONFIG.seed)
	_layer = VegetationLayer.new()
	_layer.species = [TREES, GRASS] as Array[VegetationSpecies]
	add_child(_layer)


func after_each() -> void:
	_layer.free()


func _instances_of(prefix: String) -> int:
	var total := 0
	for child in _layer.get_children():
		if child.name.begins_with(prefix):
			total += (child as MultiMeshInstance3D).multimesh.instance_count
	return total


func test_species_meshes_use_project_materials() -> void:
	for mesh in TREES.get_meshes():
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			assert_true(mat is ShaderMaterial, "material do projeto")
			assert_true(mat.resource_path.begins_with("res://data/vegetation/materials/"))


func test_build_creates_multimeshes_per_cell() -> void:
	watch_signals(_layer)
	_layer.build(_scatter, _area, HIGH)
	assert_signal_emitted(_layer, "built", 1)
	assert_true(_layer.get_child_count() > 4)
	assert_true(_instances_of("common_trees") > 20, "árvores: %d" % _instances_of("common_trees"))
	assert_true(_instances_of("grass_carpet") > 5000, "grama: %d" % _instances_of("grass_carpet"))
	var total := _instances_of("common_trees") + _instances_of("grass_carpet")
	assert_eq(_layer.instance_count, total)
	for child in _layer.get_children():
		assert_true(child is MultiMeshInstance3D)


func test_preset_controls_density_distance_and_shadows() -> void:
	_layer.build(_scatter, _area, HIGH)
	var grass_high := _instances_of("grass_carpet")
	var tree_high := _instances_of("common_trees")
	var shadows_on := false
	for child: MultiMeshInstance3D in _layer.get_children():
		if child.name.begins_with("common_trees"):
			shadows_on = child.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			assert_almost_eq(child.visibility_range_end, minf(160.0, HIGH.view_distance), 0.01)
		else:
			assert_eq(child.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert_almost_eq(child.visibility_range_end, HIGH.detail_distance, 0.01)
	assert_true(shadows_on, "árvores fazem sombra no Alto")
	_layer.rebuild(ECONOMY)
	assert_true(_instances_of("grass_carpet") < grass_high * 0.4, "Economia: menos grama")
	assert_true(_instances_of("common_trees") < tree_high, "Economia: menos árvores")
	for child: MultiMeshInstance3D in _layer.get_children():
		assert_eq(child.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func test_detail_material_shrinks_before_visibility_end() -> void:
	_layer.build(_scatter, _area, HIGH)
	var mat := GRASS.get_meshes()[0].surface_get_material(0) as ShaderMaterial
	var end: float = mat.get_shader_parameter(&"shrink_end")
	assert_true(end <= HIGH.detail_distance, "some antes do corte")
	assert_true(float(mat.get_shader_parameter(&"shrink_start")) < end)


func test_rebuild_does_not_leak_nodes() -> void:
	_layer.build(_scatter, _area, HIGH)
	var count := _layer.get_child_count()
	_layer.rebuild(HIGH)
	await wait_frames(1)
	assert_eq(_layer.get_child_count(), count)
