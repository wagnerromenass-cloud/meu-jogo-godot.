extends "res://tests/framework/test_case.gd"
## Trava as decisões de configuração do ADR-0002 e o InputMap da ARCHITECTURE §10.

const REQUIRED_ACTIONS: PackedStringArray = [
	"move_forward",
	"move_back",
	"move_left",
	"move_right",
	"look_left",
	"look_right",
	"look_up",
	"look_down",
	"interact",
	"attack",
	"sprint",
	"jump",
	"open_inventory",
	"open_build",
	"pause",
]


func test_renderer_is_mobile_with_fallback() -> void:
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "mobile")
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile"), "mobile")
	assert_true(ProjectSettings.get_setting("rendering/rendering_device/fallback_to_opengl3"))


func test_physics_is_jolt() -> void:
	assert_eq(ProjectSettings.get_setting("physics/3d/physics_engine"), "Jolt Physics")


func test_frame_rate_and_scaling() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/max_fps"), 60)
	assert_eq(
		ProjectSettings.get_setting("rendering/scaling_3d/mode"),
		0,
		"bilinear (FSR1 exige Forward+)"
	)
	assert_almost_eq(ProjectSettings.get_setting("rendering/scaling_3d/scale"), 0.75, 0.001)


func test_android_display_settings() -> void:
	assert_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/aspect"), "expand")
	assert_eq(ProjectSettings.get_setting("display/window/handheld/orientation"), 4)
	assert_true(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse"))
	assert_true(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc"))


func test_main_scene_is_set() -> void:
	assert_eq(
		ProjectSettings.get_setting("application/run/main_scene"), "res://scenes/main/main.tscn"
	)


func test_all_input_actions_exist_with_desktop_binding() -> void:
	for action in REQUIRED_ACTIONS:
		assert_true(InputMap.has_action(action), "ação ausente: %s" % action)
		if InputMap.has_action(action):
			assert_false(
				InputMap.action_get_events(action).is_empty(), "ação sem atalho: %s" % action
			)


func test_physics_layer_names() -> void:
	var expected := [
		"world", "player", "creatures", "interactables", "structures", "camera_blockers"
	]
	for i in expected.size():
		assert_eq(
			ProjectSettings.get_setting("layer_names/3d_physics/layer_%d" % (i + 1)), expected[i]
		)
