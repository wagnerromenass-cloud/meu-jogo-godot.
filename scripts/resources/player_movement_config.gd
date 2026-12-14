class_name PlayerMovementConfig
extends Resource
## Parâmetros de movimento do jogador (balanceamento em data/config/player_movement.tres).

@export_group("Velocidade (m/s)")
@export_range(0.5, 10.0, 0.1) var walk_speed: float = 3.5
@export_range(1.0, 15.0, 0.1) var run_speed: float = 6.0

@export_group("Resposta (m/s²)")
@export_range(1.0, 100.0, 0.5) var acceleration: float = 20.0
@export_range(1.0, 100.0, 0.5) var deceleration: float = 25.0
## Fração da aceleração disponível no ar (0 = sem controle, 1 = igual ao chão).
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.3

@export_group("Giro e pulo")
## Velocidade com que o corpo gira para a direção do movimento (fator por segundo).
@export_range(1.0, 30.0, 0.5) var turn_speed: float = 12.0
@export_range(0.0, 10.0, 0.1) var jump_velocity: float = 4.5
