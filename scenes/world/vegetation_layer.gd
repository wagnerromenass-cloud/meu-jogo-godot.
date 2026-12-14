class_name VegetationLayer
extends Node3D
## Constrói a vegetação de uma área em MultiMeshInstance3D por célula (cada célula é recortada
## pela câmera e some pela distância). Densidade e distâncias seguem o preset de qualidade.
## Fase 2: uma VegetationLayer por chunk, construída em thread pelo ChunkManager.

## Emitido ao terminar de (re)construir.
signal built(instance_count: int)

@export var species: Array[VegetationSpecies] = []
## Lado das células (m). Células maiores = menos draw calls; menores = recorte mais fino.
@export var cell_size: float = 48.0
## Células de detalhe (grama/flores) são menores: somem mais cedo e recortam melhor.
@export var detail_cell_size: float = 32.0

var instance_count: int = 0

var _area: Rect2
var _scatter: ScatterGenerator


## Gera tudo para `area` (x, z) com o preset dado. Pode ser chamado de novo (troca de preset).
func build(scatter: ScatterGenerator, area: Rect2, preset: QualityPreset) -> void:
	_scatter = scatter
	_area = area
	clear()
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
	var size := detail_cell_size if s.is_detail else cell_size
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
			var center := Vector3(cell.get_center().x, 0.0, cell.get_center().y)
			_add_cell(meshes, result, center, distance, shadows, "%s_%d_%d" % [s.id, cx, cz])


func _add_cell(
	meshes: Array[Mesh],
	result: Dictionary,
	center: Vector3,
	distance: float,
	shadows: bool,
	cell_name: String
) -> void:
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
		instance_count += count


## Grama/flores encolhem até sumir no fim da distância (shader), sem transparência.
static func _set_shrink(meshes: Array[Mesh], distance: float) -> void:
	for mesh in meshes:
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as ShaderMaterial
			if mat != null:
				mat.set_shader_parameter(&"shrink_start", distance * 0.6)
				mat.set_shader_parameter(&"shrink_end", distance * 0.95)
