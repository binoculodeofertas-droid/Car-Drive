extends Node
## Qualidade gráfica: Leve, Alto ou Automático (reduz a carga se o FPS cair).

signal changed(low: bool)

const NAMES := ["Automático", "Alto", "Leve"]
const PATH := "user://settings.cfg"

var mode := 0
var shake := true
var show_fps := false
var low := false
var sun: DirectionalLight3D
var _slow_time := 0.0

func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		mode = clampi(config.get_value("video", "quality", 0), 0, 2)
		shake = config.get_value("video", "shake", true)
		show_fps = config.get_value("video", "fps", false)
	apply(mode == 2)

func save() -> void:
	var config := ConfigFile.new()
	config.set_value("video", "quality", mode)
	config.set_value("video", "shake", shake)
	config.set_value("video", "fps", show_fps)
	config.save(PATH)

func next_mode() -> void:
	mode = (mode + 1) % 3
	_slow_time = 0.0
	apply(mode == 2)
	save()

func apply(use_low: bool) -> void:
	low = use_low
	var view := get_viewport()
	# Limita a resolução 3D em telas muito densas; a interface continua nítida.
	var height := float(DisplayServer.window_get_size().y)
	var cap := 720.0 if low else 1080.0
	view.scaling_3d_scale = clampf(cap / maxf(height, 1.0), 0.5, 1.0)
	view.msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
	if sun:
		sun.shadow_enabled = not low
	changed.emit(low)

func watch(delta: float) -> void:
	if mode != 0 or low:
		return
	_slow_time = _slow_time + delta if Engine.get_frames_per_second() < 50 else maxf(0.0, _slow_time - delta)
	if _slow_time > 4.0:
		apply(true)
