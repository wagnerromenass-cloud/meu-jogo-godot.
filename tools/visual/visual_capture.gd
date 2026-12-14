extends Node3D
## Cena de captura para screenshots da amostra visual (ferramenta de desenvolvimento).
## Variáveis de ambiente: CAPTURE_HOUR (0–24), CAPTURE_VIEW (nome em VIEWS),
## CAPTURE_QUALITY (economy|low|medium|high). Uso: tools/capture_sample.sh

const VIEWS: Dictionary = {
	"clearing": [Vector3(-6, 2.2, 18), Vector3(4, 1.0, -4)],
	"lake": [Vector3(4, 3.0, 2), Vector3(22, -0.5, -20)],
	"forest": [Vector3(-20, 2.0, -10), Vector3(-30, 3.0, -40)],
	"vista": [Vector3(-40, 14, 45), Vector3(15, 0, -20)],
}

@onready var sample: VisualSample = $VisualSample
@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	var quality := OS.get_environment("CAPTURE_QUALITY")
	if quality != "":
		Settings.set_quality(StringName(quality))
	var atmosphere := sample.atmosphere
	atmosphere.follow_world_clock = false
	var hour := OS.get_environment("CAPTURE_HOUR")
	atmosphere.fixed_hour = float(hour) if hour != "" else 10.0
	atmosphere.set_hour(atmosphere.fixed_hour)
	var view_name := OS.get_environment("CAPTURE_VIEW")
	var view: Array = VIEWS.get(view_name, VIEWS["clearing"])
	var eye: Vector3 = view[0]
	eye.y += sample.ground_height(eye.x, eye.z)
	camera.position = eye
	camera.look_at(view[1])
