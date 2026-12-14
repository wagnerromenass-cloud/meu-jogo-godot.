extends "res://tests/framework/test_case.gd"
## Garante que o próprio framework de testes funciona. Não é teste de jogo.

signal pinged(value: int)

var _frames_seen: int = 0


func test_basic_assertions() -> void:
	assert_true(true)
	assert_false(false)
	assert_eq(2 + 2, 4)
	assert_eq(5, 5.0, "int e float equivalentes")
	assert_ne("a", "b")
	assert_almost_eq(0.1 + 0.2, 0.3, 0.00001)
	assert_null(null)
	assert_not_null(self)
	assert_has([1, 2, 3], 2)
	assert_has({"k": 1}, "k")


func test_failure_is_recorded() -> void:
	assert_eq(1, 2)
	var recorded := _get_failures().size()
	_failures.clear()  # limpa a falha proposital para este teste passar
	assert_eq(recorded, 1, "uma asserção falha deve ser registrada")


func test_signal_watch() -> void:
	watch_signals(self)
	pinged.emit(7)
	assert_signal_emitted(self, "pinged", 1)
	assert_eq(get_signal_args(self, "pinged"), [7])


func test_watched_object_can_be_freed_by_the_test() -> void:
	# Regressão: _end_test não pode falhar se o objeto observado já foi liberado.
	var node := Node.new()
	add_child(node)
	watch_signals(node)
	node.free()
	_end_test()
	assert_true(_watched.is_empty())


func test_await_frames() -> void:
	_frames_seen = 0
	var counter := func() -> void: _frames_seen += 1
	get_tree().process_frame.connect(counter)
	await wait_frames(2)
	get_tree().process_frame.disconnect(counter)
	assert_true(_frames_seen >= 2, "deveria esperar ao menos 2 frames (viu %d)" % _frames_seen)
