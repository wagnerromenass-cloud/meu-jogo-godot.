extends Node
## Autoload "WorldClock": hora do jogo e ciclo dia/noite.
## Um dia de jogo dura day_length_seconds reais (padrão 20 min: 14 de dia, 6 de noite).
## Núcleo da Fase 0; iluminação e dormir chegam na Fase 5.

signal hour_changed(hour: int)
signal day_started(day: int)
signal night_started(day: int)

const HOURS_PER_DAY := 24.0

## Segundos reais por dia de jogo.
@export var day_length_seconds: float = 1200.0
## Hora (0–24) em que amanhece e em que anoitece. 5,0 → 21,8 = 16,8 h = 14 min reais de dia.
@export var dawn_hour: float = 5.0
@export var dusk_hour: float = 21.8

## Hora atual (0 ≤ h < 24).
var time_of_day: float = 8.0
## Dia atual, começando em 1.
var day: int = 1
## O relógio só anda durante a partida (o jogo liga/desliga).
var running: bool = false
## Multiplicador de velocidade (ex.: acelerar ao dormir).
var time_scale: float = 1.0


func _process(delta: float) -> void:
	if running:
		advance(delta * time_scale)


## Avança o relógio por `real_seconds` segundos reais, emitindo os sinais
## de cada hora, amanhecer e anoitecer atravessados, em ordem cronológica.
func advance(real_seconds: float) -> void:
	if real_seconds <= 0.0:
		return
	var old_abs := _absolute_hours()
	var new_abs := old_abs + real_seconds * HOURS_PER_DAY / day_length_seconds
	var crossed_hour := floorf(new_abs) > floorf(old_abs)
	if (
		not crossed_hour
		and not _crosses(old_abs, new_abs, dawn_hour)
		and not _crosses(old_abs, new_abs, dusk_hour)
	):
		_set_absolute_hours(new_abs)  # caminho rápido: nada a emitir (quase todo frame)
		return
	_emit_crossings(old_abs, new_abs)


func is_night() -> bool:
	return time_of_day >= dusk_hour or time_of_day < dawn_hour


## Define a hora sem emitir sinais (carregar save, depuração).
func set_time(hour: float, day_number: int = day) -> void:
	day = maxi(1, day_number)
	time_of_day = fposmod(hour, HOURS_PER_DAY)


func to_dict() -> Dictionary:
	return {"time_of_day": time_of_day, "day": day}


func from_dict(data: Dictionary) -> void:
	set_time(float(data.get("time_of_day", 8.0)), int(data.get("day", 1)))


func _absolute_hours() -> float:
	return float(day - 1) * HOURS_PER_DAY + time_of_day


func _set_absolute_hours(abs_hours: float) -> void:
	day = int(floorf(abs_hours / HOURS_PER_DAY)) + 1
	time_of_day = abs_hours - float(day - 1) * HOURS_PER_DAY


## Primeiro instante absoluto k*24 + hour estritamente depois de from_abs.
func _next_occurrence(from_abs: float, hour: float) -> float:
	var t := ceilf((from_abs - hour) / HOURS_PER_DAY) * HOURS_PER_DAY + hour
	return t + HOURS_PER_DAY if t <= from_abs else t


func _crosses(from_abs: float, to_abs: float, hour: float) -> bool:
	return _next_occurrence(from_abs, hour) <= to_abs


func _emit_crossings(from_abs: float, to_abs: float) -> void:
	# Eventos: [instante absoluto, prioridade, tipo]; prioridade ordena eventos no mesmo instante
	# (virada de hora antes de amanhecer/anoitecer).
	var events: Array[Array] = []
	var h := floorf(from_abs) + 1.0
	while h <= to_abs:
		events.append([h, 0, &"hour"])
		h += 1.0
	for pair: Array in [[dawn_hour, &"dawn"], [dusk_hour, &"dusk"]]:
		var t := _next_occurrence(from_abs, float(pair[0]))
		while t <= to_abs:
			events.append([t, 1, pair[1]])
			t += HOURS_PER_DAY
	events.sort_custom(
		func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])
	)
	for e: Array in events:
		_set_absolute_hours(float(e[0]))
		match e[2]:
			&"hour":
				hour_changed.emit(int(roundf(time_of_day)) % 24)
			&"dawn":
				day_started.emit(day)
			&"dusk":
				night_started.emit(day)
	_set_absolute_hours(to_abs)
