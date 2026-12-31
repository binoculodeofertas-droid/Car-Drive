extends Control
## Painel de jogo, minimapa e controles de toque.

const City := preload("res://scripts/world/city.gd")
const Look := preload("res://scripts/theme.gd")
const Vehicles := preload("res://scripts/data/vehicles.gd")

const ACTIONS := {"FIRE_TRUCK": "ÁGUA", "POLICE_SUV": "SIRENE", "RUNNER_COUPE": "NITRO"}

var main: Node
var held := {}
var last_message := ""
var last_mission := {}
var _touches := {}
var _message := ""
var _message_time := 0.0
var _flash := Color(0, 0, 0, 0)
var _safe := Rect2()
var _panel := Look.box(Look.PANEL)

func _ready() -> void:
	size = get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func release() -> void:
	_touches.clear()
	held.clear()
	main.action(false, false)
	queue_redraw()

func show_message(text: String) -> void:
	last_message = text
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
	var list := {
		"left": [Vector2(a.x + 122, b.y - 126), 86.0],
		"right": [Vector2(a.x + 318, b.y - 126), 86.0],
		"gas": [Vector2(b.x - 124, b.y - 148), 98.0],
		"brake": [Vector2(b.x - 342, b.y - 108), 80.0],
		"hand": [Vector2(b.x - 130, b.y - 362), 62.0],
		"exit": [Vector2(a.x + 230, b.y - 310), 58.0],
		"music": [Vector2(a.x + 230, a.y + 58), 36.0],
		"lan_host": [Vector2(a.x + 320, a.y + 58), 36.0],
		"lan_join": [Vector2(a.x + 410, a.y + 58), 36.0],
		"camera": [Vector2(b.x - 318, a.y + 58), 36.0],
		"reset": [Vector2(b.x - 408, a.y + 58), 36.0],
		"menu": [Vector2(b.x - 498, a.y + 58), 36.0],
	}
	if ACTIONS.has(main.car.id):
		list["action"] = [Vector2(b.x - 300, b.y - 300), 68.0]
	return list

func _input(event: InputEvent) -> void:
	if not main.playing:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var buttons := _buttons()
			var id := _at(event.position, buttons)
			_touches[event.index] = {"pos": event.position, "look": id == ""}
			match id:
				"reset": main.unflip()
				"menu": main.pause()
				"exit": pass
				"music": main.toggle_shared_music()
				"lan_host": main.host_lan()
				"lan_join": main.join_lan("127.0.0.1")
				"camera":
					main.camera.next_mode()
					show_message("Câmera: " + main.camera.MODES[main.camera.mode])
				"action": main.action(true, true)
		else:
			_touches.erase(event.index)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		_touches[event.index].pos = event.position
		if _touches[event.index].look:
			main.camera.drag(event.relative.x)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			main.action(true, true)
		elif event.physical_keycode == KEY_C:
			main.camera.next_mode()
		elif event.physical_keycode == KEY_F:
			pass
		elif event.physical_keycode == KEY_M:
			main.toggle_shared_music()

func _at(point: Vector2, buttons: Dictionary) -> String:
	for id in buttons:
		if point.distance_to(buttons[id][0]) < buttons[id][1] * 1.15:
			return id
	return ""

func _process(delta: float) -> void:
	size = get_viewport_rect().size
	_safe = _safe_area()
	_message_time -= delta
	_flash.a = move_toward(_flash.a, 0.0, delta * 0.8)
	held.clear()
	if main.playing:
		var buttons := _buttons()
		for touch in _touches.values():
			if not touch.look:
				var id := _at(touch.pos, buttons)
				if id != "":
					held[id] = true
		for pair in [["left", KEY_LEFT], ["right", KEY_RIGHT], ["gas", KEY_UP], ["brake", KEY_DOWN], ["hand", KEY_SPACE], ["action", KEY_E]]:
			if Input.is_physical_key_pressed(pair[1]):
				held[pair[0]] = true
		main.action(false, held.has("action"))
	queue_redraw()

func _text(pos: Vector2, text: String, font_size: int, color := Look.TEXT, centered := false) -> void:
	var font := ThemeDB.fallback_font
	if centered:
		pos.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(Look.INK, 0.6))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _bar(pos: Vector2, width: float, value: float, color: Color) -> void:
	draw_rect(Rect2(pos, Vector2(width, 10)), Look.PANEL_LINE)
	draw_rect(Rect2(pos, Vector2(width * clampf(value / 100.0, 0.0, 1.0), 10)), color)

