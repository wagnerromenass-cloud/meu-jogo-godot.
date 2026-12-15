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
## Raio da copa (m, escala 1) que sombreia o chão na máscara de copas do terreno. 0 = não sombreia.
@export var canopy_radius: float = 0.0
## Lado das células desta espécie (m); 0 = o da camada. Árvores com LOD usam células menores,
## porque a troca de LOD é medida do centro da célula.
@export var cell_size: float = 0.0

@export_group("LOD e impostor")
## Distância (m, preset Alto) em que o LOD0 vira LOD1 (malhas "*_lod1" do glTF). 0 = sem LOD.
@export var lod1_distance: float = 0.0
## Distância (m, preset Alto) em que entra o impostor. 0 = sem impostor.
@export var impostor_distance: float = 0.0
## Só impostores, do chão até a distância máxima (floresta distante do horizonte).
@export var impostor_only: bool = false
## Material com assets/shaders/impostor.gdshader e o atlas da espécie.
@export var impostor_material: ShaderMaterial
## Por variante (ordem de get_meshes()): largura × altura do quadro do impostor na escala 1.
@export var impostor_sizes: PackedVector2Array = PackedVector2Array()
## Por variante: linha do atlas do impostor.
@export var impostor_rows: PackedInt32Array = PackedInt32Array()

var _meshes: Dictionary = {}
var _impostor_mesh: QuadMesh


## Malhas com os materiais do projeto (criadas uma vez e reaproveitadas), uma por variante.
## Cada glTF pode trazer várias variantes: as malhas "*_lod<n>" (em ordem de nome) são as
## variantes do LOD `lod`; uma cena sem sufixos contribui com a primeira malha.
func get_meshes(lod: int = 0) -> Array[Mesh]:
	if not _meshes.has(lod):
		var list: Array[Mesh] = []
		for scene in scenes:
			list.append_array(_extract_meshes(scene, lod))
		list.append_array(meshes)
		_meshes[lod] = list
	return _meshes[lod]


## Quantas variantes a espécie tem (todas as malhas do LOD0).
func variant_count() -> int:
	return maxi(get_meshes(0).size(), 1)


func has_lods() -> bool:
	return lod1_distance > 0.0


func has_impostor() -> bool:
	return impostor_distance > 0.0 and impostor_material != null


## Cartão 1×1 do impostor (o shader posiciona e gira).
func get_impostor_mesh() -> QuadMesh:
	if _impostor_mesh == null:
		_impostor_mesh = QuadMesh.new()
		_impostor_mesh.size = Vector2(1.0, 1.0)
		_impostor_mesh.material = impostor_material
		# AABB do quadro unitário (o shader o escala pela largura × altura da instância e o gira
		# em Y): base no chão, meia largura para cada lado. Um AABB "generoso" desloca o centro
		# usado pelo alcance de visibilidade e esconde o impostor.
		_impostor_mesh.custom_aabb = AABB(Vector3(-0.5, -0.05, -0.5), Vector3(1.0, 1.1, 1.0))
	return _impostor_mesh


func _extract_meshes(scene: PackedScene, lod: int) -> Array[Mesh]:
	var root := scene.instantiate()
	var found := root.find_children("*", "MeshInstance3D", true, false)
	var suffix := "_lod%d" % lod
	var chosen: Array[MeshInstance3D] = []
	for node in found:
		if String(node.name).ends_with(suffix):
			chosen.append(node)
	chosen.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
	if chosen.is_empty() and not found.is_empty():
		chosen.append(found[0])
	if chosen.is_empty():
		push_error("VegetationSpecies %s: cena sem MeshInstance3D" % id)
	var result: Array[Mesh] = []
	for node in chosen:
		result.append(_with_project_materials(node.mesh))
	root.free()
	return result


func _with_project_materials(source_mesh: Mesh) -> Mesh:
	var mesh: Mesh = source_mesh.duplicate()
	for i in mesh.get_surface_count():
		var source := mesh.surface_get_material(i)
		var key := source.resource_name if source != null else ""
		if materials.has(key):
			mesh.surface_set_material(i, materials[key])
		else:
			push_warning("VegetationSpecies %s: material '%s' sem substituto" % [id, key])
	return mesh
