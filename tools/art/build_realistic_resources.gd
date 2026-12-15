extends SceneTree
## Gera os materiais, malhas de grama e espécies realistas (etapa 2.1) a partir dos assets
## convertidos por tools/art/*.py (assets/models, assets/textures). Idempotente: reescreve os
## .tres de data/vegetation e data/world/terrain_forest_material.tres.
## Uso: godot --headless --path . -s tools/art/build_realistic_resources.gd
## (depois de `godot --headless --path . --import`, para os .glb e .png já estarem importados).

const MODELS := "res://assets/models/"
const TERRAIN_TEX := "res://assets/textures/terrain/"
const OUT := "res://data/vegetation/"
const MAT_OUT := "res://data/vegetation/materials/"
const MESH_OUT := "res://data/vegetation/meshes/"

const PLANT := preload("res://assets/shaders/plant.gdshader")
const CONIFER := preload("res://assets/shaders/conifer_foliage.gdshader")
const BARK := preload("res://assets/shaders/bark.gdshader")
const IMPOSTOR := preload("res://assets/shaders/impostor.gdshader")
const TERRAIN := preload("res://assets/shaders/terrain_forest.gdshader")

## Espécies de plantas e objetos sólidos: id → [categoria, assets, tipo, ajustes].
## Tipos: "plant" (cartões com alfa, shader plant), "solid" (ORMMaterial3D).
const SPECIES := {
	"shrubs":
	[
		"vegetation",
		["shrub_02", "shrub_04"],
		"plant",
		{
			"density": 1.6,
			"scale": Vector2(0.8, 1.3),
			"noise_min": 0.3,
			"visibility_end": 90.0,
			"lod1_distance": 22.0,
			"wind_model_height": 1.2,
			"wind_sway": 0.06,
		},
	],
	"ferns":
	[
		"vegetation",
		["fern_02"],
		"plant",
		{
			"density": 9.0,
			"scale": Vector2(1.4, 2.4),
			"noise_min": 0.35,
			"noise_frequency": 0.06,
			"visibility_end": 55.0,
			"lod1_distance": 16.0,
			"wind_model_height": 0.6,
			"wind_sway": 0.05,
			"align": 0.4,
		},
	],
	"ground_plants":
	[
		"vegetation",
		["nettle_plant", "weed_plant_02"],
		"plant",
		{
			"density": 6.0,
			"scale": Vector2(0.9, 1.4),
			"noise_min": 0.4,
			"noise_frequency": 0.07,
			"visibility_end": 45.0,
			"lod1_distance": 14.0,
			"wind_model_height": 0.8,
			"wind_sway": 0.08,
			"align": 0.3,
		},
	],
	"flowers":
	[
		"vegetation",
		["dandelion_01"],
		"plant",
		{
			"density": 3.0,
			"scale": Vector2(0.9, 1.3),
			"noise_min": 0.55,
			"noise_frequency": 0.05,
			"visibility_end": 40.0,
			"lod1_distance": 12.0,
			"wind_model_height": 0.4,
			"wind_sway": 0.1,
			"align": 0.3,
		},
	],
	"rocks":
	[
		"rocks",
		["rock_moss_set_01", "rock_moss_set_02", "stone_01"],
		"solid",
		{
			"density": 0.9,
			"scale": Vector2(0.7, 2.2),
			"noise_min": 0.45,
			"noise_frequency": 0.025,
			"visibility_end": 160.0,
			"lod1_distance": 30.0,
			"slope": 60.0,
			"align": 0.7,
			"sink": 0.2,
			"min_height_above_water": -1.0,
			"shadow": true,
		},
	],
	"deadwood":
	[
		"vegetation",
		["tree_stump_01", "tree_stump_02", "dead_tree_trunk", "dry_branches_medium_01"],
		"solid",
		{
			"density": 0.7,
			"scale": Vector2(0.8, 1.2),
			"noise_min": 0.25,
			"visibility_end": 110.0,
			"lod1_distance": 25.0,
			"slope": 30.0,
			"align": 0.8,
			"sink": 0.08,
			"shadow": true,
		},
	],
}


