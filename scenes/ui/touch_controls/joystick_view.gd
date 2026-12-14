extends Control
## Desenho do joystick virtual (base + pino). Só redesenha quando o estado muda.
## mouse_filter = IGNORE: nunca consome toques.

@export var base_color: Color = Color(1, 1, 1, 0.18)
@export var ring_color: Color = Color(1, 1, 1, 0.45)
@export var knob_color: Color = Color(1, 1, 1, 0.6)
@export var idle_alpha: float = 0.45

var _center: Vector2 = Vector2.ZERO
var _knob_offset: Vector2 = Vector2.ZERO
var _radius: float = 100.0
var _active: bool = false


func show_state(center: Vector2, knob_offset: Vector2, radius: float, active: bool) -> void:
	if (
		center == _center
		and knob_offset == _knob_offset
		and is_equal_approx(radius, _radius)
		and active == _active
	):
		return
	_center = center
	_knob_offset = knob_offset
	_radius = radius
	_active = active
	queue_redraw()


func _draw() -> void:
	var alpha := 1.0 if _active else idle_alpha
	draw_circle(_center, _radius, Color(base_color, base_color.a * alpha))
	draw_arc(_center, _radius, 0.0, TAU, 48, Color(ring_color, ring_color.a * alpha), 3.0, true)
	draw_circle(_center + _knob_offset, _radius * 0.42, Color(knob_color, knob_color.a * alpha))
