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
	_anim = _player.get_node("AnimationPlayer")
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
	for anim_name in _anim.get_animation_list():
		var animation := _anim.get_animation(anim_name)
		for t in animation.get_track_count():
			var path := animation.track_get_path(t)
			var node := _player.get_node_or_null(NodePath(path.get_concatenated_names()))
			assert_not_null(node, "%s: trilha %s" % [anim_name, path])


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


func test_walk_bobs_the_visual_node() -> void:
	var visual: Node3D = _player.get_node("BodyPivot/Visual")
	Input.action_press("move_forward")
	var max_y := 0.0
	for i in 60:
		await wait_frames(1)
		max_y = maxf(max_y, visual.position.y)
	assert_true(max_y > 0.02, "corpo sobe e desce ao andar: %s" % max_y)
	assert_almost_eq(_player.get_node("BodyPivot/Visual/Face").position.z, -0.3, 0.001)


func test_playback_speed_follows_real_speed() -> void:
	var s := PlayerAnimator.playback_speed
	assert_eq(s.call(PlayerMotor.State.IDLE, 0.0, CONFIG), 1.0)
	assert_eq(s.call(PlayerMotor.State.AIR, 5.0, CONFIG), 1.0)
	assert_almost_eq(s.call(PlayerMotor.State.WALK, CONFIG.walk_speed, CONFIG), 1.0)
	assert_almost_eq(s.call(PlayerMotor.State.WALK, CONFIG.walk_speed * 0.8, CONFIG), 0.8)
	assert_almost_eq(s.call(PlayerMotor.State.WALK, 0.2, CONFIG), PlayerAnimator.MIN_PLAYBACK_SPEED)
	assert_almost_eq(s.call(PlayerMotor.State.RUN, 99.0, CONFIG), PlayerAnimator.MAX_PLAYBACK_SPEED)
