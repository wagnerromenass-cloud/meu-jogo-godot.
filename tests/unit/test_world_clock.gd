extends "res://tests/framework/test_case.gd"

const WorldClockScript := preload("res://autoload/world_clock.gd")

var _clock: Node
var _hours: Array[int] = []
var _order: PackedStringArray = []


func before_each() -> void:
	_clock = WorldClockScript.new()
	_clock.set_time(8.0, 1)
	_hours.clear()
	_order.clear()
	_clock.hour_changed.connect(
		func(h: int) -> void:
			_hours.append(h)
			_order.append("h%d" % h)
	)
	_clock.day_started.connect(func(d: int) -> void: _order.append("dawn%d" % d))
	_clock.night_started.connect(func(d: int) -> void: _order.append("dusk%d" % d))


func after_each() -> void:
	_clock.free()


## Segundos reais equivalentes a `hours` horas de jogo.
func _secs(hours: float) -> float:
	return hours * _clock.day_length_seconds / 24.0


func test_day_and_night_durations_match_gdd() -> void:
	var day_hours: float = _clock.dusk_hour - _clock.dawn_hour
	assert_almost_eq(_secs(day_hours), 14.0 * 60.0, 0.5, "14 min reais de dia")
	assert_almost_eq(_secs(24.0 - day_hours), 6.0 * 60.0, 0.5, "6 min reais de noite")


func test_small_advance_emits_nothing() -> void:
	_clock.advance(_secs(0.5))
	assert_almost_eq(_clock.time_of_day, 8.5)
	assert_true(_order.is_empty())


func test_hour_changed_on_each_hour() -> void:
	_clock.advance(_secs(3.25))
	assert_eq(_hours, [9, 10, 11] as Array[int])
	assert_almost_eq(_clock.time_of_day, 11.25, 0.0001)


func test_full_day_wraps_and_orders_events() -> void:
	_clock.set_time(21.0, 1)
	_clock.advance(_secs(9.0))  # 21:00 do dia 1 → 06:00 do dia 2
	assert_eq(_clock.day, 2)
	assert_almost_eq(_clock.time_of_day, 6.0, 0.0001)
	assert_eq(
		_order,
		PackedStringArray(
			["dusk1", "h22", "h23", "h0", "h1", "h2", "h3", "h4", "h5", "dawn2", "h6"]
		)
	)


func test_dawn_and_dusk_within_same_hour() -> void:
	_clock.set_time(21.5, 3)
	_clock.advance(_secs(0.4))  # atravessa 21,8 sem virar a hora
	assert_eq(_order, PackedStringArray(["dusk3"]))
	assert_true(_clock.is_night())


func test_is_night_boundaries() -> void:
	_clock.set_time(4.99)
	assert_true(_clock.is_night())
	_clock.set_time(5.0)
	assert_false(_clock.is_night())
	_clock.set_time(21.8)
	assert_true(_clock.is_night())


func test_process_only_runs_when_running() -> void:
	_clock._process(_secs(1.0))
	assert_almost_eq(_clock.time_of_day, 8.0)
	_clock.running = true
	_clock.time_scale = 2.0
	_clock._process(_secs(1.0))
	assert_almost_eq(_clock.time_of_day, 10.0, 0.0001)


func test_roundtrip() -> void:
	_clock.set_time(13.5, 4)
	var other: Node = WorldClockScript.new()
	other.from_dict(JSON.parse_string(JSON.stringify(_clock.to_dict())))
	assert_eq(other.day, 4)
	assert_almost_eq(other.time_of_day, 13.5)
	other.free()
