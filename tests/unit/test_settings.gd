extends "res://tests/framework/test_case.gd"

const SettingsScript := preload("res://autoload/settings.gd")
const TEST_PATH := "user://test_settings.cfg"

var _settings: Node
var _original_max_fps: int


func before_each() -> void:
	_original_max_fps = Engine.max_fps
	DirAccess.remove_absolute(TEST_PATH)
	_settings = SettingsScript.new()
	_settings.settings_path = TEST_PATH
	add_child(_settings)


func after_each() -> void:
	_settings.free()
	DirAccess.remove_absolute(TEST_PATH)
	Engine.max_fps = _original_max_fps
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED


func test_default_is_medium_and_applied() -> void:
	assert_eq(_settings.quality_id, &"medium")
	assert_eq(Engine.max_fps, 60)
	assert_almost_eq(get_viewport().scaling_3d_scale, 0.75)


func test_all_presets_are_valid() -> void:
	for id: StringName in _settings.get_quality_ids():
		var preset: QualityPreset = _settings.PRESETS[id]
		assert_eq(preset.id, id, "id do .tres deve bater com a chave")
		assert_true(preset.max_fps >= 30, "%s: FPS mínimo 30" % id)
		assert_true(preset.scaling_3d_scale >= 0.5 and preset.scaling_3d_scale <= 1.0)


func test_economy_caps_at_30_fps() -> void:
	assert_true(_settings.set_quality(&"economy"))
	assert_eq(Engine.max_fps, 30)
	assert_false(_settings.get_preset().shadows_enabled)


func test_set_quality_emits_and_persists() -> void:
	watch_signals(_settings)
	assert_true(_settings.set_quality(&"high"))
	assert_signal_emitted(_settings, "quality_changed", 1)
	assert_almost_eq(get_viewport().scaling_3d_scale, 0.9)
	var reloaded: Node = SettingsScript.new()
	reloaded.settings_path = TEST_PATH
	reloaded.load_settings()
	assert_eq(reloaded.quality_id, &"high")
	reloaded.free()


func test_unknown_quality_is_rejected() -> void:
	assert_false(_settings.set_quality(&"ultra"))
	assert_eq(_settings.quality_id, &"medium")


func test_sensitivity_is_clamped_and_persisted() -> void:
	_settings.set_camera_sensitivity(10.0)
	assert_almost_eq(_settings.camera_sensitivity, 3.0)
	var reloaded: Node = SettingsScript.new()
	reloaded.settings_path = TEST_PATH
	reloaded.load_settings()
	assert_almost_eq(reloaded.camera_sensitivity, 3.0)
	reloaded.free()


func test_corrupted_file_falls_back_to_defaults() -> void:
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string('[graphics]\nquality="inexistente"\n[controls]\ncamera_sensitivity="abc"\n')
	f.close()
	var reloaded: Node = SettingsScript.new()
	reloaded.settings_path = TEST_PATH
	reloaded.load_settings()
	assert_eq(reloaded.quality_id, &"medium")
	assert_almost_eq(reloaded.camera_sensitivity, 1.0)
	reloaded.free()


func test_presets_scale_up_from_economy_to_high() -> void:
	var order: Array[StringName] = [&"economy", &"low", &"medium", &"high"]
	for i in range(1, order.size()):
		var lower: QualityPreset = _settings.PRESETS[order[i - 1]]
		var higher: QualityPreset = _settings.PRESETS[order[i]]
		var pair := "%s → %s" % [order[i - 1], order[i]]
		assert_true(higher.view_distance >= lower.view_distance, "distância %s" % pair)
		assert_true(higher.detail_distance >= lower.detail_distance, "detalhe %s" % pair)
		assert_true(higher.detail_density >= lower.detail_density, "densidade %s" % pair)
		assert_true(higher.water_quality >= lower.water_quality, "água %s" % pair)
		assert_true(higher.scaling_3d_scale >= lower.scaling_3d_scale, "escala %s" % pair)


func test_medium_is_the_reference_for_poco_f6() -> void:
	var medium: QualityPreset = _settings.PRESETS[&"medium"]
	assert_eq(medium.max_fps, 60)
	assert_true(medium.shadows_enabled)
	assert_almost_eq(medium.shadow_distance, 35.0, 0.01)
	assert_almost_eq(medium.scaling_3d_scale, 0.75, 0.001)


func test_set_quality_without_persist_keeps_file() -> void:
	assert_true(_settings.set_quality(&"low"))
	assert_true(_settings.set_quality(&"high", false))
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(_settings.settings_path), OK)
	assert_eq(cfg.get_value("graphics", "quality"), "low", "arquivo não muda")
	assert_eq(_settings.quality_id, &"high", "mas o preset em uso muda")
