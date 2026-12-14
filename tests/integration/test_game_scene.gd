extends "res://tests/framework/test_case.gd"
## Ponta a ponta: toque → ação → jogador/câmera, com a cena principal real.

const MainScene := preload("res://scenes/main/main.tscn")

var _main: Node
var _game: Game
var _sensitivity_before: float


func before_each() -> void:
	_sensitivity_before = Settings.camera_sensitivity
	Settings.camera_sensitivity = 1.0
	_main = MainScene.instantiate()
	add_child(_main)
	_game = _main.get_node("Game")
	await wait_physics_frames(10)


func after_each() -> void:
	_game.touch_controls.reset()
	_main.free()
	Settings.camera_sensitivity = _sensitivity_before


func _touch(pos: Vector2, index: int, pressed: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = index
	t.position = pos
	t.pressed = pressed
	get_viewport().push_input(t, true)


func _drag(pos: Vector2, relative: Vector2, index: int) -> void:
	var d := InputEventScreenDrag.new()
	d.index = index
	d.position = pos
	d.relative = relative
	get_viewport().push_input(d, true)


func test_player_spawns_at_marker_and_camera_follows() -> void:
	var spawn: Node3D = _game.world.get_node("%PlayerSpawn")
	assert_almost_eq(_game.player.global_position.x, spawn.global_position.x, 0.05)
	assert_almost_eq(_game.player.global_position.z, spawn.global_position.z, 0.05)
	assert_eq(_game.player_camera.target, _game.player)
	assert_true(_game.player_camera.camera.current)


func test_touch_joystick_moves_player() -> void:
	var screen := get_viewport().get_visible_rect()
	var start := screen.position + screen.size * Vector2(0.2, 0.6)
	var before := _game.player.global_position
	_touch(start, 0, true)
	_drag(start + Vector2(0, -110), Vector2(0, -110), 0)
	await wait_physics_frames(40)
	_touch(start + Vector2(0, -110), 0, false)
	var moved := _game.player.global_position - before
	assert_true(moved.z < -1.5, "andou para a frente da câmera: %s" % moved)


func test_touch_drag_rotates_camera_and_movement_follows() -> void:
	var screen := get_viewport().get_visible_rect()
	var right := screen.position + screen.size * Vector2(0.6, 0.3)
	_touch(right, 1, true)
	# 360 px × 0,25°/px = 90° para a direita → frente da câmera vira +X.
	_drag(right + Vector2(360, 0), Vector2(360, 0), 1)
	_touch(right + Vector2(360, 0), 1, false)
	assert_almost_eq(_game.player_camera.yaw, -PI / 2.0, 0.001)
	assert_almost_eq(_game.player.camera_yaw, -PI / 2.0, 0.001)
	var before := _game.player.global_position
	Input.action_press("move_forward")
	await wait_physics_frames(40)
	Input.action_release("move_forward")
	assert_true(_game.player.global_position.x - before.x > 1.5, "andou para +X")
