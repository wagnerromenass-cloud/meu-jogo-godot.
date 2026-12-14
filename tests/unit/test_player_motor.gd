extends "res://tests/framework/test_case.gd"

const CONFIG := preload("res://data/config/player_movement.tres")
const DT := 1.0 / 60.0

var _motor: PlayerMotor


func before_each() -> void:
	_motor = PlayerMotor.new(CONFIG)


func _run(
	frames: int, dir: Vector3, sprint: bool, on_floor: bool, start := Vector3.ZERO
) -> Vector3:
	var v := start
	for i in frames:
		v = _motor.horizontal_velocity(v, dir, sprint, on_floor, DT)
	return v


func test_config_matches_gdd_intent() -> void:
	assert_true(CONFIG.run_speed > CONFIG.walk_speed)
	assert_true(CONFIG.deceleration >= CONFIG.acceleration, "parar é mais rápido que arrancar")


func test_accelerates_to_walk_speed() -> void:
	var v := _run(5, Vector3.FORWARD, false, true)
	assert_true(v.length() > 0.0 and v.length() < CONFIG.walk_speed, "ainda acelerando")
	v = _run(120, Vector3.FORWARD, false, true)
	assert_almost_eq(v.length(), CONFIG.walk_speed, 0.001)
	assert_almost_eq(v.normalized().z, -1.0, 0.001)


func test_reaches_walk_speed_in_under_quarter_second() -> void:
	var frames := ceili(0.25 / DT)
	assert_almost_eq(_run(frames, Vector3.FORWARD, false, true).length(), CONFIG.walk_speed, 0.001)


func test_sprint_reaches_run_speed() -> void:
	assert_almost_eq(_run(120, Vector3.RIGHT, true, true).length(), CONFIG.run_speed, 0.001)


func test_analog_input_scales_speed() -> void:
	var v := _run(120, Vector3.FORWARD * 0.5, false, true)
	assert_almost_eq(v.length(), CONFIG.walk_speed * 0.5, 0.001)


func test_decelerates_to_stop() -> void:
	var v := _run(60, Vector3.ZERO, false, true, Vector3(0, 0, -CONFIG.run_speed))
	assert_eq(v, Vector3.ZERO)


func test_air_control_is_reduced() -> void:
	var ground := _run(3, Vector3.RIGHT, false, true)
	var air := _run(3, Vector3.RIGHT, false, false)
	assert_almost_eq(air.length(), ground.length() * CONFIG.air_control, 0.0001)


func test_vertical_component_is_ignored() -> void:
	var v := _motor.horizontal_velocity(Vector3(0, -9, 0), Vector3.ZERO, false, true, DT)
	assert_eq(v.y, 0.0)


func test_camera_relative_direction() -> void:
	var fwd := PlayerMotor.camera_relative_direction(Vector2(0, -1), 0.0)
	assert_true(fwd.is_equal_approx(Vector3(0, 0, -1)), "frente da câmera sem giro é -Z")
	var turned := PlayerMotor.camera_relative_direction(Vector2(0, -1), PI / 2.0)
	assert_true(turned.is_equal_approx(Vector3(-1, 0, 0)), "câmera girada 90° à esquerda")
	var diag := PlayerMotor.camera_relative_direction(Vector2(1, 1), 0.0)
	assert_almost_eq(diag.length(), 1.0, 0.0001, "diagonal limitada a 1")


func test_facing_yaw_points_node_forward_to_direction() -> void:
	for dir: Vector3 in [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-0.6, 0, 0.8)]:
		var basis := Basis(Vector3.UP, PlayerMotor.facing_yaw(dir))
		assert_true((-basis.z).is_equal_approx(dir.normalized()), "olhando para %s" % dir)


func test_resolve_state() -> void:
	assert_eq(_motor.resolve_state(false, 0.0), PlayerMotor.State.AIR)
	assert_eq(_motor.resolve_state(true, 0.05), PlayerMotor.State.IDLE)
	assert_eq(_motor.resolve_state(true, CONFIG.walk_speed), PlayerMotor.State.WALK)
	assert_eq(_motor.resolve_state(true, CONFIG.run_speed), PlayerMotor.State.RUN)
