extends "res://tests/framework/test_case.gd"

const SaveManagerScript := preload("res://autoload/save_manager.gd")
const GameStateScript := preload("res://autoload/game_state.gd")
const WorldClockScript := preload("res://autoload/world_clock.gd")
const TEST_PATH := "user://test_savegame.json"

var _sm: Node
var _state: Node
var _clock: Node


func before_each() -> void:
	DirAccess.remove_absolute(TEST_PATH)
	_state = GameStateScript.new()
	_clock = WorldClockScript.new()
	_sm = SaveManagerScript.new()
	_sm.save_path = TEST_PATH
	_sm.game_state = _state
	_sm.world_clock = _clock
	add_child(_sm)


func after_each() -> void:
	_sm.free()
	_state.free()
	_clock.free()
	DirAccess.remove_absolute(TEST_PATH)
	DirAccess.remove_absolute(TEST_PATH + ".tmp")


func _write(text: String) -> void:
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_save_then_load_restores_everything() -> void:
	_state.reset_new_game(99)
	_state.player_thirst = 33.0
	_state.inventory.append({"id": "stone", "count": 7})
	_clock.set_time(19.25, 3)
	assert_eq(_sm.save_game(), OK)
	assert_true(_sm.has_save())
	assert_false(FileAccess.file_exists(TEST_PATH + ".tmp"), "arquivo temporário removido")

	_state.reset_new_game()
	_clock.set_time(8.0, 1)
	assert_eq(_sm.load_game(), OK)
	assert_eq(_state.world_seed, 99)
	assert_almost_eq(_state.player_thirst, 33.0)
	assert_eq(_state.inventory[0]["count"], 7.0, "JSON devolve números como float")
	assert_eq(_clock.day, 3)
	assert_almost_eq(_clock.time_of_day, 19.25)


func test_save_file_is_versioned_json() -> void:
	_sm.save_game()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_PATH))
	assert_eq(data["save_version"], 1)
	for key in ["seed", "player", "inventory", "world_deltas", "structures", "time_of_day", "day"]:
		assert_has(data, key)


func test_missing_save() -> void:
	assert_eq(_sm.load_game(), ERR_FILE_NOT_FOUND)


func test_corrupted_save_does_not_touch_state() -> void:
	_state.reset_new_game(5)
	_write("{isto não é json")
	assert_eq(_sm.load_game(), ERR_FILE_CORRUPT)
	assert_eq(_state.world_seed, 5)


func test_future_version_is_rejected() -> void:
	_state.reset_new_game(5)
	_write(JSON.stringify({"save_version": 999, "seed": 1}))
	assert_eq(_sm.load_game(), ERR_INVALID_DATA)
	assert_eq(_state.world_seed, 5)


func test_saves_on_app_pause_only_in_game() -> void:
	_sm._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_false(_sm.has_save(), "fora da partida não salva")
	_state.in_game = true
	_sm._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_true(_sm.has_save())


func test_delete_save() -> void:
	_sm.save_game()
	_sm.delete_save()
	assert_false(_sm.has_save())
