class_name VegetationLayer
extends Node3D
## Constrói a vegetação de uma área em MultiMeshInstance3D por célula (cada célula é recortada
## pela câmera e some pela distância). Densidade e distâncias seguem o preset de qualidade.
## Fase 2: uma VegetationLayer por chunk, construída em thread pelo ChunkManager.

## Emitido ao terminar de (re)construir.
signal built(instance_count: int)

## Distância de visão do preset Alto: as distâncias de LOD das espécies valem para ela.
const REFERENCE_VIEW_DISTANCE := 160.0

@export var species: Array[VegetationSpecies] = []
## Lado das células (m). Células maiores = menos draw calls; menores = recorte mais fino.
@export var cell_size: float = 48.0
## Células de detalhe (grama/flores) são menores: somem mais cedo e recortam melhor.
@export var detail_cell_size: float = 32.0
## Nada nasce dentro deste retângulo (x, z) — ex.: a floresta distante não repete a área jogável.
@export var exclude_rect: Rect2 = Rect2()
## Camada distante (horizonte): as espécies vão até o próprio `visibility_end`, além da distância
## de visão do preset (escalado por ele, no mínimo metade).
@export var far_layer: bool = false
## Se > 0, as plantas assentam na malha em grade de `ground_grid_spacing` m (com origem em
## `ground_grid_origin`) em vez da altura exata: no fundo grosso (12 m) os picos da malha ficam
## mais baixos que o terreno real e as árvores flutuariam.
@export var ground_grid_spacing: float = 0.0
@export var ground_grid_origin: Vector2 = Vector2.ZERO
## Deslocamento vertical extra (m) — ex.: o fundo fica 0,3 m abaixo da malha jogável.
@export var ground_offset: float = 0.0

var instance_count: int = 0
## Copas das espécies com `canopy_radius` (escala do transform = raio em m), para a máscara
## de copas do terreno (GroundMaskBuilder). Refeito a cada build.
var canopy_transforms: Array[Transform3D] = []

var _area: Rect2
var _scatter: ScatterGenerator


## Gera tudo para `area` (x, z) com o preset dado. Pode ser chamado de novo (troca de preset).
func build(scatter: ScatterGenerator, area: Rect2, preset: QualityPreset) -> void:
	_scatter = scatter
	_area = area
	clear()
	canopy_transforms.clear()
	for s in species:
		_build_species(s, preset)
	built.emit(instance_count)


func rebuild(preset: QualityPreset) -> void:
	if _scatter != null:
		build(_scatter, _area, preset)


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	instance_count = 0


## Distância de visão de uma espécie no preset.
static func visibility_for(s: VegetationSpecies, preset: QualityPreset) -> float:
	if s.is_detail:
		return preset.detail_distance
	return minf(s.visibility_end, preset.view_distance)


static func density_for(s: VegetationSpecies, preset: QualityPreset) -> float:
	return preset.detail_density if s.is_detail else preset.vegetation_density


func _build_species(s: VegetationSpecies, preset: QualityPreset) -> void:
	var meshes := s.get_meshes()
	if meshes.is_empty():
		return
	var distance := visibility_for(s, preset)
	if far_layer:
		distance = (
			s.visibility_end * clampf(preset.view_distance / REFERENCE_VIEW_DISTANCE, 0.5, 1.0)
		)
	var size := detail_cell_size if s.is_detail else cell_size
	if s.cell_size > 0.0:
		size = s.cell_size
	if s.is_detail:
		_set_shrink(meshes, distance)
	var shadows := s.cast_shadow and preset.shadows_enabled
	var cells_x := int(ceilf(_area.size.x / size))
	var cells_z := int(ceilf(_area.size.y / size))
	for cz in cells_z:
		for cx in cells_x:
			var cell := Rect2(_area.position + Vector2(cx, cz) * size, Vector2(size, size))
			cell = cell.intersection(_area)
			var result := _scatter.scatter(s, cell, density_for(s, preset))
			if exclude_rect.has_area():
				result = _without_excluded(result)
			if ground_grid_spacing > 0.0:
				_snap_to_grid(result["transforms"])
			if s.canopy_radius > 0.0:
				_add_canopies(result["transforms"], s.canopy_radius)
			var center := Vector3(cell.get_center().x, 0.0, cell.get_center().y)
			var cell_name := "%s_%d_%d" % [s.id, cx, cz]
			if s.impostor_only and s.has_impostor():
				_add_impostor_cell(s, result, center, 0.0, distance, 0.0, cell_name)
				instance_count += (result["transforms"] as Array).size()
			elif s.has_lods() or s.has_impostor():
				_add_lod_cell(s, preset, result, center, shadows, cell_name)
			else:
				_add_cell(meshes, result, center, distance, shadows, cell_name)


## Faixas de distância de uma espécie com LOD: [fim do LOD0, fim do LOD1, fim do impostor].
## Escalam com a distância de visão do preset (o Alto é a referência).
static func lod_ranges_for(s: VegetationSpecies, preset: QualityPreset) -> Vector3:
	var distance := visibility_for(s, preset)
	var factor := clampf(preset.view_distance / REFERENCE_VIEW_DISTANCE, 0.3, 1.0)
	var lod1 := s.lod1_distance * factor if s.has_lods() else distance
	var imp := s.impostor_distance * factor if s.has_impostor() else distance
	imp = minf(imp, distance)
	lod1 = minf(lod1, imp)
	return Vector3(lod1, imp, distance)