func _initialize() -> void:
	var failed := false
	for dir in [OUT, MAT_OUT, MESH_OUT]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	failed = not _build_firs() or failed
	for id: String in SPECIES:
		failed = not _build_species(id, SPECIES[id]) or failed
	failed = not _build_grass() or failed
	failed = not _build_terrain_material() or failed
	quit(1 if failed else 0)


# --- abetos -----------------------------------------------------------------------------------
func _build_firs() -> bool:
	var dir := MODELS + "vegetation/fir/"
	var meta: Dictionary = _read_json(dir + "fir_meta.json")
	if meta.is_empty():
		return false
	var wood := ShaderMaterial.new()
	wood.shader = BARK
	wood.set_shader_parameter(&"albedo_texture", load(dir + "fir_wood_albedo.png"))
	wood.set_shader_parameter(&"normal_texture", load(dir + "fir_wood_normal.png"))
	# Casca do abeto: cinza-avermelhada (o bake sai acinzentado e estoura ao sol).
	wood.set_shader_parameter(&"tint", Color(0.66, 0.56, 0.48))
	wood.set_shader_parameter(&"wind_model_height", 16.0)
	wood.set_shader_parameter(&"wind_sway", 0.18)
	wood.set_shader_parameter(&"wind_flutter", 0.0)
	var foliage := ShaderMaterial.new()
	foliage.shader = CONIFER
	foliage.set_shader_parameter(&"albedo_texture", load(dir + "fir_foliage_albedo.png"))
	foliage.set_shader_parameter(&"wind_model_height", 16.0)
	foliage.set_shader_parameter(&"wind_sway", 0.18)
	foliage.set_shader_parameter(&"wind_flutter", 0.035)
	var impostor := ShaderMaterial.new()
	impostor.shader = IMPOSTOR
	impostor.set_shader_parameter(&"albedo_texture", load(dir + "fir_impostor_albedo.png"))
	impostor.set_shader_parameter(&"views", int(meta.get("impostor_views", 8)))
	impostor.set_shader_parameter(&"rows", 4)
	var ok := _save(wood, MAT_OUT + "fir_wood.tres")
	ok = _save(foliage, MAT_OUT + "fir_foliage.tres") and ok
	ok = _save(impostor, MAT_OUT + "fir_impostor.tres") and ok

	var s := VegetationSpecies.new()
	s.id = &"firs"
	var sizes := PackedVector2Array()
	var rows := PackedInt32Array()
	var variants: Dictionary = meta["variants"]
	var names := variants.keys()
	names.sort()
	for vid: String in names:
		var v: Dictionary = variants[vid]
		s.scenes.append(load(dir + "fir_%s.glb" % vid))
		var imp: Dictionary = v["impostor"]
		sizes.append(Vector2(float(imp["frame_width"]), float(imp["frame_height"])))
		rows.append(int(imp["row"]))
	s.materials = {"fir_wood": wood, "fir_foliage": foliage}
	s.density = 2.6
	s.scale_min = 0.8
	s.scale_max = 1.25
	s.min_height_above_water = 0.8
	s.max_height = 45.0
	s.max_slope_degrees = 34.0
	s.noise_min = 0.2
	s.noise_frequency = 0.02
	s.sink = 0.25
	s.clearing_margin = 4.0
	s.cast_shadow = true
	s.visibility_end = 220.0
	s.cell_size = 48.0
	s.lod1_distance = 32.0
	s.impostor_distance = 70.0
	s.impostor_material = impostor
	s.impostor_sizes = sizes
	s.impostor_rows = rows
	s.canopy_radius = _mean_crown(variants)
	ok = _save(s, OUT + "firs.tres") and ok

	# Floresta distante: os mesmos abetos só como impostor, cobrindo as encostas do horizonte.
	var far: VegetationSpecies = s.duplicate()
	far.id = &"firs_far"
	far.impostor_only = true
	far.density = 1.4
	far.max_height = 55.0
	far.max_slope_degrees = 34.0
	far.noise_min = 0.15
	far.cast_shadow = false
	far.cell_size = 150.0
	far.visibility_end = 460.0
	far.lod1_distance = 0.0
	far.canopy_radius = 0.0
	return _save(far, OUT + "firs_far.tres") and ok


