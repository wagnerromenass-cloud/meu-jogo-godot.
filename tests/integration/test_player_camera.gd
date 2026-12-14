extends "res://tests/framework/test_case.gd"

const CameraScene := preload("res://scenes/player/player_camera.tscn")
const PlayerScene := preload("res://scenes/player/player.tscn")

var _cam: PlayerCamera
var _player: Player
var _floor: StaticBody3D
var _sensitivity_before: float


func before_each() -> void:
	_sensitivity_before = Settings.camera_sensitivity
	Settings.camera_sensitivity = 1.0
	_floor = _make_box(Vector3(100, 1, 100), Vector3(0, -0.5, 0))
	_player = PlayerScene.instantiate()
	add_child(_player)
	_cam = CameraScene.instantiate()
	add_child(_cam)
	_cam.follow(_player)
	await wait_physics_frames(3)


func after_each() -> void:
	for a in ["look_left", "look_right", "look_up", "look_down"]:
		Input.action_release(a)
	Settings.camera_sensitivity = _sensitivity_before
	_cam.free()
	_player.free()
	_floor.free()


func _make_box(size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	add_child(body)
	return body


func test_camera_is_behind_and_above_player() -> void:
	await wait_frames(2)
	var cam_pos := _cam.camera.global_position
	assert_true(cam_pos.z > 2.0, "atrás do jogador (+Z): %s" % cam_pos)
	assert_true(cam_pos.y > _cam.height_offset, "acima do pivô com pitch negativo: %s" % cam_pos)
	assert_true(_cam.camera.current)


func test_camera_looks_toward_player() -> void:
	await wait_frames(2)
	var to_player := (_player.global_position - _cam.camera.global_position).normalized()
	var forward := -_cam.camera.global_transform.basis.z
	assert_true(forward.dot(to_player) > 0.9, "câmera aponta para o jogador")


func test_drag_right_turns_right_and_updates_player_yaw() -> void:
	_cam.add_look_input(Vector2(100, 0))
	assert_almost_eq(_cam.yaw, deg_to_rad(-25.0), 0.0001, "100 px × 0,25°/px")
	assert_almost_eq(_player.camera_yaw, _cam.yaw, 0.0001, "repassado na hora, sem esperar frame")


func test_drag_up_looks_up_and_pitch_is_clamped() -> void:
	var before := _cam.pitch
	_cam.add_look_input(Vector2(0, -20))
	assert_true(_cam.pitch > before, "arrastar para cima olha para cima")
	_cam.add_look_input(Vector2(0, -10000))
	assert_almost_eq(_cam.pitch, deg_to_rad(_cam.pitch_max_degrees), 0.0001)
	_cam.add_look_input(Vector2(0, 10000))
	assert_almost_eq(_cam.pitch, deg_to_rad(_cam.pitch_min_degrees), 0.0001)


func test_sensitivity_from_settings() -> void:
	Settings.camera_sensitivity = 2.0
	_cam.add_look_input(Vector2(10, 0))
	assert_almost_eq(_cam.yaw, deg_to_rad(-5.0), 0.0001)


func test_stick_look() -> void:
	Input.action_press("look_right")
	await wait_frames(30)
	assert_true(_cam.yaw < -0.5, "analógico gira a câmera: yaw=%s" % _cam.yaw)


func test_follows_moving_player() -> void:
	_player.global_position = Vector3(10, 0, 0)
	await wait_frames(60)
	assert_almost_eq(_cam.global_position.x, 10.0, 0.05)


func test_wall_pulls_camera_closer() -> void:
	var wall := _make_box(Vector3(6, 6, 0.5), Vector3(0, 2, 2.0))
	await wait_physics_frames(3)
	await wait_frames(2)
	assert_true(
		_cam.get_current_distance() < _cam.distance - 1.0,
		"câmera não atravessa a parede: %s" % _cam.get_current_distance()
	)
	wall.free()
