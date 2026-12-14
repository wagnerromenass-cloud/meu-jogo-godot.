extends "res://tests/framework/test_case.gd"


func test_full_screen_safe_area_maps_to_viewport() -> void:
	var r := SafeArea.to_viewport_rect(
		Rect2i(0, 0, 2712, 1220), Vector2i(2712, 1220), Vector2(1280, 720)
	)
	assert_eq(r, Rect2(0, 0, 1280, 720))


func test_notch_on_left_is_scaled() -> void:
	# POCO F6 em paisagem com recorte de câmera de 100 px à esquerda.
	var r := SafeArea.to_viewport_rect(
		Rect2i(100, 0, 2612, 1220), Vector2i(2712, 1220), Vector2(1600, 720)
	)
	assert_almost_eq(r.position.x, 100.0 * 1600.0 / 2712.0, 0.01)
	assert_almost_eq(r.end.x, 1600.0, 0.01)
	assert_almost_eq(r.size.y, 720.0, 0.01)


func test_invalid_sizes_return_full_viewport() -> void:
	var r := SafeArea.to_viewport_rect(Rect2i(), Vector2i.ZERO, Vector2(1280, 720))
	assert_eq(r, Rect2(0, 0, 1280, 720))


func test_result_never_exceeds_viewport() -> void:
	var r := SafeArea.to_viewport_rect(
		Rect2i(-50, -50, 3000, 2000), Vector2i(2712, 1220), Vector2(1280, 720)
	)
	assert_eq(r, Rect2(0, 0, 1280, 720))
