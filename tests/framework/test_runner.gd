extends SceneTree
## Executor de testes headless.
## Uso: godot --headless --path . -s res://tests/framework/test_runner.gd -- [filtro]
## Descobre tests/unit/**/test_*.gd e tests/integration/**/test_*.gd, executa métodos test_*
## e encerra com código 0 (tudo aprovado) ou 1 (falhas/erros).

const TEST_DIRS: PackedStringArray = ["res://tests/unit", "res://tests/integration"]
const BASE_SCRIPT_PATH := "res://tests/framework/test_case.gd"

var _passed: int = 0
var _failed: int = 0
var _errors: int = 0


func _initialize() -> void:
	# Adia para que a árvore esteja pronta (autoloads carregados, process_frame disponível).
	_run.call_deferred()


func _run() -> void:
	var filter := ""
	var user_args := OS.get_cmdline_user_args()
	if user_args.size() > 0:
		filter = user_args[0]

	var files: PackedStringArray = PackedStringArray()
	for dir in TEST_DIRS:
		_collect_tests(dir, files)
	files.sort()

	if not filter.is_empty():
		var filtered := PackedStringArray()
		for f in files:
			if f.contains(filter):
				filtered.append(f)
		files = filtered

	print(
		(
			"== Testes: %d arquivo(s)%s =="
			% [files.size(), "" if filter.is_empty() else " (filtro: %s)" % filter]
		)
	)
	var started := Time.get_ticks_msec()
	for path in files:
		await _run_file(path)

	var elapsed := (Time.get_ticks_msec() - started) / 1000.0
	print("")
	print(
		(
			"== Resultado: %d aprovado(s), %d falho(s), %d erro(s) em %.2fs =="
			% [_passed, _failed, _errors, elapsed]
		)
	)
	if files.is_empty():
		print("(nenhum arquivo de teste encontrado)")
	quit(0 if (_failed == 0 and _errors == 0) else 1)


func _collect_tests(dir_path: String, out: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_collect_tests(dir_path.path_join(sub), out)
	for file in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd"):
			out.append(dir_path.path_join(file))


func _run_file(path: String) -> void:
	print("\n%s" % path)
	var script := load(path) as GDScript
	if script == null or not script.can_instantiate():
		_errors += 1
		print("  ERRO  não foi possível carregar/compilar o script")
		return

	var instance: Object = script.new()
	if not instance is Node or not instance.has_method("_begin_test"):
		_errors += 1
		print('  ERRO  o teste deve estender "%s"' % BASE_SCRIPT_PATH)
		if instance is Node:
			(instance as Node).free()
		return

	var test_case := instance as Node
	test_case.name = path.get_file().get_basename()
	root.add_child(test_case)

	var methods: PackedStringArray = PackedStringArray()
	for m: Dictionary in script.get_script_method_list():
		var method_name: String = m["name"]
		if method_name.begins_with("test_") and not method_name in methods:
			methods.append(method_name)

	if test_case.has_method("before_all"):
		await test_case.call("before_all")

	for method_name in methods:
		test_case.call("_begin_test", method_name)
		if test_case.has_method("before_each"):
			await test_case.call("before_each")
		await test_case.call(method_name)
		if test_case.has_method("after_each"):
			await test_case.call("after_each")
		test_case.call("_end_test")

		var failures: PackedStringArray = test_case.call("_get_failures")
		if failures.is_empty():
			_passed += 1
			print("  ok    %s" % method_name)
		else:
			_failed += 1
			print("  FALHA %s" % method_name)
			for f in failures:
				print("        - %s" % f)

	if test_case.has_method("after_all"):
		await test_case.call("after_all")

	# Libera filhos criados pelos testes junto com o caso de teste.
	test_case.queue_free()
	await process_frame
