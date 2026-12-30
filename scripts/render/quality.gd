extends Node
## Perfis gráficos e limite de FPS. "Automático" baixa o perfil se o FPS cair.

signal changed(level: int)

const NAMES := ["Automático", "Baixo", "Médio", "Alto", "Ultra"]

var state
var sun: DirectionalLight3D
var level := 3
var _slow := 0.0

func apply(to: int = -1) -> void:
	var mode := int(state.settings.quality)
	level = to if to > 0 else (mode if mode > 0 else 3)
	var view := get_viewport()
	var height := float(DisplayServer.window_get_size().y)
	var cap: float = [0.0, 576.0, 720.0, 1080.0, 1440.0][level]
	view.scaling_3d_scale = clampf(cap / maxf(height, 1.0), 0.5, 1.0)
	view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
	if sun:
		sun.shadow_enabled = level >= 2
		sun.directional_shadow_max_distance = [0.0, 0.0, 45.0, 70.0, 110.0][level]
	Engine.max_fps = int(state.settings.fps)
	changed.emit(level)

func watch(delta: float) -> void:
	if int(state.settings.quality) != 0 or level <= 1:
		return
	var floor_fps: float = minf(float(state.settings.fps), 60.0) * 0.8
	_slow = _slow + delta if Engine.get_frames_per_second() < floor_fps else maxf(0.0, _slow - delta)
	if _slow > 4.0:
		_slow = 0.0
		apply(level - 1)
