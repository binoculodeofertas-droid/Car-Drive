extends Control
## Menu, pausa, painel, minimapa e controles de toque.

signal play_pressed
signal reset_pressed

const City := preload("res://scripts/city.gd")
const Look := preload("res://scripts/theme.gd")

var car: VehicleBody3D
var missions: Node
var city: Node3D
var quality: Node
var held := {}
var _touches := {}
var _message := ""
var _message_time := 0.0
var _flash := Color(0, 0, 0, 0)
var _menu: ColorRect
var _title: Label
var _play_button: Button
var _quality_button: Button
var _shake_button: Button
var _fps_button: Button
var _playing := false
var _shown_money := 0.0
var _safe := Rect2()
var _panel := Look.box(Look.PANEL)

func _ready() -> void:
	size = get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Look.ui_theme()
	_shown_money = missions.money
	_build_menu()

func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(520, 78)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _build_menu() -> void:
	_menu = ColorRect.new()
	_menu.color = Color(Look.INK, 0.74)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)
	_title = Label.new()
	_title.text = "CAR DRIVE"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 92)
	_title.add_theme_color_override("font_color", Look.ACCENT)
	box.add_child(_title)
	_play_button = _button(box, "Jogar", _play)
	_quality_button = _button(box, "", func():
		quality.next_mode()
		_labels())
	_shake_button = _button(box, "", func():
		quality.shake = not quality.shake
		quality.save()
		_labels())
	_fps_button = _button(box, "", func():
		quality.show_fps = not quality.show_fps
		quality.save()
		_labels())
	_button(box, "Sair", func(): get_tree().quit())
	_labels()

func _labels() -> void:
	_quality_button.text = "Gráficos: " + quality.NAMES[quality.mode]
	_shake_button.text = "Tremor da tela: " + ("Ligado" if quality.shake else "Desligado")
	_fps_button.text = "Mostrar FPS: " + ("Sim" if quality.show_fps else "Não")

func _play() -> void:
	_playing = true
	play_pressed.emit()
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_menu, "modulate:a", 0.0, Look.FADE)
	tween.tween_callback(_menu.hide)

func open_menu() -> void:
	_playing = false
	_touches.clear()
	held.clear()
	_title.text = "PAUSA"
	_play_button.text = "Continuar"
	_menu.show()
	create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(_menu, "modulate:a", 1.0, Look.FADE)
	queue_redraw()

func _notification(what: int) -> void:
	# Botão voltar do Android e app em segundo plano pausam o jogo.
	if what in [NOTIFICATION_WM_GO_BACK_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and _playing:
		open_menu()

func show_message(text: String) -> void:
	_message = text
	_message_time = 3.0

func flash(color: Color, alpha: float) -> void:
	_flash = Color(color, alpha)

## Área livre de câmera/notch, em coordenadas da interface.
func _safe_area() -> Rect2:
	var window := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var full := Rect2(Vector2.ZERO, size)
	if not OS.has_feature("mobile") or window.x <= 0:
		return full
	var k := size.x / window.x
	return full.intersection(Rect2(Vector2(safe.position) * k, Vector2(safe.size) * k))

func _buttons() -> Dictionary:
	var a := _safe.position
	var b := _safe.end
	return {
		"left": [Vector2(a.x + 122, b.y - 126), 86.0],
		"right": [Vector2(a.x + 318, b.y - 126), 86.0],
		"gas": [Vector2(b.x - 124, b.y - 148), 98.0],
		"brake": [Vector2(b.x - 342, b.y - 108), 80.0],
		"hand": [Vector2(b.x - 130, b.y - 362), 62.0],
		"reset": [Vector2(b.x - 318, a.y + 60), 36.0],
		"menu": [Vector2(b.x - 408, a.y + 60), 36.0],
	}

func _input(event: InputEvent) -> void:
	if not _playing:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			var buttons := _buttons()
			if _inside(event.position, buttons["reset"]):
				reset_pressed.emit()
			if _inside(event.position, buttons["menu"]):
				open_menu()
		else:
			_touches.erase(event.index)
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position

func _inside(point: Vector2, button: Array) -> bool:
	return point.distance_to(button[0]) < button[1] * 1.15

func _process(delta: float) -> void:
	size = get_viewport_rect().size
	_safe = _safe_area()
	_message_time -= delta
	_flash.a = move_toward(_flash.a, 0.0, delta * 0.8)
	_shown_money = move_toward(_shown_money, missions.money, maxf(40.0, absf(missions.money - _shown_money) * 3.0) * delta)
	held.clear()
	var buttons := _buttons()
	for point in _touches.values():
		for id in buttons:
			if _inside(point, buttons[id]):
				held[id] = true
	for pair in [["left", KEY_LEFT], ["right", KEY_RIGHT], ["gas", KEY_UP], ["brake", KEY_DOWN], ["hand", KEY_SPACE]]:
		if Input.is_physical_key_pressed(pair[1]):
			held[pair[0]] = true
	queue_redraw()

func _text(pos: Vector2, text: String, font_size: int, color := Look.TEXT, centered := false) -> void:
	var font := ThemeDB.fallback_font
	if centered:
		pos.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(Look.INK, 0.6))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _draw() -> void:
	if not _playing:
		return
	if _flash.a > 0:
		draw_rect(Rect2(Vector2.ZERO, size), _flash)
	var a := _safe.position
	var target: Vector3 = missions.nearest()

	# Cartão da missão
	draw_style_box(_panel, Rect2(a + Vector2(20, 20), Vector2(560, 128)))
	_text(a + Vector2(40, 58), "R$ %d" % roundi(_shown_money), 34, Look.GOOD)
	_text(a + Vector2(230, 58), "Missões %d" % missions.completed, 26, Look.MUTED)
	_text(a + Vector2(40, 96), missions.title(), 26, Look.ACCENT)
	var info := "%d m" % car.global_position.distance_to(target)
	if missions.time_left > 0:
		info += "   •   %d s" % ceili(missions.time_left)
	_text(a + Vector2(40, 130), info, 26, Look.DANGER if missions.time_left > 0 and missions.time_left < 10 else Look.TEXT)

	# Velocímetro em arco
	var kmh := absf(car.forward_speed()) * 3.6
	var c := Vector2(_safe.get_center().x, _safe.end.y - 78)
	draw_circle(c, 70, Look.PANEL, true, -1, true)
	draw_arc(c, 60, PI * 0.75, PI * 2.25, 48, Look.PANEL_LINE, 9, true)
	draw_arc(c, 60, PI * 0.75, PI * (0.75 + 1.5 * clampf(kmh / 160.0, 0.01, 1.0)), 48, Look.ACCENT, 9, true)
	_text(c + Vector2(0, 10), str(roundi(kmh)), 42, Look.TEXT, true)
	_text(c + Vector2(0, 36), "km/h", 18, Look.MUTED, true)

	if _message_time > 0:
		var alpha := clampf(_message_time, 0.0, 1.0)
		var slide := maxf(0.0, _message_time - 2.75) * 120.0
		_text(Vector2(size.x / 2, 232 - slide), _message, 44, Color(Look.ACCENT, alpha), true)
	if quality.show_fps:
		_text(a + Vector2(30, 182), "%d FPS%s" % [Engine.get_frames_per_second(), " • leve" if quality.low else ""], 24, Look.MUTED)
	_arrow(target)
	_map(target)
	var buttons := _buttons()
	for id in buttons:
		_touch_button(id, buttons[id][0], buttons[id][1])

