extends SceneTree
## Valida o projeto inteiro em modo headless:
##  - todo .gd compila (sem erro de parse) e pode ser instanciado;
##  - toda .tscn carrega, instancia, entra na árvore por 1 frame e é liberada.
## Uso: godot --headless --path . -s res://tools/validate_project.gd
## Código de saída 0 = OK, 1 = problemas encontrados.

const SKIP_DIRS: PackedStringArray = [".godot", ".git", ".import", "android", "build", "addons"]

var _problems: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scripts := PackedStringArray()
	var scenes := PackedStringArray()
	_walk("res://", scripts, scenes)

	for path in scripts:
		var script := load(path) as Script
		if script == null:
			_problems.append("script não carrega: %s" % path)
		elif not script.can_instantiate() and not _is_abstract(script):
			_problems.append("script com erro (não instancia): %s" % path)

	for path in scenes:
		var packed := load(path) as PackedScene
		if packed == null:
			_problems.append("cena não carrega: %s" % path)
			continue
		if not packed.can_instantiate():
			_problems.append("cena não instancia: %s" % path)
			continue
		var node := packed.instantiate()
		if node == null:
			_problems.append("instantiate() retornou null: %s" % path)
			continue
		root.add_child(node)
		await process_frame
		node.queue_free()
		await process_frame

	print("== Validação: %d script(s), %d cena(s) ==" % [scripts.size(), scenes.size()])
	for p in _problems:
		print("  PROBLEMA  %s" % p)
	if _problems.is_empty():
		print("  nenhum problema encontrado")
	quit(0 if _problems.is_empty() else 1)


func _walk(dir_path: String, scripts: PackedStringArray, scenes: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		_problems.append("não foi possível abrir %s" % dir_path)
		return
	for sub in dir.get_directories():
		if sub in SKIP_DIRS or sub.begins_with("."):
			continue
		_walk(dir_path.path_join(sub), scripts, scenes)
	for file in dir.get_files():
		var full := dir_path.path_join(file)
		match file.get_extension():
			"gd":
				scripts.append(full)
			"tscn":
				scenes.append(full)


func _is_abstract(script: Script) -> bool:
	# Scripts marcados com @abstract (Godot 4.5+) não instanciam por definição.
	return script.has_method("is_abstract") and script.call("is_abstract")
