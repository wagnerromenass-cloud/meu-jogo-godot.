class_name Game
extends Node3D
## Partida: liga mundo, jogador, câmera e controles de toque.
## Fase 1: mundo = arena de teste (o mundo aberto entra na Fase 2).

@onready var world: Node3D = $World
@onready var player: Player = $Player
@onready var player_camera: PlayerCamera = $PlayerCamera
@onready var touch_controls: TouchControls = $TouchControls


func _ready() -> void:
	var spawn := world.get_node_or_null("%PlayerSpawn") as Node3D
	if spawn != null:
		player.global_position = spawn.global_position
	player_camera.follow(player)
	touch_controls.look_dragged.connect(player_camera.add_look_input)
