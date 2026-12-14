extends "res://tests/framework/test_case.gd"

const R := 100.0
const DZ := 0.15


func test_inside_deadzone_is_zero() -> void:
	assert_eq(JoystickMath.compute_output(Vector2(10, 5), R, DZ), Vector2.ZERO)
	assert_eq(JoystickMath.compute_output(Vector2(15, 0), R, DZ), Vector2.ZERO, "na borda")


func test_full_deflection_is_unit_length() -> void:
	var out := JoystickMath.compute_output(Vector2(0, -100), R, DZ)
	assert_almost_eq(out.length(), 1.0)
	assert_almost_eq(out.y, -1.0)


func test_beyond_radius_saturates() -> void:
	var out := JoystickMath.compute_output(Vector2(300, 400), R, DZ)
	assert_almost_eq(out.length(), 1.0)
	assert_almost_eq(out.x, 0.6, 0.0001)
	assert_almost_eq(out.y, 0.8, 0.0001)


func test_rescaled_without_jump_after_deadzone() -> void:
	var just_out := JoystickMath.compute_output(Vector2(16, 0), R, DZ)
	assert_true(just_out.length() < 0.02, "logo após a zona morta a saída começa perto de 0")
	var half := JoystickMath.compute_output(Vector2(57.5, 0), R, DZ)
	assert_almost_eq(half.x, 0.5, 0.0001)


func test_zero_radius_is_safe() -> void:
	assert_eq(JoystickMath.compute_output(Vector2(10, 10), 0.0, DZ), Vector2.ZERO)


func test_clamp_knob() -> void:
	assert_eq(JoystickMath.clamp_knob(Vector2(30, 40), R), Vector2(30, 40))
	assert_almost_eq(JoystickMath.clamp_knob(Vector2(300, 400), R).length(), 100.0, 0.001)
