class_name VisualSample
extends Node3D
## Amostra visual (etapa 2.0): trecho de floresta com terreno, montanhas ao fundo, lago,
## vegetação e atmosfera, montado a partir das peças reutilizáveis da Fase 2.
## Na Fase 2 o ChunkManager substitui a construção única por blocos sob demanda.

signal world_built

@export var terrain_config: TerrainConfig
@export var terrain_material: Material
@export var water_material: ShaderMaterial
## Pixels por lado da máscara de copas do terreno (0,5 m por pixel na amostra de 128 m).
@export var canopy_mask_resolution: int = 256
## Quanto a mancha de agulhas passa da borda da copa (1 = raio da copa).
@export var canopy_mask_spread: float = 1.3

var generator: TerrainGenerator
var scatter: ScatterGenerator

@onready var terrain: MeshInstance3D = $Terrain
@onready var backdrop: MeshInstance3D = $Backdrop
@onready var terrain_shape: CollisionShape3D = $TerrainBody/CollisionShape3D
@onready var water: MeshInstance3D = $Water
@onready var vegetation: VegetationLayer = $Vegetation
@onready var far_forest: VegetationLayer = $FarForest
@onready var atmosphere: Atmosphere = $Atmosphere


func _ready() -> void:
	add_to_group(BenchmarkRun.WORLD_GROUP)
	build()
	Settings.quality_changed.connect(_on_quality_changed)


func _exit_tree() -> void:
	if Settings.quality_changed.is_connected(_on_quality_changed):
		Settings.quality_changed.disconnect(_on_quality_changed)


func build() -> void:
	generator = TerrainGenerator.new(terrain_config)
	scatter = ScatterGenerator.new(generator, terrain_config.seed)
	var size := terrain_config.playable_size
	var area := _area()
	terrain.mesh = TerrainMeshBuilder.build_mesh(generator, area, terrain_config.spacing)
	terrain.material_override = terrain_material
	var back := terrain_config.backdrop_size
	var back_rect := Rect2(-back * 0.5, -back * 0.5, back, back)
	backdrop.mesh = TerrainMeshBuilder.build_mesh(
		generator, back_rect, terrain_config.backdrop_spacing, area.grow(-2.0)
	)
	backdrop.material_override = terrain_material
	# O fundo fica 0,3 m abaixo para nunca brigar com a malha jogável na borda.
	backdrop.position.y = -0.3
	terrain_shape.shape = TerrainMeshBuilder.build_collision(
		generator, Vector2.ZERO, size, terrain_config.spacing
	)
	terrain_shape.scale = Vector3(terrain_config.spacing, 1.0, terrain_config.spacing)
	_build_water()
	_apply_terrain_uniforms()
	var preset := Settings.get_preset()
	_apply_water_quality(preset)
	vegetation.build(scatter, area, preset)
	far_forest.exclude_rect = area
	far_forest.ground_grid_spacing = terrain_config.backdrop_spacing
	far_forest.ground_grid_origin = back_rect.position
	far_forest.ground_offset = backdrop.position.y
	far_forest.build(scatter, back_rect, preset)
	_apply_canopy_mask()
	world_built.emit()


## Ponto do terreno para posicionar algo no chão.
func ground_height(x: float, z: float) -> float:
	return generator.height_at(x, z)


func _build_water() -> void:
	var plane := PlaneMesh.new()
	var diameter := terrain_config.lake_radius * 2.6
	plane.size = Vector2(diameter, diameter)
	plane.subdivide_width = 24
	plane.subdivide_depth = 24
	water.mesh = plane
	water.material_override = water_material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := terrain_config.lake_center
	water.position = Vector3(c.x, terrain_config.water_level, c.y)


func _apply_terrain_uniforms() -> void:
	var mat := terrain_material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"water_level", terrain_config.water_level)


## Máscara de copas: o chão sob as árvores vira agulhas e escurece (oclusão pré-calculada).
func _apply_canopy_mask() -> void:
	var mat := terrain_material as ShaderMaterial
	if mat == null or mat.shader == null:
		return
	var has_mask := false
	for u in mat.shader.get_shader_uniform_list():
		has_mask = has_mask or u["name"] == "canopy_mask"
	if not has_mask:
		return
	var area := _area()
	var image := GroundMaskBuilder.build(
		vegetation.canopy_transforms, canopy_mask_spread, area, canopy_mask_resolution
	)
	mat.set_shader_parameter(&"canopy_mask", ImageTexture.create_from_image(image))
	mat.set_shader_parameter(
		&"mask_rect", Vector4(area.position.x, area.position.y, area.size.x, area.size.y)
	)


func _area() -> Rect2:
	var size := terrain_config.playable_size
	return Rect2(-size * 0.5, -size * 0.5, size, size)


func _apply_water_quality(preset: QualityPreset) -> void:
	water_material.set_shader_parameter(&"quality", preset.water_quality)


func _on_quality_changed(preset: QualityPreset) -> void:
	_apply_water_quality(preset)
	vegetation.rebuild(preset)
	far_forest.rebuild(preset)
	_apply_canopy_mask()