func _draw() -> void:
	if not main.playing:
		return
	var car: VehicleBody3D = main.car
	var missions: Node3D = main.missions
	if main.camera.mode == 2 and not car.has_interior:
		_cockpit(car)
	if _flash.a > 0:
		draw_rect(Rect2(Vector2.ZERO, size), _flash)
	var a := _safe.position
	var target: Vector3 = missions.nearest()

	draw_style_box(_panel, Rect2(a + Vector2(20, 20), Vector2(600, 178)))
	_text(a + Vector2(40, 56), "%d créditos" % main.state.credits, 30, Look.GOOD)
	_text(a + Vector2(300, 56), Vehicles.SPECS[car.id].name, 22, Look.MUTED)
	_text(a + Vector2(40, 94), missions.status(), 24, Look.ACCENT)
	var info := ""
	if missions.active():
		if target != Vector3.ZERO:
			info = "%d m   •   " % car.global_position.distance_to(target)
		info += "%d s" % ceili(missions.time_left)
		if missions.busted > 0.3:
			info += "   •   SENDO DETIDO!"
	_text(a + Vector2(40, 128), info, 24, Look.DANGER if missions.active() and (missions.time_left < 10 or missions.busted > 0.3) else Look.TEXT)
	_text(a + Vector2(40, 158), "Veículo %d%%" % int(car.integrity), 18, Look.MUTED)
	_bar(a + Vector2(40, 170), 260, car.integrity, Look.GOOD if car.integrity > 45 else Look.DANGER)
	if car.id == "RUNNER_COUPE":
		_text(a + Vector2(330, 158), "Nitro", 18, Look.MUTED)
		_bar(a + Vector2(330, 170), 260, car.nitro, Look.ACCENT)

	# Velocidade, marcha e rotação
	var c := Vector2(_safe.get_center().x, _safe.end.y - 86)
	draw_circle(c, 80, Look.PANEL, true, -1, true)
	draw_arc(c, 69, PI * 0.75, PI * 2.25, 48, Look.PANEL_LINE, 9, true)
	var turn := clampf(car.rpm / 7000.0, 0.02, 1.0)
	draw_arc(c, 69, PI * 0.75, PI * (0.75 + 1.5 * turn), 48, Look.DANGER if turn > 0.88 else Look.ACCENT, 9, true)
	_text(c + Vector2(0, 4), str(roundi(absf(car.forward_speed()) * 3.6)), 42, Look.TEXT, true)
	_text(c + Vector2(0, 28), "km/h", 17, Look.MUTED, true)
	var gear := "R" if car.forward_speed() < -0.5 else str(car.gear)
	_text(c + Vector2(0, 58), gear, 26, Look.GOOD, true)

	if _message_time > 0:
		var alpha := clampf(_message_time, 0.0, 1.0)
		_text(Vector2(size.x / 2, 258), _message, 34, Color(Look.ACCENT, alpha), true)
	if main.state.settings.show_fps:
		_text(a + Vector2(30, 232), "%d FPS  •  %s" % [Engine.get_frames_per_second(), main.quality.NAMES[main.quality.level]], 22, Look.MUTED)
	if target != Vector3.ZERO:
		_arrow(car, target)
	_map(car, missions, target)
	var buttons := _buttons()
	for id in buttons:
		_touch_button(id, buttons[id][0], buttons[id][1])

