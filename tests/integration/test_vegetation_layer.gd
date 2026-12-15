extends "res://tests/framework/test_case.gd"

const CONFIG := preload("res://data/world/terrain_sample.tres")
const TREES := preload("res://data/vegetation/firs.tres")
const ROCKS := preload("res://data/vegetation/rocks.tres")
const GRASS := preload("res://data/vegetation/grass_carpet.tres")
const FAR := preload("res://data/vegetation/firs_far.tres")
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


func _instances_of(prefix: String, part: String = "") -> int:
	var total := 0
	for child in _layer.get_children():
		if child.name.begins_with(prefix) and (part.is_empty() or part in String(child.name)):
			total += (child as MultiMeshInstance3D).multimesh.instance_count
	return total


func _children_with(part: String) -> Array[MultiMeshInstance3D]:
	var list: Array[MultiMeshInstance3D] = []
	for child in _layer.get_children():
		if part in String(child.name):
			list.append(child)
	return list


func test_species_meshes_use_project_materials() -> void:
	for lod in 2:
		for mesh in TREES.get_meshes(lod):
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i)
				assert_true(mat is ShaderMaterial, "material do projeto")
				assert_true(mat.resource_path.begins_with("res://data/vegetation/materials/"))


func test_multi_variant_scenes_give_one_mesh_per_variant() -> void:
	# rock_moss_set_01 (4) + rock_moss_set_02 (3) + stone_01 (1)
	assert_eq(ROCKS.variant_count(), 8)
	var lod0 := ROCKS.get_meshes(0)
	var lod1 := ROCKS.get_meshes(1)
	assert_eq(lod1.size(), lod0.size(), "LOD1 alinhado com o LOD0")
	for i in lod0.size():
		var a: int = (lod0[i] as ArrayMesh).surface_get_array_index_len(0)
		var b: int = (lod1[i] as ArrayMesh).surface_get_array_index_len(0)
		assert_true(b < a, "LOD1 mais leve (%d < %d)" % [b, a])
	assert_eq(TREES.variant_count(), 3)
	assert_eq(TREES.impostor_sizes.size(), 3)


func test_lod_ranges_follow_preset() -> void:
	var high := VegetationLayer.lod_ranges_for(TREES, HIGH)
	assert_almost_eq(high.x, TREES.lod1_distance, 0.01)
	assert_almost_eq(high.y, TREES.impostor_distance, 0.01)
	assert_almost_eq(high.z, HIGH.view_distance, 0.01)
	var eco := VegetationLayer.lod_ranges_for(TREES, ECONOMY)
	assert_true(eco.x < high.x and eco.y < high.y, "Economia troca de LOD mais perto")
	assert_true(eco.x <= eco.y and eco.y <= eco.z)
	assert_almost_eq(eco.z, ECONOMY.view_distance, 0.01)


func test_build_creates_lod_bands_and_impostors() -> void:
	watch_signals(_layer)
	_layer.build(_scatter, _area, HIGH)
	assert_signal_emitted(_layer, "built", 1)
	var ranges := VegetationLayer.lod_ranges_for(TREES, HIGH)
	var lod0 := _instances_of("firs", "_l0_")
	assert_true(lod0 > 20, "árvores: %d" % lod0)
	assert_eq(_instances_of("firs", "_l1_"), lod0, "cada árvore tem LOD1")
	assert_eq(_instances_of("firs", "_imp"), lod0, "cada árvore tem impostor")
	for mmi in _children_with("_l0_"):
		assert_almost_eq(mmi.visibility_range_begin, 0.0, 0.01)
		assert_almost_eq(mmi.visibility_range_end, ranges.x, 0.01)
	for mmi in _children_with("_l1_"):
		assert_almost_eq(mmi.visibility_range_begin, ranges.x, 0.01)
		assert_almost_eq(mmi.visibility_range_end, ranges.y, 0.01)
	for mmi in _children_with("_imp"):
		assert_almost_eq(mmi.visibility_range_begin, ranges.y, 0.01)
		assert_almost_eq(mmi.visibility_range_end, ranges.z, 0.01)
		assert_eq(mmi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var mm := mmi.multimesh
		assert_true(mm.use_custom_data)
		for i in mm.instance_count:
			var row := int(mm.get_instance_custom_data(i).r)
			assert_true(TREES.impostor_rows.has(row), "linha do atlas %d" % row)
	# Só o LOD0 conta como instância (LOD1 e impostor são a mesma árvore).
	assert_eq(_layer.instance_count, lod0 + _instances_of("grass_carpet"))


func test_canopies_recorded_for_ground_mask() -> void:
	_layer.build(_scatter, _area, HIGH)
	var trees := _instances_of("firs", "_l0_")
	assert_eq(_layer.canopy_transforms.size(), trees)
	var lo := TREES.canopy_radius * TREES.scale_min - 0.01
	var hi := TREES.canopy_radius * TREES.scale_max + 0.01
	for t in _layer.canopy_transforms:
		var r := t.basis.get_scale().x
		assert_true(r >= lo and r <= hi, "raio da copa %s" % r)


func test_far_layer_has_only_impostors_outside_the_excluded_area() -> void:
	var far := VegetationLayer.new()
	far.species = [FAR] as Array[VegetationSpecies]
	far.far_layer = true
	far.exclude_rect = _area
	add_child(far)
	far.build(_scatter, Rect2(-300, -300, 600, 600), HIGH)
	var total := 0
	for child: MultiMeshInstance3D in far.get_children():
		assert_true("_imp" in String(child.name), "só impostores: %s" % child.name)
		assert_almost_eq(child.visibility_range_begin, 0.0, 0.01)
		assert_almost_eq(child.visibility_range_end, FAR.visibility_end, 0.01)
		var mm := child.multimesh
		for i in mm.instance_count:
			var o := child.position + mm.get_instance_transform(i).origin
			assert_false(_area.has_point(Vector2(o.x, o.z)), "fora da área jogável")
		total += mm.instance_count
	assert_true(total > 500, "floresta distante: %d" % total)
	assert_eq(far.instance_count, total)
	far.rebuild(ECONOMY)
	for child: MultiMeshInstance3D in far.get_children():
		assert_true(child.visibility_range_end < FAR.visibility_end, "Economia vê menos longe")
	far.free()


func test_preset_controls_density_distance_and_shadows() -> void:
	_layer.build(_scatter, _area, HIGH)
	var grass_high := _instances_of("grass_carpet")
	var tree_high := _instances_of("firs", "_l0_")
	var shadows_on := false
	for child: MultiMeshInstance3D in _layer.get_children():
		if child.name.begins_with("firs_") and "_l0_" in String(child.name):
			shadows_on = child.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		elif child.name.begins_with("grass_carpet"):
			assert_eq(child.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert_almost_eq(child.visibility_range_end, HIGH.detail_distance, 0.01)
	assert_true(shadows_on, "árvores fazem sombra no Alto")
	_layer.rebuild(ECONOMY)
	assert_true(_instances_of("grass_carpet") < grass_high * 0.4, "Economia: menos grama")
	assert_true(_instances_of("firs", "_l0_") < tree_high, "Economia: menos árvores")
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
