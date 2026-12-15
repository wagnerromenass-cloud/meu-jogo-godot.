extends "res://tests/framework/test_case.gd"

var _world: Node3D
var _run: BenchmarkRun
var _cam: Camera3D


func before_each() -> void:
	var script := GDScript.new()
	script.source_code = "extends Node3D\n"
	script.source_code += "func ground_height(_x: float, _z: float) -> float:\n\treturn 2.0\n"
	script.reload()
	_world = Node3D.new()
	_world.set_script(script)
	_world.add_to_group(BenchmarkRun.WORLD_GROUP)
	add_child(_world)
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.make_current()
	_run = BenchmarkRun.new()
	add_child(_run)


func after_each() -> void:
	_run.free()
	_cam.free()
	_world.free()


func test_path_follows_terrain_and_closes_the_loop() -> void:
	var curve := _run.build_path(_world)
	assert_eq(curve.point_count, BenchmarkRun.WAYPOINTS.size() + 1)
	assert_eq(curve.get_point_position(0), curve.get_point_position(curve.point_count - 1))
	assert_almost_eq(curve.get_point_position(0).y, 2.0 + _run.eye_height, 0.001)


func test_runs_for_duration_then_restores_camera_and_reports() -> void:
	_run.duration = 0.3
	_run.warmup = 0.0
	watch_signals(_run)
	assert_true(_run.start())
	assert_true(get_viewport().get_camera_3d() != _cam, "câmera do benchmark ativa")
	var guard := 0
	while _run.running and guard < 600:
		await wait_frames(1)
		guard += 1
	assert_false(_run.running, "terminou")
	assert_signal_emitted(_run, "finished", 1)
	assert_true(_run.stats.frame_count > 0)
	assert_eq(get_viewport().get_camera_3d(), _cam, "câmera original de volta")


func test_without_world_does_not_start() -> void:
	_world.remove_from_group(BenchmarkRun.WORLD_GROUP)
	assert_false(_run.start())
	assert_false(_run.running)


func test_summary_has_key_numbers() -> void:
	var s := FrameStats.new()
	for i in 120:
		s.add_frame(16.0, 90, 400000)
	var text := BenchmarkRun.summarize(s, 60.0)
	assert_true("FPS médio 62.5" in text, text)
	assert_true("1% low" in text)
	assert_true("Draw calls média 90" in text)
