extends "res://tests/framework/test_case.gd"
## Eventos de toque reais injetados no viewport (coordenadas do viewport).

const TouchScene := preload("res://scenes/ui/touch_controls/touch_controls.tscn")
## ≈ 48 dp no POCO F6 (1220 px físicos de altura → 720 px de viewport).
const MIN_TOUCH_TARGET := 80.0

var _tc: TouchControls
var _looks: Array[Vector2] = []


func before_each() -> void:
	_tc = TouchScene.instantiate()
	add_child(_tc)
	_looks.clear()
	_tc.look_dragged.connect(func(rel: Vector2) -> void: _looks.append(rel))
	await wait_frames(1)


func after_each() -> void:
	_tc.reset()
	_tc.free()
	for a in ["attack", "jump", "interact", "sprint"]:
		Input.action_release(a)


func _screen() -> Rect2:
	return get_viewport().get_visible_rect()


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


func _left_point() -> Vector2:
	return _screen().position + _screen().size * Vector2(0.2, 0.6)


func _right_point() -> Vector2:
	return _screen().position + _screen().size * Vector2(0.6, 0.3)


func test_joystick_floats_where_finger_touches() -> void:
	var start := _left_point()
	_touch(start, 0, true)
	_drag(start + Vector2(110, 0), Vector2(110, 0), 0)
	assert_almost_eq(Input.get_action_strength("move_right"), 1.0, 0.001)
	assert_eq(Input.get_action_strength("move_left"), 0.0)
	_drag(start + Vector2(0, -60), Vector2(-110, -60), 0)
	var expected := (60.0 / 110.0 - 0.15) / 0.85
	assert_almost_eq(Input.get_action_strength("move_forward"), expected, 0.001, "analógico")
	assert_eq(Input.get_action_strength("move_right"), 0.0, "eixo X voltou a zero")


func test_joystick_release_stops_movement() -> void:
	var start := _left_point()
	_touch(start, 0, true)
	_drag(start + Vector2(0, 100), Vector2(0, 100), 0)
	assert_true(Input.is_action_pressed("move_back"))
	_touch(start + Vector2(0, 100), 0, false)
	for a in TouchControls.MOVE_ACTIONS:
		assert_false(Input.is_action_pressed(a), "%s solta" % a)
	assert_eq(_tc.get_joystick_output(), Vector2.ZERO)


func test_small_movement_inside_deadzone_does_nothing() -> void:
	var start := _left_point()
	_touch(start, 0, true)
	_drag(start + Vector2(10, 5), Vector2(10, 5), 0)
	for a in TouchControls.MOVE_ACTIONS:
		assert_false(Input.is_action_pressed(a))


func test_right_side_drag_rotates_camera() -> void:
	var p := _right_point()
	_touch(p, 3, true)
	_drag(p + Vector2(30, -10), Vector2(30, -10), 3)
	assert_eq(_looks, [Vector2(30, -10)] as Array[Vector2])
	for a in TouchControls.MOVE_ACTIONS:
		assert_false(Input.is_action_pressed(a), "arrasto da câmera não move o jogador")


func test_joystick_and_camera_at_the_same_time() -> void:
	var left := _left_point()
	var right := _right_point()
	_touch(left, 0, true)
	_touch(right, 1, true)
	_drag(left + Vector2(0, -110), Vector2(0, -110), 0)
	_drag(right + Vector2(15, 0), Vector2(15, 0), 1)
	assert_almost_eq(Input.get_action_strength("move_forward"), 1.0, 0.001)
	assert_eq(_looks.size(), 1)
	_touch(right, 1, false)
	assert_true(
		Input.is_action_pressed("move_forward"), "soltar o dedo da câmera não solta o joystick"
	)


func test_second_finger_on_left_does_not_steal_joystick() -> void:
	var left := _left_point()
	_touch(left, 0, true)
	_touch(left + Vector2(50, 50), 1, true)
	_drag(left + Vector2(50, 50) + Vector2(100, 0), Vector2(100, 0), 1)
	assert_false(Input.is_action_pressed("move_right"), "só o primeiro dedo controla o joystick")


func test_buttons_trigger_actions() -> void:
	var cases := {"AttackButton": "attack", "JumpButton": "jump", "InteractButton": "interact"}
	var i := 5
	for node_name: String in cases:
		var button: TouchScreenButton = _tc.get_node("%" + node_name)
		var center := _tc.get_button_center(button)
		_touch(center, i, true)
		assert_true(
			Input.is_action_pressed(cases[node_name]), "%s → %s" % [node_name, cases[node_name]]
		)
		_drag(center + Vector2(4, 0), Vector2(4, 0), i)  # dedo escorrega no botão
		_touch(center, i, false)
		assert_false(Input.is_action_pressed(cases[node_name]))
		assert_true(_looks.is_empty(), "toque no botão não gira a câmera")
		i += 1


func test_sprint_button_toggles_and_releases_with_joystick() -> void:
	var sprint: TouchScreenButton = _tc.get_node("%SprintButton")
	var left := _left_point()
	_touch(left, 0, true)
	_drag(left + Vector2(0, -110), Vector2(0, -110), 0)
	_touch(_tc.get_button_center(sprint), 2, true)
	_touch(_tc.get_button_center(sprint), 2, false)
	assert_true(_tc.sprint_active)
	assert_true(Input.is_action_pressed("sprint"))
	_touch(left + Vector2(0, -110), 0, false)
	assert_false(_tc.sprint_active, "soltar o joystick desliga a corrida")
	assert_false(Input.is_action_pressed("sprint"))


func test_buttons_are_large_enough_inside_safe_area_and_do_not_overlap() -> void:
	var safe := SafeArea.get_viewport_safe_rect(get_viewport())
	var buttons := _tc.get_buttons()
	for b in buttons:
		var r := (b.shape as CircleShape2D).radius
		assert_true(r * 2.0 >= MIN_TOUCH_TARGET, "%s: %s px" % [b.name, r * 2.0])
		var rect := Rect2(_tc.get_button_center(b) - Vector2.ONE * r, Vector2.ONE * r * 2.0)
		assert_true(safe.encloses(rect), "%s dentro da área segura" % b.name)
	for i in buttons.size():
		for j in range(i + 1, buttons.size()):
			var ri := (buttons[i].shape as CircleShape2D).radius
			var rj := (buttons[j].shape as CircleShape2D).radius
			var dist := _tc.get_button_center(buttons[i]).distance_to(
				_tc.get_button_center(buttons[j])
			)
			assert_true(
				dist >= ri + rj, "%s e %s não se sobrepõem" % [buttons[i].name, buttons[j].name]
			)


func test_buttons_stay_on_right_side_in_wide_and_narrow_screens() -> void:
	# O layout usa só a área visível: conferir que todos ficam na metade direita.
	var screen := _screen()
	for b in _tc.get_buttons():
		assert_true(_tc.get_button_center(b).x > screen.position.x + screen.size.x * 0.5, b.name)


func test_reset_releases_everything() -> void:
	var left := _left_point()
	_touch(left, 0, true)
	_drag(left + Vector2(110, 0), Vector2(110, 0), 0)
	_tc.set_sprint(true)
	_tc._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_false(Input.is_action_pressed("move_right"))
	assert_false(Input.is_action_pressed("sprint"))
	_drag(left + Vector2(200, 0), Vector2(90, 0), 0)
	assert_false(Input.is_action_pressed("move_right"), "dedo antigo não controla mais o joystick")
