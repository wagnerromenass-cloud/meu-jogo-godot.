class_name PlayerCamera
extends Node3D
## Câmera em 3ª pessoa: rig independente (top_level) que segue o jogador.
## Giro por arrasto de toque/mouse (add_look_input) ou pelas ações look_* (controle/teclado).
## O SpringArm3D aproxima a câmera quando há parede entre ela e o jogador.

@export_group("Seguir")
@export var height_offset: float = 1.6
## Quanto maior, mais rápido o rig alcança o jogador (suavização exponencial).
@export var follow_sharpness: float = 14.0
@export var distance: float = 4.5

@export_group("Giro")
## Graus por pixel de arrasto (multiplicado pela sensibilidade do Settings).
@export var drag_degrees_per_pixel: float = 0.25
## Graus por segundo com o analógico/teclas no máximo.
@export var stick_degrees_per_second: float = 150.0
@export_range(-89.0, 0.0) var pitch_min_degrees: float = -60.0
@export_range(0.0, 89.0) var pitch_max_degrees: float = 30.0
@export var initial_pitch_degrees: float = -20.0

## Giro horizontal (rad). 0 = câmera atrás do jogador olhando para -Z.
var yaw: float = 0.0
## Inclinação (rad). Negativo = olhando para baixo.
var pitch: float = 0.0
var target: Player

@onready var camera: Camera3D = %Camera
@onready var _pitch_pivot: Node3D = %PitchPivot
@onready var _spring_arm: SpringArm3D = %SpringArm


func _ready() -> void:
	top_level = true
	pitch = deg_to_rad(initial_pitch_degrees)
	_spring_arm.spring_length = distance
	_apply_rotation()


func _process(delta: float) -> void:
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if stick != Vector2.ZERO:
		var step := deg_to_rad(stick_degrees_per_second) * delta * _sensitivity()
		_rotate_by(-stick.x * step, -stick.y * step)
	if target != null:
		var weight := 1.0 - exp(-follow_sharpness * delta)
		global_position = global_position.lerp(_target_point(), weight)
		target.camera_yaw = yaw


## Passa a seguir `player`, posicionando a câmera imediatamente atrás dele.
func follow(player: Player) -> void:
	target = player
	global_position = _target_point()
	player.camera_yaw = yaw


## Arrasto em pixels do viewport: dedo para a direita → gira para a direita;
## dedo para cima → olha para cima.
func add_look_input(relative: Vector2) -> void:
	var step := deg_to_rad(drag_degrees_per_pixel) * _sensitivity()
	_rotate_by(-relative.x * step, -relative.y * step)


## Distância atual da câmera ao pivô (menor que `distance` se houver obstáculo).
func get_current_distance() -> float:
	return _spring_arm.get_hit_length()


func _rotate_by(delta_yaw: float, delta_pitch: float) -> void:
	yaw = wrapf(yaw + delta_yaw, -PI, PI)
	pitch = clampf(
		pitch + delta_pitch, deg_to_rad(pitch_min_degrees), deg_to_rad(pitch_max_degrees)
	)
	_apply_rotation()
	if target != null:
		target.camera_yaw = yaw


func _apply_rotation() -> void:
	rotation = Vector3(0.0, yaw, 0.0)
	_pitch_pivot.rotation = Vector3(pitch, 0.0, 0.0)


func _target_point() -> Vector3:
	return target.global_position + Vector3.UP * height_offset


func _sensitivity() -> float:
	return Settings.camera_sensitivity