func _touch_button(id: String, c: Vector2, r: float) -> void:
	var down := held.has(id)
	var k := r * (0.94 if down else 1.0)
	draw_circle(c, k, Color(Look.ACCENT, 0.85) if down else Color(Look.INK, 0.42), true, -1, true)
	draw_arc(c, k, 0, TAU, 48, Color(1, 1, 1, 0.35), 2, true)
	var color := Look.INK if down else Look.TEXT
	var s := k * 0.42
	match id:
		"left", "right":
			var d := -1.0 if id == "left" else 1.0
			draw_polyline(PackedVector2Array([c + Vector2(-d * s * 0.4, -s), c + Vector2(d * s * 0.6, 0), c + Vector2(-d * s * 0.4, s)]), color, 12, true)
		"gas":
			draw_polyline(PackedVector2Array([c + Vector2(-s, 0), c + Vector2(0, -s * 0.8), c + Vector2(s, 0)]), color, 12, true)
			draw_polyline(PackedVector2Array([c + Vector2(-s, s * 0.8), c + Vector2(0, 0), c + Vector2(s, s * 0.8)]), color, 12, true)
		"brake":
			draw_rect(Rect2(c - Vector2.ONE * s * 0.7, Vector2.ONE * s * 1.4), color)
		"hand":
			draw_arc(c, s * 1.1, -PI * 0.2, PI * 1.35, 24, color, 7, true)
			_text(c + Vector2(0, 7), "DRIFT", 18, color, true)
		"reset":
			draw_arc(c, s, PI * 0.3, PI * 1.9, 20, color, 5, true)
			draw_circle(c + Vector2.from_angle(PI * 1.9) * s, 6, color)
		"menu":
			for x in [-0.45, 0.45]:
				draw_rect(Rect2(c + Vector2(x * s - 4, -s * 0.8), Vector2(8, s * 1.6)), color)

func _arrow(target: Vector3) -> void:
	var local := car.global_transform.affine_inverse() * target
	var angle := atan2(-local.x, local.z)
	var pulse := 1.0 + sin(Time.get_ticks_msec() / 220.0) * 0.06
	draw_set_transform(Vector2(size.x / 2, _safe.position.y + 110), angle, Vector2.ONE * pulse)
	var shape := PackedVector2Array([Vector2(0, -40), Vector2(27, 25), Vector2(0, 11), Vector2(-27, 25)])
	draw_colored_polygon(shape, Look.GOOD)
	shape.append(shape[0])
	draw_polyline(shape, Look.INK, 4, true)
	draw_set_transform(Vector2.ZERO)

func _map(target: Vector3) -> void:
	var side := 232.0
	var origin := Vector2(_safe.end.x - side - 30, _safe.position.y + 30)
	var k := side / City.SIZE
	draw_style_box(_panel, Rect2(origin - Vector2(10, 10), Vector2.ONE * (side + 20)))
	for r: Rect2 in city.buildings:
		draw_rect(Rect2(origin + r.position * k, r.size * k), Color(0.55, 0.62, 0.74, 0.65))
	for r: Rect2 in city.parks:
		draw_rect(Rect2(origin + r.position * k, r.size * k), Color(0.3, 0.6, 0.42, 0.8))
	for p: Vector3 in missions.targets:
		draw_circle(origin + Vector2(p.x, p.z) * k, 5, Look.ACCENT)
	draw_circle(origin + Vector2(target.x, target.z) * k, 7, Look.GOOD)
	var pos := origin + Vector2(car.global_position.x, car.global_position.z) * k
	var f := car.global_transform.basis.z
	var dir := Vector2(f.x, f.z).normalized()
	var side_dir := dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([pos + dir * 11, pos - dir * 7 + side_dir * 7, pos - dir * 7 - side_dir * 7]), Look.DANGER)
