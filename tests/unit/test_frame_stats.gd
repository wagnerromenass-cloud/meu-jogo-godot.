extends "res://tests/framework/test_case.gd"


func test_average_and_worst_frame() -> void:
	var s := FrameStats.new()
	for i in 99:
		s.add_frame(16.0, 80, 300000)
	s.add_frame(50.0, 120, 500000)
	assert_eq(s.frame_count, 100)
	assert_almost_eq(s.average_ms(), (99 * 16.0 + 50.0) / 100.0, 0.001)
	assert_almost_eq(s.worst_ms, 50.0, 0.001)
	assert_eq(s.max_draw_calls, 120)
	assert_eq(s.max_primitives, 500000)
	assert_almost_eq(s.average_draw_calls(), 80.4, 0.001)


func test_low_1pct_uses_the_worst_frames() -> void:
	var s := FrameStats.new()
	for i in 198:
		s.add_frame(10.0)
	s.add_frame(40.0)
	s.add_frame(20.0)
	# 1% de 200 = 2 frames: (40 + 20) / 2 = 30 ms → 33,3 FPS
	assert_almost_eq(s.low_1pct_fps(), 1000.0 / 30.0, 0.01)
	assert_almost_eq(FrameStats.new().low_1pct_fps(), 0.0, 0.001)


func test_buckets_measure_thermal_drop() -> void:
	var s := FrameStats.new()
	s.bucket_seconds = 1.0
	for i in 60:
		s.add_frame(1000.0 / 60.0)  # 1 s a 60 FPS
	for i in 50:
		s.add_frame(20.0)  # 1 s a 50 FPS
	for i in 45:
		s.add_frame(1000.0 / 45.0)  # 1 s a 45 FPS
	var fps := s.bucket_fps()
	assert_eq(fps.size(), 3)
	assert_almost_eq(fps[0], 60.0, 0.5)
	assert_almost_eq(fps[2], 45.0, 0.5)
	assert_almost_eq(s.thermal_drop(), 0.25, 0.01)


func test_incomplete_last_bucket_is_ignored_for_drop() -> void:
	var s := FrameStats.new()
	s.bucket_seconds = 1.0
	for i in 60:
		s.add_frame(1000.0 / 60.0)
	for i in 3:
		s.add_frame(100.0)  # bloco incompleto (0,3 s) e lento
	assert_almost_eq(s.thermal_drop(), 0.0, 0.001, "um só bloco completo")
