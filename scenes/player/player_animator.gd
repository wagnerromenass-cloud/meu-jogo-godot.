class_name PlayerAnimator
extends Node
## Escolhe a animação do jogador a partir do estado (sinal state_changed) e ajusta a velocidade
## de reprodução à velocidade real (pés não "patinam").
## Animações provisórias (procedurais sobre o nó Visual) vivem no AnimationPlayer de player.tscn;
## o modelo final (Fase 9) só precisa fornecer animações com os mesmos nomes.

const ANIMATIONS: Dictionary = {
	PlayerMotor.State.IDLE: &"idle",
	PlayerMotor.State.WALK: &"walk",
	PlayerMotor.State.RUN: &"run",
	PlayerMotor.State.AIR: &"air",
}
const MIN_PLAYBACK_SPEED := 0.6
const MAX_PLAYBACK_SPEED := 1.5

@export var player: Player
@export var animation_player: AnimationPlayer
## Tempo de transição entre animações (s).
@export var blend_time: float = 0.15


func _ready() -> void:
	player.state_changed.connect(_on_state_changed)
	animation_player.play(ANIMATIONS[player.state])


func _process(_delta: float) -> void:
	var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
	animation_player.speed_scale = playback_speed(
		player.state, horizontal_speed, player.movement_config
	)


## Animação atual (para depuração e testes).
func get_current_animation() -> StringName:
	return animation_player.current_animation


## Velocidade de reprodução: proporcional à velocidade real em andar/correr; 1 nos demais estados.
static func playback_speed(
	state: PlayerMotor.State, horizontal_speed: float, config: PlayerMovementConfig
) -> float:
	var reference := 0.0
	match state:
		PlayerMotor.State.WALK:
			reference = config.walk_speed
		PlayerMotor.State.RUN:
			reference = config.run_speed
		_:
			return 1.0
	return clampf(horizontal_speed / reference, MIN_PLAYBACK_SPEED, MAX_PLAYBACK_SPEED)


func _on_state_changed(_previous: PlayerMotor.State, current: PlayerMotor.State) -> void:
	animation_player.play(ANIMATIONS[current], blend_time)