## Painel e volante desenhados por cima na visão de cabine.
func _cockpit(car: VehicleBody3D) -> void:
	var w := size.x
	var h := size.y
	var dark := Color("12161d")
	draw_colored_polygon(PackedVector2Array([Vector2(0, h), Vector2(0, h * 0.78), Vector2(w * 0.2, h * 0.68), Vector2(w * 0.8, h * 0.68), Vector2(w, h * 0.78), Vector2(w, h)]), dark)
	for x in [0.0, w]:
		var d := 1.0 if x == 0.0 else -1.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + d * w * 0.07, 0), Vector2(x + d * w * 0.015, h * 0.78), Vector2(x, h * 0.78)]), dark)
	var c := Vector2(w * 0.4, h * 0.94)
	var angle := -car.steering * 3.0
	draw_arc(c, h * 0.24, 0, TAU, 64, Color("05070a"), 34, true)
	for spoke in [PI * 0.5, PI, TAU]:
		draw_line(c, c + Vector2.from_angle(spoke + angle) * h * 0.23, Color("05070a"), 26, true)
	draw_circle(c, 34, Color("2a313c"))
	draw_line(c + Vector2.from_angle(-PI / 2 + angle) * h * 0.22, c + Vector2.from_angle(-PI / 2 + angle) * h * 0.265, Look.ACCENT, 12)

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
		"exit":
			_text(c + Vector2(0, 7), "ENTRAR" if main.player.in_vehicle else "SAIR", 16, color, true)
		"music":
			_text(c + Vector2(0, 7), "MUSICA", 14, color, true)
		"lan_host":
			_text(c + Vector2(0, 7), "HOST", 14, color, true)
		"lan_join":
			_text(c + Vector2(0, 7), "LAN", 14, color, true)
		"reset":
			draw_arc(c, s, PI * 0.3, PI * 1.9, 20, color, 5, true)
			draw_circle(c + Vector2.from_angle(PI * 1.9) * s, 6, color)
		"camera":
			draw_rect(Rect2(c + Vector2(-s, -s * 0.6), Vector2(s * 1.4, s * 1.3)), color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.4, 0), c + Vector2(s * 1.1, -s * 0.6), c + Vector2(s * 1.1, s * 0.6)]), color)
		"action":
			_text(c + Vector2(0, 8), ACTIONS[main.car.id], 24, color, true)
			if id == "action" and main.siren:
				draw_arc(c, r * 0.82, 0, TAU, 32, Look.DANGER, 7, true)
		"menu":
			for x in [-0.45, 0.45]:
				draw_rect(Rect2(c + Vector2(x * s - 4, -s * 0.8), Vector2(8, s * 1.6)), color)

func _arrow(car: VehicleBody3D, target: Vector3) -> void:
	var local := car.global_transform.affine_inverse() * target
	var angle := atan2(-local.x, local.z)
	var pulse := 1.0 + sin(Time.get_ticks_msec() / 220.0) * 0.06
	draw_set_transform(Vector2(size.x / 2, _safe.position.y + 110), angle, Vector2.ONE * pulse)
	var shape := PackedVector2Array([Vector2(0, -40), Vector2(27, 25), Vector2(0, 11), Vector2(-27, 25)])
	draw_colored_polygon(shape, Look.GOOD)
	shape.append(shape[0])
	draw_polyline(shape, Look.INK, 4, true)
	draw_set_transform(Vector2.ZERO)

func _map(car: VehicleBody3D, missions: Node3D, target: Vector3) -> void:
	var side := 232.0
	var origin := Vector2(_safe.end.x - side - 30, _safe.position.y + 30)
	var k := side / City.SIZE
	draw_style_box(_panel, Rect2(origin - Vector2(10, 10), Vector2.ONE * (side + 20)))
	for r: Rect2 in main.city.buildings:
		draw_rect(Rect2(origin + r.position * k, r.size * k), Color(0.55, 0.62, 0.74, 0.65))
	for r: Rect2 in main.city.parks:
		draw_rect(Rect2(origin + r.position * k, r.size * k), Color(0.3, 0.6, 0.42, 0.8))
	for p: Vector3 in missions.targets:
		draw_circle(origin + Vector2(p.x, p.z) * k, 5, Look.ACCENT)
	for f: Node3D in missions.fires:
		if f.power > 0:
			draw_circle(origin + Vector2(f.position.x, f.position.z) * k, 6, Color("ff7a29"))
	for bot: Node3D in missions.suspects:
		draw_circle(origin + Vector2(bot.position.x, bot.position.z) * k, 6, Look.DANGER)
	for bot: Node3D in missions.police:
		draw_circle(origin + Vector2(bot.position.x, bot.position.z) * k, 6, Color("4a7dff"))
	if target != Vector3.ZERO:
		draw_circle(origin + Vector2(target.x, target.z) * k, 7, Look.GOOD)
	var pos := origin + Vector2(car.global_position.x, car.global_position.z) * k
	var f := car.global_transform.basis.z
	var dir := Vector2(f.x, f.z).normalized()
	var side_dir := dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([pos + dir * 11, pos - dir * 7 + side_dir * 7, pos - dir * 7 - side_dir * 7]), Look.DANGER)
