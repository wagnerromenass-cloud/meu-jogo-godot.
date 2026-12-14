extends Node
## Classe base para testes. Estenda com:
##     extends "res://tests/framework/test_case.gd"
## e declare métodos `test_*`. Ganchos opcionais: before_all, before_each, after_each, after_all.

var _failures: PackedStringArray = PackedStringArray()
var _current_test: String = ""
var _signal_log: Dictionary = {}  # "id:signal" -> Array de argumentos de cada emissão
## Conexões criadas por watch_signals(), desfeitas ao fim de cada teste.
var _watched: Array[Dictionary] = []

# --- Uso interno do runner -------------------------------------------------


func _begin_test(test_name: String) -> void:
	_current_test = test_name
	_failures.clear()
	_signal_log.clear()


func _end_test() -> void:
	for c: Dictionary in _watched:
		# O objeto observado pode ter sido liberado pelo teste: checar antes de atribuir.
		if not is_instance_valid(c["object"]):
			continue
		var obj: Object = c["object"]
		if obj.is_connected(c["signal"], c["callable"]):
			obj.disconnect(c["signal"], c["callable"])
	_watched.clear()


func _get_failures() -> PackedStringArray:
	return _failures


# --- Utilitários -----------------------------------------------------------


## Espera N frames de processo (útil para testes de cena).
func wait_frames(count: int = 1) -> void:
	for i in count:
		await get_tree().process_frame


## Espera N frames de física.
func wait_physics_frames(count: int = 1) -> void:
	for i in count:
		await get_tree().physics_frame


## Passa a registrar emissões de todos os sinais de `obj`.
func watch_signals(obj: Object) -> void:
	for info: Dictionary in obj.get_signal_list():
		var sig_name: String = info["name"]
		var key := _signal_key(obj, sig_name)
		if _signal_log.has(key):
			continue  # já observado neste teste
		_signal_log[key] = []
		var arg_count: int = (info["args"] as Array).size()
		var recorder: Callable = (
			_record_signal.bind(key) if arg_count == 0 else _make_recorder(key, arg_count)
		)
		obj.connect(sig_name, recorder)
		_watched.append({"object": obj, "signal": sig_name, "callable": recorder})


func get_signal_emit_count(obj: Object, sig_name: String) -> int:
	var key := _signal_key(obj, sig_name)
	return (_signal_log.get(key, []) as Array).size()


func get_signal_args(obj: Object, sig_name: String, emission_index: int = -1) -> Array:
	var emissions: Array = _signal_log.get(_signal_key(obj, sig_name), [])
	if emissions.is_empty():
		return []
	return emissions[emission_index]


# --- Asserções -------------------------------------------------------------


func fail(message: String) -> void:
	_failures.append(message)


func assert_true(value: bool, message: String = "") -> void:
	if not value:
		fail(_msg("esperado true, obtido false", message))


func assert_false(value: bool, message: String = "") -> void:
	if value:
		fail(_msg("esperado false, obtido true", message))


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if not _equals(actual, expected):
		fail(_msg("esperado %s, obtido %s" % [var_to_str(expected), var_to_str(actual)], message))


func assert_ne(actual: Variant, not_expected: Variant, message: String = "") -> void:
	if _equals(actual, not_expected):
		fail(_msg("valor não deveria ser %s" % var_to_str(not_expected), message))


func assert_almost_eq(
	actual: float, expected: float, tolerance: float = 0.0001, message: String = ""
) -> void:
	if absf(actual - expected) > tolerance:
		fail(_msg("esperado %s ± %s, obtido %s" % [expected, tolerance, actual], message))


func assert_null(value: Variant, message: String = "") -> void:
	if value != null:
		fail(_msg("esperado null, obtido %s" % var_to_str(value), message))


func assert_not_null(value: Variant, message: String = "") -> void:
	if value == null:
		fail(_msg("valor inesperadamente null", message))


func assert_has(container: Variant, item: Variant, message: String = "") -> void:
	var found := false
	if container is Dictionary:
		found = (container as Dictionary).has(item)
	elif container is String:
		found = (container as String).contains(str(item))
	elif typeof(container) >= TYPE_ARRAY:
		found = item in container
	if not found:
		fail(_msg("%s não contém %s" % [var_to_str(container), var_to_str(item)], message))


func assert_signal_emitted(
	obj: Object, sig_name: String, times: int = -1, message: String = ""
) -> void:
	var key := _signal_key(obj, sig_name)
	if not _signal_log.has(key):
		fail(_msg("chame watch_signals() antes de verificar '%s'" % sig_name, message))
		return
	var count := get_signal_emit_count(obj, sig_name)
	if times < 0 and count == 0:
		fail(_msg("sinal '%s' não foi emitido" % sig_name, message))
	elif times >= 0 and count != times:
		fail(_msg("sinal '%s' emitido %d vez(es), esperado %d" % [sig_name, count, times], message))


func assert_signal_not_emitted(obj: Object, sig_name: String, message: String = "") -> void:
	assert_signal_emitted(obj, sig_name, 0, message)


# --- Privados --------------------------------------------------------------


func _msg(detail: String, message: String) -> String:
	return detail if message.is_empty() else "%s — %s" % [message, detail]


func _equals(a: Variant, b: Variant) -> bool:
	# Permite comparar int com float (ex.: 5 == 5.0) sem falso negativo.
	if typeof(a) in [TYPE_INT, TYPE_FLOAT] and typeof(b) in [TYPE_INT, TYPE_FLOAT]:
		return is_equal_approx(float(a), float(b))
	if typeof(a) != typeof(b):
		return false
	return a == b


func _signal_key(obj: Object, sig_name: String) -> String:
	return "%d:%s" % [obj.get_instance_id(), sig_name]


func _record_signal(key: String) -> void:
	_append_emission(key, [])


func _append_emission(key: String, args: Array) -> void:
	if _signal_log.has(key):
		(_signal_log[key] as Array).append(args)


func _make_recorder(key: String, arg_count: int) -> Callable:
	# Sinais com 1–4 argumentos (suficiente para o projeto; amplie se necessário).
	match arg_count:
		1:
			return func(a: Variant) -> void: _append_emission(key, [a])
		2:
			return func(a: Variant, b: Variant) -> void: _append_emission(key, [a, b])
		3:
			return func(a: Variant, b: Variant, c: Variant) -> void:
				_append_emission(key, [a, b, c])
		_:
			return func(a: Variant, b: Variant, c: Variant, d: Variant) -> void:
				_append_emission(key, [a, b, c, d])
