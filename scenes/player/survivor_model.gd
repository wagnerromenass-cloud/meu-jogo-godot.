class_name SurvivorModel
extends Node3D
## Modelo do jogador: manequim da Universal Animation Library (Quaternius, CC0) com roupa
## PROVISÓRIA: cada vértice recebe a cor da região do osso que mais o move (camisa, calça,
## botas, pele, gorro) + mochila presa às costas. A roupa final (pacote Modular Outfits, mesmo
## esqueleto) substitui só este script/cena — ver ADR-0003.
## Também expõe as animações com os nomes usados pelo PlayerAnimator (idle, walk, run, air).

## Nome da animação do pacote → nome usado pelo jogo.
const ANIMATION_ALIASES: Dictionary = {
	&"Idle": &"idle",
	&"Walk": &"walk",
	&"Jog_Fwd": &"run",
	&"Jump": &"air",
}
## Prefixo do osso → região da roupa (o primeiro que casar vence).
const BONE_REGIONS: Array = [
	["DEF-head", &"head"],
	["DEF-neck", &"skin"],
	["DEF-hand", &"skin"],
	["DEF-f_", &"skin"],
	["DEF-thumb", &"skin"],
	["DEF-forearm", &"sleeve"],
	["DEF-upper_arm", &"shirt"],
	["DEF-shoulder", &"shirt"],
	["DEF-spine", &"shirt"],
	["DEF-hips", &"belt"],
	["DEF-thigh", &"pants"],
	["DEF-shin", &"pants"],
	["DEF-foot", &"boots"],
	["DEF-toe", &"boots"],
]
## Acima desta altura (m, pose de repouso) a cabeça vira gorro.
const CAP_HEIGHT := 1.68

static var _outfit_mesh_cache: Dictionary = {}

@export var colors: Dictionary = {
	&"skin": Color(0.78, 0.56, 0.42),
	&"head": Color(0.78, 0.56, 0.42),
	&"cap": Color(0.55, 0.22, 0.12),
	&"shirt": Color(0.28, 0.33, 0.2),
	&"sleeve": Color(0.25, 0.3, 0.18),
	&"belt": Color(0.22, 0.15, 0.1),
	&"pants": Color(0.36, 0.3, 0.22),
	&"boots": Color(0.17, 0.12, 0.09),
}

var animation_player: AnimationPlayer

@onready var rig: Node3D = $Rig
@onready var mesh_instance: MeshInstance3D = $Rig/Rig/Skeleton3D/Mannequin
@onready var skeleton: Skeleton3D = $Rig/Rig/Skeleton3D
@onready var backpack_attachment: BoneAttachment3D = $Rig/Rig/Skeleton3D/BackpackAttachment


func _ready() -> void:
	animation_player = rig.get_node("AnimationPlayer") as AnimationPlayer
	_add_animation_aliases()
	_apply_outfit()


## Região da roupa para um osso.
static func region_for_bone(bone_name: String) -> StringName:
	for entry: Array in BONE_REGIONS:
		if bone_name.begins_with(entry[0]):
			return entry[1]
	return &"shirt"


func _add_animation_aliases() -> void:
	var library := animation_player.get_animation_library(&"")
	for source: StringName in ANIMATION_ALIASES:
		var alias: StringName = ANIMATION_ALIASES[source]
		if library.has_animation(source) and not library.has_animation(alias):
			library.add_animation(alias, library.get_animation(source))


func _apply_outfit() -> void:
	var source := mesh_instance.mesh
	var key := source.get_rid().get_id()
	if not _outfit_mesh_cache.has(key):
		_outfit_mesh_cache[key] = _build_outfit_mesh(source)
	mesh_instance.mesh = _outfit_mesh_cache[key]


func _build_outfit_mesh(source: Mesh) -> ArrayMesh:
	var skin := mesh_instance.skin
	var bind_regions: Array[StringName] = []
	for b in skin.get_bind_count():
		var bone_name := String(skin.get_bind_name(b))
		if bone_name.is_empty():
			bone_name = skeleton.get_bone_name(skin.get_bind_bone(b))
		bind_regions.append(region_for_bone(bone_name))
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.85
	var result := ArrayMesh.new()
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per_vertex := bones.size() / vertices.size()
		var vertex_colors := PackedColorArray()
		vertex_colors.resize(vertices.size())
		for v in vertices.size():
			var best := 0
			for k in range(1, per_vertex):
				if weights[v * per_vertex + k] > weights[v * per_vertex + best]:
					best = k
			var region := bind_regions[bones[v * per_vertex + best]]
			if region == &"head" and vertices[v].y > CAP_HEIGHT:
				region = &"cap"
			vertex_colors[v] = colors[region]
		arrays[Mesh.ARRAY_COLOR] = vertex_colors
		var flags: int = source.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		result.surface_set_material(s, material)
	return result