func _mean_crown(variants: Dictionary) -> float:
	var total := 0.0
	for v: Dictionary in variants.values():
		total += float(v.get("crown_radius", 3.0))
	return total / maxf(variants.size(), 1.0)


# --- plantas, rochas e madeira morta ---------------------------------------------------------
func _build_species(id: String, spec: Array) -> bool:
	var category: String = spec[0]
	var assets: Array = spec[1]
	var kind: String = spec[2]
	var opts: Dictionary = spec[3]
	var s := VegetationSpecies.new()
	s.id = StringName(id)
	var ok := true
	for asset: String in assets:
		var dir := MODELS + "%s/%s/" % [category, asset]
		var mat: Material
		if kind == "plant":
			mat = _plant_material(dir, asset, opts)
		else:
			mat = _solid_material(dir, asset)
		ok = _save(mat, MAT_OUT + "%s.tres" % asset) and ok
		s.scenes.append(load(dir + "%s.glb" % asset))
		s.materials[asset] = mat
	var scale: Vector2 = opts.get("scale", Vector2.ONE)
	s.density = opts.get("density", 1.0)
	s.scale_min = scale.x
	s.scale_max = scale.y
	s.min_height_above_water = opts.get("min_height_above_water", 0.4)
	s.max_height = opts.get("max_height", 40.0)
	s.max_slope_degrees = opts.get("slope", 38.0)
	s.align_to_normal = opts.get("align", 0.0)
	s.noise_min = opts.get("noise_min", 0.0)
	s.noise_frequency = opts.get("noise_frequency", 0.03)
	s.sink = opts.get("sink", 0.03)
	s.clearing_margin = opts.get("clearing_margin", 1.0)
	s.cast_shadow = opts.get("shadow", false)
	s.visibility_end = opts.get("visibility_end", 100.0)
	s.lod1_distance = opts.get("lod1_distance", 0.0)
	return _save(s, OUT + "%s.tres" % id) and ok


