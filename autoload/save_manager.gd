extends Node
## Autoload "SaveManager": salva/carrega a partida em JSON versionado em user://.
## Núcleo da Fase 0 (salvar, carregar, validar, migrar, salvar ao pausar o app).
## Salvamento automático periódico e UI chegam na Fase 8.

const SAVE_VERSION := 1

## Caminho do save; testes usam outro.
var save_path: String = "user://savegame.json"
## Fontes de estado. Por padrão, os autoloads; testes injetam instâncias isoladas.
var game_state: Node
var world_clock: Node


func _ready() -> void:
	if game_state == null:
		game_state = get_node_or_null("/root/GameState")
	if world_clock == null:
		world_clock = get_node_or_null("/root/WorldClock")


func _notification(what: int) -> void:
	# Android pode encerrar o app em segundo plano: salvar ao pausar/perder foco.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if game_state != null and game_state.in_game:
			save_game()


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(save_path)


func build_save_data() -> Dictionary:
	var data: Dictionary = game_state.to_dict()
	data.merge(world_clock.to_dict(), true)
	data["save_version"] = SAVE_VERSION
	return data


## Grava de forma atômica (arquivo temporário + renomear) para não corromper o save
## se o app for morto no meio da escrita.
func save_game() -> Error:
	var tmp_path := save_path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		var open_err := FileAccess.get_open_error()
		push_error("Falha ao abrir %s: %s" % [tmp_path, error_string(open_err)])
		return open_err
	file.store_string(JSON.stringify(build_save_data(), "\t"))
	file.close()
	var err := DirAccess.rename_absolute(tmp_path, save_path)
	if err != OK:
		push_error("Falha ao gravar %s: %s" % [save_path, error_string(err)])
		return err
	EventBus.game_saved.emit()
	return OK


## Lê o save e aplica ao estado. Em caso de arquivo ausente, corrompido ou de versão futura,
## retorna erro e NÃO altera o estado atual.
func load_game() -> Error:
	if not has_save():
		return ERR_FILE_NOT_FOUND
	var text := FileAccess.get_file_as_string(save_path)
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return ERR_FILE_CORRUPT
	var data: Dictionary = json.data
	var version := int(data.get("save_version", 0))
	if version < 1 or version > SAVE_VERSION:
		return ERR_INVALID_DATA
	data = _migrate(data, version)
	game_state.from_dict(data)
	world_clock.from_dict(data)
	EventBus.game_loaded.emit()
	return OK


## Converte saves antigos para o formato atual, um passo de versão por vez.
## Exemplo futuro: if from_version < 2: data = _migrate_v1_to_v2(data)
func _migrate(data: Dictionary, _from_version: int) -> Dictionary:
	data["save_version"] = SAVE_VERSION
	return data
