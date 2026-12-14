class_name TouchControls
extends CanvasLayer
## Controles de toque (paisagem):
## - metade esquerda: joystick flutuante → ações move_* com força analógica;
## - metade direita: arrastar gira a câmera → sinal look_dragged;
## - botões (TouchScreenButton, multitoque nativo): Atacar, Pular, Interagir → ações;
##   Correr alterna a ação sprint e desliga sozinho quando o joystick é solto.
## Usa _unhandled_input: painéis de UI (Control) por cima têm prioridade automaticamente.

signal look_dragged(relative: Vector2)
signal sprint_toggled(active: bool)

const MOVE_ACTIONS: PackedStringArray = ["move_left", "move_right", "move_forward", "move_back"]

@export_group("Joystick")
@export var joystick_radius: float = 110.0
@export_range(0.0, 0.9, 0.01) var joystick_deadzone: float = 0.15
## Fração da largura da tela (a partir da esquerda) reservada ao joystick.
@export_range(0.2, 0.7, 0.05) var joystick_region: float = 0.5

@export_group("Botões")
@export var screen_margin: float = 28.0
@export var primary_radius: float = 70.0
@export var secondary_radius: float = 50.0
## Folga em volta dos botões onde o arrasto de câmera não começa.
@export var button_padding: float = 12.0

var sprint_active: bool = false

var _joy_index: int = -1
var _joy_center: Vector2 = Vector2.ZERO
var _joy_output: Vector2 = Vector2.ZERO
var _look_index: int = -1
var _safe_rect: Rect2 = Rect2()

@onready var _joystick_view: Control = %JoystickView
@onready var _attack_button: TouchScreenButton = %AttackButton
@onready var _jump_button: TouchScreenButton = %JumpButton
@onready var _interact_button: TouchScreenButton = %InteractButton
@onready var _sprint_button: TouchScreenButton = %SprintButton


func _ready() -> void:
	_setup_button(_attack_button, primary_radius, Color(0.92, 0.42, 0.32))
	_setup_button(_jump_button, secondary_radius, Color(0.45, 0.7, 0.95))
	_setup_button(_interact_button, secondary_radius, Color(0.95, 0.85, 0.4))
	_setup_button(_sprint_button, secondary_radius, Color(0.55, 0.9, 0.55))
	_sprint_button.pressed.connect(toggle_sprint)
	get_viewport().size_changed.connect(layout)
	layout()


func _notification(what: int) -> void:
	# Dedos "presos" ao sair do app: soltar tudo.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		reset()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_on_drag(event as InputEventScreenDrag)


## Reposiciona botões e joystick conforme o tamanho da tela e a área segura (notch).
func layout() -> void:
	_safe_rect = SafeArea.get_viewport_safe_rect(get_viewport())
	var m := screen_margin
	var attack := _safe_rect.end - Vector2(m + primary_radius, m + primary_radius)
	_place(_attack_button, attack)
	_place(_jump_button, attack + Vector2(-160.0, 15.0))
	_place(_interact_button, attack + Vector2(-20.0, -160.0))
	_place(_sprint_button, attack + Vector2(-150.0, -120.0))
	_update_joystick_view()


## Vetor atual do joystick (x direita, y trás), 0–1.
func get_joystick_output() -> Vector2:
	return _joy_output


func toggle_sprint() -> void:
	set_sprint(not sprint_active)


func set_sprint(active: bool) -> void:
	if active == sprint_active:
		return
	sprint_active = active
	if active:
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")
	_sprint_button.modulate = Color(1.4, 1.4, 1.4) if active else Color.WHITE
	sprint_toggled.emit(active)


## Solta joystick, arrasto e corrida (ex.: app foi para segundo plano).
func reset() -> void:
	_joy_index = -1
	_look_index = -1
	_set_joystick_output(Vector2.ZERO)
	set_sprint(false)
	_update_joystick_view()


## Centro de um botão em coordenadas do viewport (a textura é desenhada a partir do canto).
func get_button_center(button: TouchScreenButton) -> Vector2:
	return button.position + Vector2.ONE * _button_radius(button)


func get_buttons() -> Array[TouchScreenButton]:
	return [_attack_button, _jump_button, _interact_button, _sprint_button]


func is_over_button(point: Vector2) -> bool:
	for button in get_buttons():
		if point.distance_to(get_button_center(button)) <= _button_radius(button) + button_padding:
			return true
	return false


func _on_touch(touch: InputEventScreenTouch) -> void:
	if touch.pressed:
		if is_over_button(touch.position):
			return  # o TouchScreenButton trata
		var joystick_limit := _safe_rect.position.x + _safe_rect.size.x * joystick_region
		if touch.position.x < joystick_limit:
			if _joy_index == -1:
				_joy_index = touch.index
				_joy_center = touch.position
				_set_joystick_output(Vector2.ZERO)
				_update_joystick_view()
		elif _look_index == -1:
			_look_index = touch.index
	else:
		if touch.index == _joy_index:
			_joy_index = -1
			_set_joystick_output(Vector2.ZERO)
			set_sprint(false)  # parar de andar desliga a corrida
			_update_joystick_view()
		elif touch.index == _look_index:
			_look_index = -1


func _on_drag(drag: InputEventScreenDrag) -> void:
	if drag.index == _joy_index:
		var offset := drag.position - _joy_center
		_set_joystick_output(
			JoystickMath.compute_output(offset, joystick_radius, joystick_deadzone)
		)
		_update_joystick_view(offset)
	elif drag.index == _look_index:
		look_dragged.emit(drag.relative)


## Converte o vetor do joystick em forças das ações move_* (cada eixo em uma ação).
func _set_joystick_output(output: Vector2) -> void:
	_joy_output = output
	_apply_axis(&"move_left", &"move_right", output.x)
	_apply_axis(&"move_forward", &"move_back", output.y)


func _apply_axis(negative: StringName, positive: StringName, value: float) -> void:
	if value > 0.0:
		Input.action_release(negative)
		Input.action_press(positive, value)
	elif value < 0.0:
		Input.action_release(positive)
		Input.action_press(negative, -value)
	else:
		Input.action_release(negative)
		Input.action_release(positive)


func _update_joystick_view(offset: Vector2 = Vector2.ZERO) -> void:
	if _joy_index == -1:
		var rest := Vector2(
			_safe_rect.position.x + screen_margin + joystick_radius,
			_safe_rect.end.y - screen_margin - joystick_radius
		)
		_joystick_view.show_state(rest, Vector2.ZERO, joystick_radius, false)
	else:
		var knob := JoystickMath.clamp_knob(offset, joystick_radius)
		_joystick_view.show_state(_joy_center, knob, joystick_radius, true)


func _place(button: TouchScreenButton, center: Vector2) -> void:
	button.position = center - Vector2.ONE * _button_radius(button)


func _button_radius(button: TouchScreenButton) -> float:
	return (button.shape as CircleShape2D).radius


## Gera a textura circular e a forma de toque do botão (uma vez, sem arquivos de imagem).
func _setup_button(button: TouchScreenButton, radius: float, color: Color) -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.9, 0.96, 1.0])
	gradient.colors = PackedColorArray(
		[Color(color, 0.35), Color(color, 0.45), Color(color, 0.85), Color(color, 0.0)]
	)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = int(radius * 2.0)
	texture.height = int(radius * 2.0)
	button.texture_normal = texture
	var shape := CircleShape2D.new()
	shape.radius = radius
	button.shape = shape
	button.shape_centered = true
	var label := button.get_node_or_null("Label") as Label
	if label != null:
		label.size = Vector2(radius * 2.0, radius * 2.0)
		label.position = Vector2.ZERO
