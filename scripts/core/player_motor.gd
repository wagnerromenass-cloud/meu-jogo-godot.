class_name PlayerMotor
extends RefCounted
## Regras de movimento do jogador (puras, testáveis sem física).

enum State { IDLE, WALK, RUN, AIR }

## Abaixo desta velocidade horizontal (m/s) o jogador é considerado parado.
const IDLE_SPEED := 0.1

var config: PlayerMovementConfig


func _init(movement_config: PlayerMovementConfig) -> void:
	config = movement_config


## Entrada 2D (x = direita, y = trás, como Input.get_vector) → direção no mundo relativa à câmera.
## A magnitude (0–1) é preservada para movimento analógico.
static func camera_relative_direction(input: Vector2, camera_yaw: float) -> Vector3:
	var limited := input.limit_length(1.0)
	return Vector3(limited.x, 0.0, limited.y).rotated(Vector3.UP, camera_yaw)


## Ângulo Y para um Node3D (que olha para -Z) apontar na direção `direction`.
static func facing_yaw(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)


## Nova velocidade horizontal a partir da atual e da direção desejada (magnitude 0–1).
func horizontal_velocity(
	current: Vector3, move_direction: Vector3, sprinting: bool, on_floor: bool, delta: float
) -> Vector3:
	var max_speed := config.run_speed if sprinting else config.walk_speed
	var target := Vector3(move_direction.x, 0.0, move_direction.z) * max_speed
	var rate := config.acceleration if target.length_squared() > 0.0 else config.deceleration
	if not on_floor:
		rate *= config.air_control
	var flat := Vector3(current.x, 0.0, current.z)
	return flat.move_toward(target, rate * delta)


func resolve_state(on_floor: bool, horizontal_speed: float) -> State:
	if not on_floor:
		return State.AIR
	if horizontal_speed < IDLE_SPEED:
		return State.IDLE
	if horizontal_speed > config.walk_speed + IDLE_SPEED:
		return State.RUN
	return State.WALK
