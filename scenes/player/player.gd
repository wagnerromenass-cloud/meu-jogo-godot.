class_name Player
extends CharacterBody3D
## Jogador em 3ª pessoa. Lê apenas ações do InputMap
## (toque, teclado e controle geram as mesmas ações).
## Movimento relativo à câmera: a câmera informa seu giro por `camera_yaw`.

signal state_changed(previous: PlayerMotor.State, current: PlayerMotor.State)
## Ação "interact" pressionada (Fase 3: coletar, beber, dormir…).
signal interact_requested
## Ação "attack" pressionada (Fase 7: combate).
signal attack_requested

@export
var movement_config: PlayerMovementConfig = preload("res://data/config/player_movement.tres")

## Giro (rad) da câmera em torno de Y; atualizado pela câmera a cada frame.
var camera_yaw: float = 0.0
var state: PlayerMotor.State = PlayerMotor.State.IDLE
## false = ignora comandos (menu aberto, morto, dormindo…); gravidade continua agindo.
var input_enabled: bool = true
## Multiplica a velocidade (ex.: fome/sede baixas deixam o jogador lento). 1 = normal.
var speed_multiplier: float = 1.0:
	set(value):
		speed_multiplier = maxf(0.0, value)

var _motor: PlayerMotor

@onready var _body_pivot: Node3D = %BodyPivot


func _ready() -> void:
	_motor = PlayerMotor.new(movement_config)


func _physics_process(delta: float) -> void:
	# deadzone 0: o joystick virtual já aplica a sua, e o InputMap já filtra cada eixo do controle;
	# a zona morta padrão de get_vector seria uma segunda (e distorceria o analógico).
	var input := Vector2.ZERO
	if input_enabled:
		input = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.0)
		if Input.is_action_just_pressed(&"interact"):
			interact_requested.emit()
		if Input.is_action_just_pressed(&"attack"):
			attack_requested.emit()
	var direction := PlayerMotor.camera_relative_direction(input, camera_yaw)
	var on_floor := is_on_floor()
	var sprinting := input_enabled and Input.is_action_pressed(&"sprint")
	var horizontal := _motor.horizontal_velocity(
		velocity, direction * speed_multiplier, sprinting, on_floor, delta
	)
	var vertical := velocity.y
	if on_floor:
		if input_enabled and Input.is_action_just_pressed(&"jump"):
			vertical = movement_config.jump_velocity
	else:
		vertical += get_gravity().y * delta
	velocity = Vector3(horizontal.x, vertical, horizontal.z)
	move_and_slide()

	if direction.length_squared() > 0.0001:
		var target_yaw := PlayerMotor.facing_yaw(direction)
		_body_pivot.rotation.y = lerp_angle(
			_body_pivot.rotation.y, target_yaw, minf(1.0, movement_config.turn_speed * delta)
		)
	_update_state()


## Direção para onde o corpo está virado (frente do modelo).
func get_facing_direction() -> Vector3:
	return -_body_pivot.global_transform.basis.z


func _update_state() -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var new_state := _motor.resolve_state(is_on_floor(), horizontal_speed)
	if new_state != state:
		var previous := state
		state = new_state
		state_changed.emit(previous, new_state)
