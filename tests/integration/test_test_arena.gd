extends "res://tests/framework/test_case.gd"

const ArenaScene := preload("res://scenes/world/test_arena.tscn")
const PlayerScene := preload("res://scenes/player/player.tscn")


func test_player_can_walk_up_gentle_ramp() -> void:
	var arena: Node3D = ArenaScene.instantiate()
	add_child(arena)
	var player: Player = PlayerScene.instantiate()
	arena.add_child(player)
	# Pé da rampa suave (15°) em x=-8, subindo para -Z.
	player.global_position = Vector3(-8, 0.05, -4.5)
	await wait_physics_frames(5)
	Input.action_press("move_forward")
	await wait_physics_frames(150)
	Input.action_release("move_forward")
	assert_true(player.global_position.y > 1.0, "subiu a rampa: y=%s" % player.global_position.y)
	arena.free()


func test_wall_blocks_player() -> void:
	var arena: Node3D = ArenaScene.instantiate()
	add_child(arena)
	var player: Player = PlayerScene.instantiate()
	arena.add_child(player)
	player.global_position = Vector3(9, 0.05, 0)
	player.camera_yaw = -PI / 2.0  # frente = +X, em direção à parede em x=12
	await wait_physics_frames(5)
	Input.action_press("move_forward")
	await wait_physics_frames(120)
	Input.action_release("move_forward")
	assert_true(player.global_position.x < 11.5, "parou na parede: x=%s" % player.global_position.x)
	arena.free()


func test_arena_has_spawn_and_light() -> void:
	var arena: Node3D = ArenaScene.instantiate()
	add_child(arena)
	assert_not_null(arena.get_node_or_null("%PlayerSpawn"))
	var sun: DirectionalLight3D = arena.get_node("Sun")
	assert_true(sun.directional_shadow_max_distance <= 35.0, "sombra curta (orçamento mobile)")
	arena.free()
