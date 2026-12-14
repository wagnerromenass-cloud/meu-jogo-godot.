extends "res://tests/framework/test_case.gd"

const MainScene := preload("res://scenes/main/main.tscn")

var _main: Node


func before_each() -> void:
	_main = MainScene.instantiate()
	add_child(_main)
	await wait_frames(2)


func after_each() -> void:
	_main.free()


func _overlay() -> CanvasLayer:
	return _main.get_node("DebugOverlay")


func test_main_scene_has_debug_overlay() -> void:
	assert_not_null(_main.get_node_or_null("DebugOverlay"))


func test_overlay_visible_in_debug_builds() -> void:
	assert_eq(_overlay().visible, OS.is_debug_build())


func test_overlay_shows_performance_stats() -> void:
	_overlay().visible = true
	_overlay().refresh()
	var text: String = _overlay().get_node("%StatsLabel").text
	assert_has(text, "FPS")
	assert_has(text, "Draw calls")
	assert_has(text, "Qualidade: Médio")


func test_toggle_with_action_and_three_finger_tap() -> void:
	var overlay := _overlay()
	var before := overlay.visible
	var key := InputEventAction.new()
	key.action = "toggle_debug"
	key.pressed = true
	overlay._unhandled_input(key)
	assert_eq(overlay.visible, not before, "F3 alterna")
	for i in 3:
		var t := InputEventScreenTouch.new()
		t.index = i
		t.pressed = true
		overlay._unhandled_input(t)
	assert_eq(overlay.visible, before, "3 dedos alternam de volta")


func test_hidden_overlay_skips_refresh() -> void:
	var overlay := _overlay()
	overlay.visible = false
	overlay.get_node("%StatsLabel").text = "inalterado"
	overlay.refresh()
	assert_eq(overlay.get_node("%StatsLabel").text, "inalterado")


func test_quality_button_cycles_presets() -> void:
	var overlay := _overlay()
	var button: Button = overlay.get_node("%QualityButton")
	assert_true(button.custom_minimum_size.y >= 48.0, "alvo de toque ≥ 48")
	Settings.set_quality(&"high", false)
	button.pressed.emit()
	assert_eq(Settings.quality_id, &"economy", "depois do último volta ao primeiro")
	button.pressed.emit()
	assert_eq(Settings.quality_id, &"low")
	Settings.set_quality(Settings.DEFAULT_QUALITY)
