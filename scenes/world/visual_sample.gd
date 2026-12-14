class_name VisualSample
extends Node3D
## Amostra visual (etapa 2.0): trecho de floresta com terreno, montanhas ao fundo, lago,
## vegetação e atmosfera, montado a partir das peças reutilizáveis da Fase 2.
## Na Fase 2 o ChunkManager substitui a construção única por blocos sob demanda.

signal world_built

@export var terrain_config: TerrainConfig
@export var terrain_material: Material
@export var water_material: ShaderMaterial

var generator: TerrainGenerator
var scatter: ScatterGenerator

@onready var terrain: MeshInstance3D = $Terrain
@onready var backdrop: MeshInstance3D = $Backdrop
@onready var terrain_shape: CollisionShape3D = $TerrainBody/CollisionShape3D
@onready var water: MeshInstance3D = $Water
@onready var vegetation: VegetationLayer = $Vegetation
@onready var atmosphere: Atmosphere = $Atmosphere


func _ready() -> void:
	build()
	Settings.quality_changed.connect(_on_quality_changed)


func _exit_tree() -> void:
	if Settings.quality_changed.is_connected(_on_quality_changed):
		Settings.quality_changed.disconnect(_on_quality_changed)


func build() -> void:
	generator = TerrainGenerator.new(terrain_config)
	scatter = ScatterGenerator.new(generator, terrain_config.seed)
	var size := terrain_config.playable_size
	var area := Rect2(-size * 0.5, -size * 0.5, size, size)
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


func _apply_water_quality(preset: QualityPreset) -> void:
	water_material.set_shader_parameter(&"quality", preset.water_quality)


func _on_quality_changed(preset: QualityPreset) -> void:
	_apply_water_quality(preset)
	vegetation.rebuild(preset)
