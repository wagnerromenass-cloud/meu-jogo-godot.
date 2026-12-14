extends Node
## Autoload "GameState": estado da partida em dados puros (sem nós).
## Sistemas de jogo leem/escrevem aqui; SaveManager serializa com to_dict()/from_dict().

const DEFAULT_SEED := 1337
const MAX_STAT := 100.0

## true enquanto uma partida está em andamento (o menu principal não conta).
var in_game: bool = false
var world_seed: int = DEFAULT_SEED
var player_position: Vector3 = Vector3.ZERO
var player_health: float = MAX_STAT
var player_hunger: float = MAX_STAT
var player_thirst: float = MAX_STAT
## Inventário serializado: [{"id": "wood", "count": 5}, …] (a classe Inventory chega na Fase 3).
var inventory: Array[Dictionary] = []
## Mudanças no mundo por chunk: {"cx,cz": [{"index": 12, "respawn_at": 1234.5}, …]}.
var world_deltas: Dictionary = {}
## Estruturas construídas: [{"id": "campfire", "position": [x, y, z], "rotation": 0.0}, …].
var structures: Array[Dictionary] = []
## Bolsa deixada ao morrer: {} quando não existe.
var death_bag: Dictionary = {}


## Prepara uma partida nova com a seed indicada.
func reset_new_game(seed_value: int = DEFAULT_SEED) -> void:
	world_seed = seed_value
	player_position = Vector3.ZERO
	player_health = MAX_STAT
	player_hunger = MAX_STAT
	player_thirst = MAX_STAT
	inventory.clear()
	world_deltas.clear()
	structures.clear()
	death_bag.clear()


func to_dict() -> Dictionary:
	return {
		"seed": world_seed,
		"player":
		{
			"position": [player_position.x, player_position.y, player_position.z],
			"health": player_health,
			"hunger": player_hunger,
			"thirst": player_thirst,
		},
		"inventory": inventory.duplicate(true),
		"world_deltas": world_deltas.duplicate(true),
		"structures": structures.duplicate(true),
		"death_bag": death_bag.duplicate(true),
	}


## Restaura a partir de um dicionário (ex.: vindo de JSON, onde números chegam como float).
## Campos ausentes ou de tipo errado assumem o padrão de partida nova.
func from_dict(data: Dictionary) -> void:
	reset_new_game(int(data.get("seed", DEFAULT_SEED)))
	var player: Dictionary = _as_dict(data.get("player"))
	player_position = _to_vector3(player.get("position"))
	player_health = clampf(float(player.get("health", MAX_STAT)), 0.0, MAX_STAT)
	player_hunger = clampf(float(player.get("hunger", MAX_STAT)), 0.0, MAX_STAT)
	player_thirst = clampf(float(player.get("thirst", MAX_STAT)), 0.0, MAX_STAT)
	for entry: Variant in _as_array(data.get("inventory")):
		if entry is Dictionary:
			inventory.append((entry as Dictionary).duplicate(true))
	world_deltas = _as_dict(data.get("world_deltas")).duplicate(true)
	for entry: Variant in _as_array(data.get("structures")):
		if entry is Dictionary:
			structures.append((entry as Dictionary).duplicate(true))
	death_bag = _as_dict(data.get("death_bag")).duplicate(true)


func _as_dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


func _as_array(value: Variant) -> Array:
	return value if value is Array else []


func _to_vector3(value: Variant) -> Vector3:
	if value is Array and (value as Array).size() == 3:
		var a: Array = value
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO
