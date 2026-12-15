class_name FrameStats
extends RefCounted
## Estatísticas de tempo de frame para o modo benchmark: média, 1% low (média dos 1% piores
## frames, em FPS), pior frame, draw calls/primitivas e a média de cada minuto — a queda entre
## o primeiro e o último minuto mede o aquecimento do aparelho (ADR-0004, protocolo de medição).

## Duração de cada bloco da série temporal (s).
var bucket_seconds: float = 60.0

var frame_count: int = 0
var total_ms: float = 0.0
var worst_ms: float = 0.0
var max_draw_calls: int = 0
var max_primitives: int = 0

var _frames_ms := PackedFloat32Array()
var _draw_calls_sum: float = 0.0
var _primitives_sum: float = 0.0
var _bucket_ms := PackedFloat64Array()
var _bucket_frames := PackedInt32Array()
var _elapsed_ms: float = 0.0


## Registra um frame (`frame_ms` em milissegundos) com os contadores de renderização.
func add_frame(frame_ms: float, draw_calls: int = 0, primitives: int = 0) -> void:
	frame_count += 1
	total_ms += frame_ms
	worst_ms = maxf(worst_ms, frame_ms)
	_frames_ms.append(frame_ms)
	_draw_calls_sum += draw_calls
	_primitives_sum += primitives
	max_draw_calls = maxi(max_draw_calls, draw_calls)
	max_primitives = maxi(max_primitives, primitives)
	# Ponto médio do frame: frames na fronteira não oscilam por arredondamento.
	var bucket := int((_elapsed_ms + frame_ms * 0.5) / (bucket_seconds * 1000.0))
	while _bucket_ms.size() <= bucket:
		_bucket_ms.append(0.0)
		_bucket_frames.append(0)
	_bucket_ms[bucket] += frame_ms
	_bucket_frames[bucket] += 1
	_elapsed_ms += frame_ms


func average_ms() -> float:
	return total_ms / frame_count if frame_count > 0 else 0.0


func average_fps() -> float:
	var ms := average_ms()
	return 1000.0 / ms if ms > 0.0 else 0.0


## FPS médio dos 1% piores frames (no mínimo um frame).
func low_1pct_fps() -> float:
	if frame_count == 0:
		return 0.0
	var sorted := _frames_ms.duplicate()
	sorted.sort()
	var n := maxi(int(ceilf(frame_count * 0.01)), 1)
	var sum := 0.0
	for i in n:
		sum += sorted[frame_count - 1 - i]
	return 1000.0 * n / sum if sum > 0.0 else 0.0


func average_draw_calls() -> float:
	return _draw_calls_sum / frame_count if frame_count > 0 else 0.0


func average_primitives() -> float:
	return _primitives_sum / frame_count if frame_count > 0 else 0.0


## FPS médio de cada bloco de `bucket_seconds`.
func bucket_fps() -> PackedFloat32Array:
	var list := PackedFloat32Array()
	for i in _bucket_ms.size():
		var ms := _bucket_ms[i] / maxi(_bucket_frames[i], 1)
		list.append(1000.0 / ms if ms > 0.0 else 0.0)
	return list


## Queda de FPS (0..1) do primeiro para o último bloco completo; 0 com menos de dois blocos.
func thermal_drop() -> float:
	var fps := bucket_fps()
	var complete := fps.size()
	if _elapsed_ms + 1.0 < complete * bucket_seconds * 1000.0:
		complete -= 1
	if complete < 2 or fps[0] <= 0.0:
		return 0.0
	return maxf(0.0, 1.0 - fps[complete - 1] / fps[0])
