extends "res://tests/framework/test_case.gd"
## Jogador com física real sobre um chão plano.

const PlayerScene := preload("res://scenes/player/player.tscn")
const MOVE_ACTIONS: PackedStringArray = [
	"interact", "attack", "move_forward", "move_back", "move_left", "move_right", "sprint", "jump"
]

var _floor: StaticBody3D
var _player: Player


func before_each() -> void:
	_floor = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	_floor.add_child(shape)
	_floor.position.y = -0.5
	add_child(_floor)
	_player = PlayerScene.instantiate()
	add_child(_player)
	_player.global_position = Vector3(0, 0.05, 0)
	await wait_physics_frames(10)


func after_each() -> void:
	for action in MOVE_ACTIONS:
		Input.action_release(action)
	_player.free()
	_floor.free()


func test_starts_idle_on_floor() -> void:
	assert_true(_player.is_on_floor())
	assert_eq(_player.state, PlayerMotor.State.IDLE)


func test_walks_forward_relative_to_camera() -> void:
	var start := _player.global_position
	Input.action_press("move_forward")
	await wait_physics_frames(60)
	var moved := _player.global_position - start
	assert_true(moved.z < -2.5, "andou para -Z (frente da câmera): %s" % moved)
	assert_almost_eq(moved.x, 0.0, 0.01)
	assert_eq(_player.state, PlayerMotor.State.WALK)
	assert_true(_player.get_facing_direction().is_equal_approx(Vector3(0, 0, -1)))


func test_camera_yaw_changes_direction() -> void:
	_player.camera_yaw = -PI / 2.0  # câmera olhando para +X
	var start := _player.global_position
	Input.action_press("move_forward")
	await wait_physics_frames(60)
	var moved := _player.global_position - start
	assert_true(moved.x > 2.5, "andou para +X: %s" % moved)


func test_sprint_is_faster_and_sets_run_state() -> void:
	Input.action_press("move_right")
	Input.action_press("sprint")
	await wait_physics_frames(60)
	assert_eq(_player.state, PlayerMotor.State.RUN)
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	assert_almost_eq(speed, _player.movement_config.run_speed, 0.05)


func test_analog_strength_scales_speed() -> void:
	Input.action_press("move_forward", 0.5)
	await wait_physics_frames(60)
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	assert_almost_eq(speed, _player.movement_config.walk_speed * 0.5, 0.05)


func test_stops_when_input_released() -> void:
	Input.action_press("move_forward")
	await wait_physics_frames(30)
	Input.action_release("move_forward")
	await wait_physics_frames(30)
	assert_eq(_player.state, PlayerMotor.State.IDLE)


func test_jump_leaves_floor_and_lands() -> void:
	watch_signals(_player)
	Input.action_press("jump")
	await wait_physics_frames(2)
	Input.action_release("jump")
	await wait_physics_frames(10)
	assert_eq(_player.state, PlayerMotor.State.AIR)
	assert_true(_player.global_position.y > 0.3, "subiu: %s" % _player.global_position.y)
	await wait_physics_frames(90)
	assert_true(_player.is_on_floor(), "voltou ao chão")
	assert_signal_emitted(_player, "state_changed")


func test_gravity_pulls_player_down() -> void:
	_player.global_position = Vector3(0, 5, 0)
	await wait_physics_frames(90)
	assert_true(_player.is_on_floor())
	assert_almost_eq(_player.global_position.y, 0.0, 0.05)


func test_input_disabled_ignores_commands_but_keeps_gravity() -> void:
	_player.input_enabled = false
	var start := _player.global_position
	Input.action_press("move_forward")
	Input.action_press("jump")
	await wait_physics_frames(30)
	assert_almost_eq((_player.global_position - start).length(), 0.0, 0.01, "não se moveu")
	_player.global_position = Vector3(0, 3, 0)
	await wait_physics_frames(60)
	assert_true(_player.is_on_floor(), "gravidade continua agindo")


func test_speed_multiplier_scales_speed() -> void:
	_player.speed_multiplier = 0.5
	Input.action_press("move_forward")
	await wait_physics_frames(60)
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	assert_almost_eq(speed, _player.movement_config.walk_speed * 0.5, 0.05)
	_player.speed_multiplier = -3.0
	assert_eq(_player.speed_multiplier, 0.0, "nunca negativo")


func test_interact_and_attack_signals() -> void:
	watch_signals(_player)
	Input.action_press("interact")
	Input.action_press("attack")
	await wait_physics_frames(3)
	Input.action_release("interact")
	Input.action_release("attack")
	assert_signal_emitted(_player, "interact_requested", 1)
	assert_signal_emitted(_player, "attack_requested", 1)
	_player.input_enabled = false
	Input.action_press("interact")
	await wait_physics_frames(3)
	Input.action_release("interact")
	assert_signal_emitted(_player, "interact_requested", 1, "desabilitado não emite")
