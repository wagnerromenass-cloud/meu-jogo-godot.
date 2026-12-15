class_name BenchmarkRun
extends Node3D
## Modo benchmark (ADR-0004, protocolo de medição no aparelho): uma câmera própria percorre um
## caminho fixo pelo mundo (clareira → floresta → lago → mirante) a velocidade constante,
## repetindo as voltas até `duration` segundos, e registra cada frame em FrameStats.
## O mundo precisa estar no grupo `WORLD_GROUP` e ter `ground_height(x, z) -> float`.
## Uso: adicionar à árvore e chamar start(); ao fim emite `finished(summary, stats)`.

signal finished(summary: String, stats: FrameStats)

const WORLD_GROUP := &"benchmark_world"
## Percurso (x, z) dentro da amostra de 128 m, contornando o lago (centro 22, -20; raio 17);
## o último ponto volta ao primeiro.
const WAYPOINTS: Array[Vector2] = [
	Vector2(0.0, 8.0),
	Vector2(-24.0, -6.0),
	Vector2(-44.0, 22.0),
	Vector2(-12.0, 44.0),
	Vector2(18.0, 30.0),
	Vector2(44.0, 6.0),
	Vector2(46.0, -30.0),
	Vector2(30.0, -50.0),
	Vector2(-6.0, -50.0),
	Vector2(-46.0, -42.0),
	Vector2(-20.0, -14.0),
]

## Duração total (s); as voltas se repetem até completar.
@export var duration: float = 60.0
## Duração de uma volta do percurso (s).
@export var lap_seconds: float = 60.0
## Segundos iniciais ignorados (compilação de shaders, streaming).
@export var warmup: float = 2.0
@export var eye_height: float = 1.7
## Distância à frente para onde a câmera olha (m de percurso).
@export var look_ahead: float = 6.0

var stats: FrameStats
var running: bool = false

var _camera: Camera3D
var _previous_camera: Camera3D
var _world: Node
var _curve: Curve3D
var _time: float = 0.0


## Inicia a medição. Retorna false se não há mundo compatível na árvore.
func start() -> bool:
	_world = get_tree().get_first_node_in_group(WORLD_GROUP)
	if _world == null or not _world.has_method(&"ground_height"):
		return false
	_curve = build_path(_world)
	stats = FrameStats.new()
	_time = 0.0
	_previous_camera = get_viewport().get_camera_3d()
	if _camera == null:
		_camera = Camera3D.new()
		_camera.far = 1200.0
		add_child(_camera)
	_camera.make_current()
	running = true
	_place_camera(0.0)
	return true


## Interrompe sem emitir `finished`.
func cancel() -> void:
	_stop()


## Percurso suave sobre o terreno (altura dos olhos acima do chão).
func build_path(world: Node) -> Curve3D:
	var curve := Curve3D.new()
	var count := WAYPOINTS.size()
	for i in count + 1:
		var p := WAYPOINTS[i % count]
		var prev := WAYPOINTS[(i - 1 + count) % count]
		var next := WAYPOINTS[(i + 1) % count]
		var tangent := (next - prev) * 0.25
		var h: float = world.call(&"ground_height", p.x, p.y)
		curve.add_point(
			Vector3(p.x, h + eye_height, p.y),
			Vector3(-tangent.x, 0.0, -tangent.y),
			Vector3(tangent.x, 0.0, tangent.y)
		)
	return curve


func _process(delta: float) -> void:
	if not running:
		return
	_time += delta
	if _time > warmup:
		stats.add_frame(
			delta * 1000.0,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		)
	if _time >= duration + warmup:
		var result := stats
		_stop()
		finished.emit(summarize(result, duration), result)
		return
	_place_camera(_time)


func _place_camera(t: float) -> void:
	var length := _curve.get_baked_length()
	var offset := fposmod(t / maxf(lap_seconds, 1.0), 1.0) * length
	var pos := _curve.sample_baked(offset, true)
	var ahead := _curve.sample_baked(fposmod(offset + look_ahead, length), true)
	# Mantém a câmera acima do chão entre os pontos do percurso.
	var ground: float = _world.call(&"ground_height", pos.x, pos.z)
	pos.y = maxf(pos.y, ground + eye_height)
	ahead.y = pos.y - 0.4
	_camera.global_position = pos
	if pos.distance_squared_to(ahead) > 0.0001:
		_camera.look_at(ahead, Vector3.UP)


func _stop() -> void:
	running = false
	if is_instance_valid(_previous_camera):
		_previous_camera.make_current()


## Texto do resumo (mostrado na tela e salvo em user://).
static func summarize(s: FrameStats, seconds: float) -> String:
	var minutes := PackedStringArray()
	for fps in s.bucket_fps():
		minutes.append("%.0f" % fps)
	return (
		(
			"Benchmark %.0f s — %s\n"
			+ "FPS médio %.1f | 1%% low %.1f | pior frame %.1f ms\n"
			+ "Draw calls média %.0f (máx %d) | primitivas média %.0fk (máx %.0fk)\n"
			+ "FPS por minuto: %s | queda %.0f%%"
		)
		% [
			seconds,
			Settings.get_preset().display_name,
			s.average_fps(),
			s.low_1pct_fps(),
			s.worst_ms,
			s.average_draw_calls(),
			s.max_draw_calls,
			s.average_primitives() / 1000.0,
			s.max_primitives / 1000.0,
			", ".join(minutes),
			s.thermal_drop() * 100.0,
		]
	)
