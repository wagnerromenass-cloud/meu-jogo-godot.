extends CanvasLayer
## Overlay de desempenho: FPS, tempo de frame, draw calls, primitivas, nós e memória.
## Visível por padrão em builds de depuração.
## Alternar: F3 (ação "toggle_debug") ou toque com 3 dedos.
## O botão "Qualidade" alterna os presets (Economia → Baixo → Médio → Alto) para testes no aparelho
## enquanto o menu de opções (Fase 8) não existe.
## Os botões "Benchmark" percorrem um caminho fixo (BenchmarkRun) por 60 s ou 10 min e mostram o
## resumo (FPS médio, 1% low, draw calls, queda por aquecimento); ele também é salvo em
## user://benchmark/ para o relatório de medição no aparelho.
## Atualiza a cada `update_interval` s (não por frame) para custo desprezível.

const TOGGLE_TOUCH_COUNT := 3
const MB := 1048576.0
const SHORT_RUN := 60.0
const LONG_RUN := 600.0
const RESULTS_DIR := "user://benchmark/"

@export var update_interval: float = 0.5

var _touches: Dictionary = {}
var _run: BenchmarkRun

@onready var _panel: PanelContainer = %Panel
@onready var _label: Label = %StatsLabel
@onready var _timer: Timer = %RefreshTimer
@onready var _quality_button: Button = %QualityButton
@onready var _short_button: Button = %BenchShortButton
@onready var _long_button: Button = %BenchLongButton
@onready var _result_label: Label = %ResultLabel


func _ready() -> void:
	visible = OS.is_debug_build()
	_timer.wait_time = update_interval
	_timer.timeout.connect(refresh)
	_quality_button.pressed.connect(cycle_quality)
	_short_button.pressed.connect(start_benchmark.bind(SHORT_RUN))
	_long_button.pressed.connect(start_benchmark.bind(LONG_RUN))
	get_viewport().size_changed.connect(_fit_to_safe_area)
	_fit_to_safe_area()
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		toggle()
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_touches[touch.index] = true
			if _touches.size() == TOGGLE_TOUCH_COUNT:
				toggle()
		else:
			_touches.erase(touch.index)


func toggle() -> void:
	visible = not visible
	if visible:
		refresh()


## Passa para o próximo preset de qualidade (volta ao primeiro depois do último) e o salva.
func cycle_quality() -> void:
	var ids := Settings.get_quality_ids()
	var next := (ids.find(Settings.quality_id) + 1) % ids.size()
	Settings.set_quality(ids[next])
	refresh()


## Inicia o benchmark de `seconds` segundos no mundo atual (ignorado se já houver um rodando).
func start_benchmark(seconds: float) -> void:
	if _run != null:
		return
	_run = BenchmarkRun.new()
	_run.duration = seconds
	get_tree().current_scene.add_child(_run)
	if not _run.start():
		_result_label.text = "Benchmark indisponível nesta cena."
		_run.queue_free()
		_run = null
		return
	_run.finished.connect(_on_benchmark_finished)
	_set_buttons_enabled(false)
	_result_label.text = "Medindo %.0f s… não toque na tela." % seconds


func is_benchmark_running() -> bool:
	return _run != null


## Lê os monitores do motor e atualiza o texto.
func refresh() -> void:
	if not visible:
		return
	var fps := Performance.get_monitor(Performance.TIME_FPS)
	var frame_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var draw_calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var primitives := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var mem := Performance.get_monitor(Performance.MEMORY_STATIC) / MB
	var vram := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / MB
	_label.text = (
		(
			"FPS %d  |  processo %.1f ms  física %.1f ms\n"
			+ "Draw calls %d  |  primitivas %.0fk\n"
			+ "Nós %d  |  RAM %.0f MB  |  VRAM %.0f MB\n"
			+ "Qualidade: %s  |  escala 3D %.2f"
		)
		% [
			fps,
			frame_ms,
			physics_ms,
			draw_calls,
			primitives / 1000.0,
			nodes,
			mem,
			vram,
			Settings.get_preset().display_name,
			get_viewport().scaling_3d_scale,
		]
	)


func _on_benchmark_finished(summary: String, _stats: FrameStats) -> void:
	_run.queue_free()
	_run = null
	_set_buttons_enabled(true)
	var path := _save_result(summary)
	_result_label.text = summary + ("\nSalvo em %s" % path if not path.is_empty() else "")


func _save_result(summary: String) -> String:
	DirAccess.make_dir_recursive_absolute(RESULTS_DIR)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := RESULTS_DIR + "benchmark_%s.txt" % stamp
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Benchmark: não foi possível salvar %s" % path)
		return ""
	file.store_string(summary + "\n")
	return path


func _set_buttons_enabled(enabled: bool) -> void:
	_short_button.disabled = not enabled
	_long_button.disabled = not enabled
	_quality_button.disabled = not enabled


func _fit_to_safe_area() -> void:
	var safe := SafeArea.get_viewport_safe_rect(get_viewport())
	_panel.position = safe.position + Vector2(8, 8)
