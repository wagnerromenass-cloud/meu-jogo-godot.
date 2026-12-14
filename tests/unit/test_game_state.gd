extends "res://tests/framework/test_case.gd"

const GameStateScript := preload("res://autoload/game_state.gd")

var _state: Node


func before_each() -> void:
	_state = GameStateScript.new()


func after_each() -> void:
	_state.free()


func _populate() -> void:
	_state.reset_new_game(42)
	_state.player_position = Vector3(10.5, 2.0, -3.25)
	_state.player_health = 80.0
	_state.player_hunger = 55.5
	_state.player_thirst = 12.0
	_state.inventory.append({"id": "wood", "count": 5})
	_state.world_deltas["3,4"] = [{"index": 12, "respawn_at": 1234.5}]
	_state.structures.append({"id": "campfire", "position": [1.0, 0.0, 2.0], "rotation": 0.5})
	_state.death_bag = {"position": [0.0, 0.0, 0.0], "items": []}


func test_new_game_defaults() -> void:
	_populate()
	_state.reset_new_game()
	assert_eq(_state.world_seed, 1337)
	assert_eq(_state.player_health, 100.0)
	assert_true(_state.inventory.is_empty())
	assert_true(_state.world_deltas.is_empty())
	assert_true(_state.death_bag.is_empty())


func test_roundtrip_through_json_preserves_state() -> void:
	_populate()
	var json_text := JSON.stringify(_state.to_dict())
	var restored: Node = GameStateScript.new()
	restored.from_dict(JSON.parse_string(json_text))
	# Ponto fixo: após um ciclo, salvar/carregar de novo produz exatamente o mesmo JSON.
	var second := JSON.stringify(restored.to_dict())
	var again: Node = GameStateScript.new()
	again.from_dict(JSON.parse_string(second))
	assert_eq(JSON.stringify(again.to_dict()), second)
	again.free()
	assert_eq(restored.world_deltas["3,4"][0]["index"], 12)
	assert_eq(restored.world_deltas["3,4"][0]["respawn_at"], 1234.5)
	assert_eq(restored.structures[0]["rotation"], 0.5)
	assert_eq(restored.death_bag.size(), 2)
	assert_eq(restored.world_seed, 42, "seed volta como int")
	assert_eq(restored.player_position, Vector3(10.5, 2.0, -3.25))
	assert_almost_eq(restored.player_hunger, 55.5)
	assert_eq(restored.inventory[0]["id"], "wood")
	restored.free()


func test_to_dict_returns_copies() -> void:
	_populate()
	var data: Dictionary = _state.to_dict()
	(data["inventory"] as Array).clear()
	assert_eq(_state.inventory.size(), 1, "alterar o dicionário não pode alterar o estado")


func test_invalid_data_falls_back_to_defaults() -> void:
	_state.from_dict({"player": "lixo", "inventory": 3, "structures": [1, {"id": "x"}], "seed": 7})
	assert_eq(_state.world_seed, 7)
	assert_eq(_state.player_position, Vector3.ZERO)
	assert_eq(_state.player_health, 100.0)
	assert_true(_state.inventory.is_empty())
	assert_eq(_state.structures.size(), 1, "entradas que não são dicionário são ignoradas")


func test_stats_are_clamped() -> void:
	_state.from_dict({"player": {"health": 500, "hunger": -20}})
	assert_eq(_state.player_health, 100.0)
	assert_eq(_state.player_hunger, 0.0)
