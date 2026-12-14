extends Node
## Autoload "Settings": preset de qualidade e preferências do jogador.
## Persiste em user://settings.cfg. Aplica ao viewport: FPS máximo, escala 3D e MSAA.
## Sombras, distância de visão e densidade de vegetação são lidas por mundo/luz (fases 2 e 5).

signal quality_changed(preset: QualityPreset)
signal camera_sensitivity_changed(value: float)

const DEFAULT_QUALITY: StringName = &"medium"
const PRESETS: Dictionary = {
	&"economy": preload("res://data/config/quality_economy.tres"),
	&"low": preload("res://data/config/quality_low.tres"),
	&"medium": preload("res://data/config/quality_medium.tres"),
	&"high": preload("res://data/config/quality_high.tres"),
}
const MIN_SENSITIVITY := 0.2
const MAX_SENSITIVITY := 3.0

## Caminho do arquivo; testes usam outro para não tocar nas preferências reais.
var settings_path: String = "user://settings.cfg"
var quality_id: StringName = DEFAULT_QUALITY
var camera_sensitivity: float = 1.0


func _ready() -> void:
	load_settings()
	apply_quality()


## Troca o preset de qualidade. Retorna false se o id não existir.
## `persist = false` não grava a preferência (ferramentas de captura e testes).
func set_quality(id: StringName, persist: bool = true) -> bool:
	if not PRESETS.has(id):
		return false
	quality_id = id
	apply_quality()
	if persist:
		save_settings()
	quality_changed.emit(get_preset())
	return true


func get_preset() -> QualityPreset:
	return PRESETS[quality_id]


func get_quality_ids() -> Array[StringName]:
	var ids: Array[StringName] = [&"economy", &"low", &"medium", &"high"]
	return ids


func set_camera_sensitivity(value: float) -> void:
	camera_sensitivity = clampf(value, MIN_SENSITIVITY, MAX_SENSITIVITY)
	save_settings()
	camera_sensitivity_changed.emit(camera_sensitivity)


## Aplica ao motor os parâmetros do preset atual.
func apply_quality() -> void:
	var preset := get_preset()
	Engine.max_fps = preset.max_fps
	var viewport := get_viewport()
	if viewport != null:
		viewport.scaling_3d_scale = preset.scaling_3d_scale
		viewport.msaa_3d = preset.msaa_3d


func save_settings() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "quality", String(quality_id))
	cfg.set_value("controls", "camera_sensitivity", camera_sensitivity)
	var err := cfg.save(settings_path)
	if err != OK:
		push_warning("Não foi possível salvar %s: %s" % [settings_path, error_string(err)])
	return err


## Carrega preferências; valores ausentes ou inválidos voltam ao padrão.
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return
	var saved_quality := StringName(str(cfg.get_value("graphics", "quality", DEFAULT_QUALITY)))
	quality_id = saved_quality if PRESETS.has(saved_quality) else DEFAULT_QUALITY
	var sens: Variant = cfg.get_value("controls", "camera_sensitivity", 1.0)
	if typeof(sens) in [TYPE_FLOAT, TYPE_INT]:
		camera_sensitivity = clampf(float(sens), MIN_SENSITIVITY, MAX_SENSITIVITY)
