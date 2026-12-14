extends "res://tests/framework/test_case.gd"

const EXPECTED_ORDER: PackedStringArray = [
	"EventBus", "Settings", "GameState", "WorldClock", "SaveManager"
]


func test_autoloads_loaded_in_order() -> void:
	var names: PackedStringArray = []
	for child in get_tree().root.get_children():
		if child.name in EXPECTED_ORDER:
			names.append(child.name)
	assert_eq(names, EXPECTED_ORDER)


func test_save_manager_wired_to_autoloads() -> void:
	var sm: Node = get_tree().root.get_node("SaveManager")
	assert_eq(sm.game_state, get_tree().root.get_node("GameState"))
	assert_eq(sm.world_clock, get_tree().root.get_node("WorldClock"))


func test_clock_is_stopped_outside_a_game() -> void:
	assert_false(get_tree().root.get_node("WorldClock").running)
	assert_false(get_tree().root.get_node("GameState").in_game)
