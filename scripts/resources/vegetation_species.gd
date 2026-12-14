class_name VegetationSpecies
extends Resource
## Uma espécie de vegetação (ou rocha) distribuída pelo mundo: modelo, materiais do projeto e
## regras de distribuição. Lida por ScatterGenerator e VegetationLayer.

## Usado para semente e depuração.
@export var id: StringName = &""
## Modelos (glTF importados). Cada instância escolhe um, de forma determinística.
@export var scenes: Array[PackedScene] = []
## Malhas prontas (já com materiais), somadas às de `scenes` — ex.: tufo de grama
## gerado por GrassTuftBuilder.
@export var meshes: Array[Mesh] = []
## Nome do material de origem (glTF) → material do projeto.
@export var materials: Dictionary = {}

@export_group("Distribuição")
## Tentativas por 100 m² (antes das regras de exclusão).
@export var density: float = 1.0
@export var scale_min: float = 1.0
@export var scale_max: float = 1.0
## Altura mínima acima do nível da água (m). Negativo permite dentro d'água.
@export var min_height_above_water: float = 0.5
@export var max_height: float = 30.0
@export_range(0.0, 90.0) var max_slope_degrees: float = 30.0
## 0 = sempre em pé; 1 = alinhado à normal do terreno.
@export_range(0.0, 1.0) var align_to_normal: float = 0.0
## Máscara de ruído: só nasce onde o ruído (0..1) >= este valor (forma manchas e bosques).
@export_range(0.0, 1.0) var noise_min: float = 0.0
@export var noise_frequency: float = 0.03
## Afunda a base no terreno (m) para não flutuar em declives.
@export var sink: float = 0.1
## Distância mínima do centro da clareira inicial (0 = ignora).
@export var clearing_margin: float = 0.0

@export_group("Renderização")
@export var cast_shadow: bool = false
## Distância máxima de visão (m) no preset Alto; os outros presets escalam.
@export var visibility_end: float = 120.0
## Detalhe (grama, flores): densidade e distância seguem o preset de "detalhe".
@export var is_detail: bool = false

var _meshes: Array[Mesh] = []


## Malhas com os materiais do projeto (criadas uma vez e reaproveitadas).
func get_meshes() -> Array[Mesh]:
	if _meshes.is_empty():
		for scene in scenes:
			_meshes.append(_extract_mesh(scene))
		_meshes.append_array(meshes)
	return _meshes


func _extract_mesh(scene: PackedScene) -> Mesh:
	var root := scene.instantiate()
	var found := root.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = null
	if found.is_empty():
		push_error("VegetationSpecies %s: cena sem MeshInstance3D" % id)
	else:
		mesh = (found[0] as MeshInstance3D).mesh.duplicate()
		for i in mesh.get_surface_count():
			var source := mesh.surface_get_material(i)
			var key := source.resource_name if source != null else ""
			if materials.has(key):
				mesh.surface_set_material(i, materials[key])
			else:
				push_warning("VegetationSpecies %s: material '%s' sem substituto" % [id, key])
	root.free()
	return mesh