func _add_lod_cell(
	s: VegetationSpecies,
	preset: QualityPreset,
	result: Dictionary,
	center: Vector3,
	shadows: bool,
	cell_name: String
) -> void:
	var ranges := lod_ranges_for(s, preset)
	var margin := 4.0
	var bands: Array[Vector2] = [Vector2(0.0, ranges.x)]
	if s.has_lods():
		bands.append(Vector2(ranges.x, ranges.y))
	for lod in bands.size():
		var band := bands[lod]
		if band.y <= band.x:
			continue
		var made := _add_cell(
			s.get_meshes(lod), result, center, band.y, shadows, "%s_l%d" % [cell_name, lod]
		)
		for mmi in made:
			mmi.visibility_range_begin = band.x
			mmi.visibility_range_begin_margin = margin if band.x > 0.0 else 0.0
			mmi.visibility_range_end_margin = margin
		if lod > 0:
			# Só o LOD0 conta como instância (os outros são a mesma árvore de longe).
			instance_count -= _count(made)
	if s.has_impostor() and ranges.z > ranges.y:
		_add_impostor_cell(s, result, center, ranges.y, ranges.z, margin, cell_name)


func _add_impostor_cell(
	s: VegetationSpecies,
	result: Dictionary,
	center: Vector3,
	begin: float,
	end: float,
	margin: float,
	cell_name: String
) -> void:
	var transforms: Array[Transform3D] = result["transforms"]
	var variants: PackedInt32Array = result["variants"]
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = s.get_impostor_mesh()
	mm.instance_count = transforms.size()
	for i in transforms.size():
		var t := transforms[i]
		var v := variants[i]
		var frame := s.impostor_sizes[v] if v < s.impostor_sizes.size() else Vector2(4.0, 8.0)
		var row := s.impostor_rows[v] if v < s.impostor_rows.size() else 0
		var scale := t.basis.get_scale().y
		var yaw := t.basis.get_euler().y
		# Z = largura: o cartão gira em Y, e o AABB da instância precisa cobrir o giro.
		var basis := Basis.from_scale(Vector3(frame.x * scale, frame.y * scale, frame.x * scale))
		mm.set_instance_transform(i, Transform3D(basis, t.origin - center))
		mm.set_instance_custom_data(i, Color(float(row), yaw, 0.0, 0.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "%s_imp" % cell_name
	mmi.multimesh = mm
	mmi.position = center
	mmi.visibility_range_begin = begin
	mmi.visibility_range_begin_margin = margin
	mmi.visibility_range_end = end
	mmi.visibility_range_end_margin = end * 0.1
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _without_excluded(result: Dictionary) -> Dictionary:
	var transforms: Array[Transform3D] = result["transforms"]
	var variants: PackedInt32Array = result["variants"]
	var kept: Array[Transform3D] = []
	var kept_variants := PackedInt32Array()
	for i in transforms.size():
		var o := transforms[i].origin
		if not exclude_rect.has_point(Vector2(o.x, o.z)):
			kept.append(transforms[i])
			kept_variants.append(variants[i])
	return {"transforms": kept, "variants": kept_variants}


func _snap_to_grid(transforms: Array[Transform3D]) -> void:
	for i in transforms.size():
		var o := transforms[i].origin
		o.y = (
			TerrainMeshBuilder.mesh_height_at(
				_scatter.generator, ground_grid_origin, ground_grid_spacing, o.x, o.z
			)
			+ ground_offset
		)
		transforms[i].origin = o


func _add_canopies(transforms: Array[Transform3D], radius: float) -> void:
	for t in transforms:
		var r := radius * t.basis.get_scale().y
		canopy_transforms.append(Transform3D(Basis.from_scale(Vector3.ONE * r), t.origin))


static func _count(list: Array[MultiMeshInstance3D]) -> int:
	var total := 0
	for mmi in list:
		total += mmi.multimesh.instance_count
	return total


func _add_cell(
	meshes: Array[Mesh],
	result: Dictionary,
	center: Vector3,
	distance: float,
	shadows: bool,
	cell_name: String
) -> Array[MultiMeshInstance3D]:
	var made: Array[MultiMeshInstance3D] = []
	var transforms: Array[Transform3D] = result["transforms"]
	var variants: PackedInt32Array = result["variants"]
	for v in meshes.size():
		var count := variants.count(v)
		if count == 0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[v]
		mm.instance_count = count
		var k := 0
		for i in transforms.size():
			if variants[i] == v:
				mm.set_instance_transform(k, transforms[i].translated(-center))
				k += 1
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_v%d" % [cell_name, v]
		mmi.multimesh = mm
		# Nó no centro da célula: a distância de visibilidade é medida a partir dele.
		mmi.position = center
		mmi.visibility_range_end = distance
		mmi.visibility_range_end_margin = distance * 0.1
		mmi.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if shadows
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		# O vento desloca vértices além do AABB das malhas.
		mmi.extra_cull_margin = 1.0
		add_child(mmi)
		made.append(mmi)
		instance_count += count
	return made


## Grama/flores encolhem até sumir no fim da distância (shader), sem transparência.
static func _set_shrink(meshes: Array[Mesh], distance: float) -> void:
	for mesh in meshes:
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as ShaderMaterial
			if mat != null:
				mat.set_shader_parameter(&"shrink_start", distance * 0.6)
				mat.set_shader_parameter(&"shrink_end", distance * 0.95)
