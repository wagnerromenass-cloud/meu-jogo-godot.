extends "res://tests/framework/test_case.gd"

const CURVE := preload("res://data/world/day_night_curve.tres")


func test_sun_up_only_during_day() -> void:
	assert_false(CURVE.is_sun_up(3.0))
	assert_true(CURVE.is_sun_up(12.0))
	assert_false(CURVE.is_sun_up(22.0))
	assert_true(CURVE.sun_direction(12.0).y > 0.8, "sol alto ao meio-dia")
	assert_true(CURVE.sun_direction(2.0).y < 0.0, "sol abaixo do horizonte à noite")
	assert_true(CURVE.sun_direction(6.5).y < CURVE.sun_direction(9.0).y, "sobe pela manhã")


func test_sun_moves_east_to_west() -> void:
	var morning := CURVE.sun_direction(7.0)
	var evening := CURVE.sun_direction(18.5)
	assert_true(morning.dot(evening) < 0.0, "nasce de um lado e põe do outro")
	assert_almost_eq(CURVE.sun_direction(10.0).length(), 1.0, 0.0001)


func test_night_amount_and_light_curves() -> void:
	assert_almost_eq(CURVE.sample_value(CURVE.night_amount, 0.0, -1.0), 1.0, 0.01)
	assert_almost_eq(CURVE.sample_value(CURVE.night_amount, 12.0, -1.0), 0.0, 0.01)
	var noon := CURVE.sample_value(CURVE.sun_energy, 12.0, 0.0)
	assert_true(noon > 1.0)
	assert_true(CURVE.sample_value(CURVE.ambient_energy, 0.0, 0.0) < noon)


func test_colors_change_through_the_day() -> void:
	var noon := CURVE.sample_color(CURVE.sky_top, 12.0, Color.BLACK)
	var midnight := CURVE.sample_color(CURVE.sky_top, 0.0, Color.BLACK)
	assert_true(noon.get_luminance() > midnight.get_luminance() + 0.2)
	var sunset := CURVE.sample_color(CURVE.sun_color, 19.4, Color.BLACK)
	assert_true(sunset.r > sunset.b + 0.3, "pôr do sol alaranjado")


func test_hour_wraps() -> void:
	assert_almost_eq(DayNightCurve.hour_to_offset(36.0), 0.5, 0.0001)
	assert_almost_eq(DayNightCurve.hour_to_offset(-6.0), 0.75, 0.0001)
