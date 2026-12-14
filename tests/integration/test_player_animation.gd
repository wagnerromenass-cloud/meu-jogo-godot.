extends "res://tests/framework/test_case.gd"

const PlayerScene := preload("res://scenes/player/player.tscn")
const CONFIG := preload("res://data/config/player_movement.tres")

var _floor: StaticBody3D
var _player: Player
var _animator: PlayerAnimator
var _anim: AnimationPlayer


func before_each() -> void:
	_floor = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	_floor.add_child(shape)
	_floor.position.y = -0.5
	add_child(_floor)
	_player = PlayerScene.instantiate()
	add_child(_player)
	_player.global_position = Vector3(0, 0.05, 0)
	_animator = _player.get_node("PlayerAnimator")
	_anim = _animator.animation_player
	await wait_physics_frames(10)


func after_each() -> void:
	for a in ["move_forward", "sprint", "jump"]:
		Input.action_release(a)
	_player.free()
	_floor.free()


func test_all_state_animations_exist() -> void:
	for state: PlayerMotor.State in PlayerAnimator.ANIMATIONS:
		var anim_name: StringName = PlayerAnimator.ANIMATIONS[state]
		assert_true(_anim.has_animation(anim_name), "animação %s" % anim_name)
	for looped in [&"idle", &"walk", &"run"]:
		assert_eq(
			_anim.get_animation(looped).loop_mode, Animation.LOOP_LINEAR, "%s em loop" % looped
		)


func test_animation_tracks_point_to_existing_nodes() -> void:
	var root := _anim.get_node(_anim.root_node)
	for anim_name: StringName in PlayerAnimator.ANIMATIONS.values():
		var animation := _anim.get_animation(anim_name)
		for t in animation.get_track_count():
			var path := animation.track_get_path(t)
			var node := root.get_node_or_null(NodePath(path.get_concatenated_names()))
			assert_not_null(node, "%s: trilha %s" % [anim_name, path])
			var bone := path.get_concatenated_subnames()
			if node is Skeleton3D and bone != "":
				assert_true((node as Skeleton3D).find_bone(bone) >= 0, "osso %s" % bone)


func test_idle_at_start() -> void:
	assert_eq(_animator.get_current_animation(), &"idle")


func test_walk_run_and_back_to_idle() -> void:
	Input.action_press("move_forward")
	await wait_physics_frames(30)
	assert_eq(_animator.get_current_animation(), &"walk")
	Input.action_press("sprint")
	await wait_physics_frames(40)
	assert_eq(_animator.get_current_animation(), &"run")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await wait_physics_frames(40)
	assert_eq(_animator.get_current_animation(), &"idle")


func test_air_animation_when_jumping() -> void:
	Input.action_press("jump")
	await wait_physics_frames(2)
	Input.action_release("jump")
	await wait_physics_frames(8)
	assert_eq(_animator.get_current_animation(), &"air")


func test_walk_moves_the_legs() -> void:
	var model: SurvivorModel = _player.get_node("BodyPivot/Visual/SurvivorModel")
	var thigh := model.skeleton.find_bone("DEF-thigh.L")
	Input.action_press("move_forward")
	await wait_physics_frames(10)
	var first := model.skeleton.get_bone_pose_rotation(thigh)
	var swing := 0.0
	for i in 60:
		await wait_physics_frames(1)
		swing = maxf(swing, first.angle_to(model.skeleton.get_bone_pose_rotation(thigh)))
	assert_true(swing > deg_to_rad(15.0), "coxa balança ao andar: %.1f°" % rad_to_deg(swing))


func test_model_faces_player_forward() -> void:
	var model: SurvivorModel = _player.get_node("BodyPivot/Visual/SurvivorModel")
	# O pacote olha para +Z; o jogo usa -Z como frente.
	assert_almost_eq(model.rig.basis.z.z, -1.0, 0.001)


func test_playback_speed_follows_real_speed() -> void:
	var s := PlayerAnimator.playback_speed
	assert_eq(s.call(PlayerMotor.State.IDLE, 0.0, CONFIG), 1.0)
	assert_eq(s.call(PlayerMotor.State.AIR, 5.0, CONFIG), 1.0)
	assert_almost_eq(s.call(PlayerMotor.State.WALK, CONFIG.walk_speed, CONFIG), 1.0)
	assert_almost_eq(s.call(PlayerMotor.State.WALK, CONFIG.walk_speed * 0.8, CONFIG), 0.8)
	assert_almost_eq(s.call(PlayerMotor.State.WALK, 0.2, CONFIG), PlayerAnimator.MIN_PLAYBACK_SPEED)
	assert_almost_eq(s.call(PlayerMotor.State.RUN, 99.0, CONFIG), PlayerAnimator.MAX_PLAYBACK_SPEED)