func _plant_material(dir: String, asset: String, opts: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PLANT
	mat.set_shader_parameter(&"albedo_texture", load(dir + "%s_albedo.png" % asset))
	mat.set_shader_parameter(&"normal_texture", load(dir + "%s_normal.png" % asset))
	mat.set_shader_parameter(&"orm_texture", load(dir + "%s_orm.png" % asset))
	mat.set_shader_parameter(&"wind_model_height", opts.get("wind_model_height", 1.0))
	mat.set_shader_parameter(&"wind_sway", opts.get("wind_sway", 0.08))
	mat.set_shader_parameter(&"wind_flutter", 0.02)
	mat.set_shader_parameter(&"up_normal", 0.35)
	return mat


func _solid_material(dir: String, asset: String) -> ORMMaterial3D:
	var mat := ORMMaterial3D.new()
	mat.albedo_texture = load(dir + "%s_albedo.png" % asset)
	mat.orm_texture = load(dir + "%s_orm.png" % asset)
	mat.normal_enabled = true
	mat.normal_texture = load(dir + "%s_normal.png" % asset)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


# --- grama fotográfica -----------------------------------------------------------------------
func _build_grass() -> bool:
	var dir := MODELS + "vegetation/grass/"
	var blades_meta := _read_json(dir + "grass_blades.json")
	var clumps_meta := _read_json(dir + "grass_clumps.json")
	if blades_meta.is_empty() or clumps_meta.is_empty():
		return false
	var blades_mat := _grass_material(dir + "grass_blades")
	var clumps_mat := _grass_material(dir + "grass_clumps")
	var ok := _save(blades_mat, MAT_OUT + "grass_blades.tres")
	ok = _save(clumps_mat, MAT_OUT + "grass_clumps.tres") and ok

	var blade_rects := _rects(blades_meta["rects"])
	var carpet := _detail_species(&"grass_carpet", 150.0, Vector2(0.75, 1.25), 0.1)
	for i in 3:
		var mesh := GrassTuftBuilder.build_photo(12, 0.42, 0.22, blade_rects, 11 + i, blades_mat)
		var path := MESH_OUT + "grass_photo_%d.tres" % i
		ok = _save(mesh, path) and ok
		carpet.meshes.append(load(path))
	ok = _save(carpet, OUT + "grass_carpet.tres") and ok

	var clump_rects := _rects(clumps_meta["rects"])
	var clumps := _detail_species(&"grass_clumps", 14.0, Vector2(0.7, 1.2), 0.3)
	for i in clump_rects.size():
		var rect := clump_rects[i]
		var mesh := GrassTuftBuilder.build_clump(0.55, rect, 2.0, 31 + i, clumps_mat)
		var path := MESH_OUT + "grass_clump_%d.tres" % i
		ok = _save(mesh, path) and ok
		clumps.meshes.append(load(path))
	return _save(clumps, OUT + "grass_clumps.tres") and ok


func _grass_material(prefix: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PLANT
	mat.set_shader_parameter(&"albedo_texture", load(prefix + "_albedo.png"))
	mat.set_shader_parameter(&"normal_texture", load(prefix + "_normal.png"))
	mat.set_shader_parameter(&"use_orm", false)
	mat.set_shader_parameter(&"weights_from_color", true)
	mat.set_shader_parameter(&"wind_model_height", 0.5)
	mat.set_shader_parameter(&"wind_sway", 0.1)
	mat.set_shader_parameter(&"wind_flutter", 0.03)
	mat.set_shader_parameter(&"up_normal", 0.6)
	mat.set_shader_parameter(&"tint", Color(0.82, 0.9, 0.7))
	return mat


func _detail_species(
	id: StringName, density: float, scale: Vector2, noise: float
) -> VegetationSpecies:
	var s := VegetationSpecies.new()
	s.id = id
	s.density = density
	s.scale_min = scale.x
	s.scale_max = scale.y
	s.min_height_above_water = 0.2
	s.max_height = 34.0
	s.max_slope_degrees = 40.0
	s.align_to_normal = 0.6
	s.noise_min = noise
	s.noise_frequency = 0.04
	s.sink = 0.02
	s.is_detail = true
	return s


func _rects(raw: Array) -> Array[Rect2]:
	var list: Array[Rect2] = []
	for r: Array in raw:
		list.append(Rect2(r[0], r[1], float(r[2]) - float(r[0]), float(r[3]) - float(r[1])))
	return list


# --- terreno ---------------------------------------------------------------------------------
func _build_terrain_material() -> bool:
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN
	for layer: String in ["ground", "needles", "grass", "rock", "mud"]:
		var file: String = "forest_ground" if layer == "ground" else layer
		mat.set_shader_parameter(
			StringName(layer + "_albedo"), load(TERRAIN_TEX + "%s_albedo.png" % file)
		)
		mat.set_shader_parameter(
			StringName(layer + "_nrao"), load(TERRAIN_TEX + "%s_nrao.png" % file)
		)
	var noise := NoiseTexture2D.new()
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	noise.generate_mipmaps = true
	var fast := FastNoiseLite.new()
	fast.frequency = 0.012
	fast.fractal_octaves = 4
	noise.noise = fast
	mat.set_shader_parameter(&"macro_noise", noise)
	# Folhas secas da foto são alaranjadas; agulhas de abeto no chão são marrom-escuras.
	mat.set_shader_parameter(&"needles_tint", Color(0.62, 0.58, 0.52))
	mat.set_shader_parameter(&"grass_tint", Color(0.62, 0.74, 0.46))
	return _save(mat, "res://data/world/terrain_forest_material.tres")


# --- utilitários -----------------------------------------------------------------------------
func _read_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		push_error("JSON inválido ou ausente: %s" % path)
		return {}
	return data


func _save(resource: Resource, path: String) -> bool:
	var err := ResourceSaver.save(resource, path)
	if err != OK:
		push_error("falha ao salvar %s (%d)" % [path, err])
		return false
	resource.take_over_path(path)
	return true
