extends Control
## Menu, painel, minimapa e controles de toque.

signal play_pressed
signal reset_pressed

const City := preload("res://scripts/city.gd")

var car: VehicleBody3D
var missions: Node
var city: Node3D
var held := {}
var _touches := {}
var _message := ""
var _message_time := 0.0
var _menu: Control
var _playing := false

func _ready() -> void:
	size = get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_menu()

func _build_menu() -> void:
	_menu = ColorRect.new()
	_menu.color = Color(0.05, 0.08, 0.14, 0.72)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	center.add_child(box)
	var title := Label.new()
	title.text = "CAR DRIVE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 96)
	box.add_child(title)
	for item in [["Jogar", _play], ["Sair", func(): get_tree().quit()]]:
		var button := Button.new()
		button.text = item[0]
		button.custom_minimum_size = Vector2(420, 90)
		button.add_theme_font_size_override("font_size", 40)
		button.pressed.connect(item[1])
		box.add_child(button)

func _play() -> void:
	_menu.hide()
	_playing = true
	play_pressed.emit()

func open_menu() -> void:
	_menu.show()
	_playing = false
	_touches.clear()
	held.clear()

func show_message(text: String) -> void:
	_message = text
	_message_time = 3.0

func _buttons() -> Dictionary:
	var w := size.x
	var h := size.y
	return {
		"left": [Vector2(130, h - 130), 92.0, "<"],
		"right": [Vector2(340, h - 130), 92.0, ">"],
		"gas": [Vector2(w - 130, h - 150), 105.0, "ACEL"],
		"brake": [Vector2(w - 360, h - 110), 85.0, "FREIO"],
		"hand": [Vector2(w - 150, h - 385), 64.0, "DRIFT"],
		"reset": [Vector2(w / 2 - 70, h - 60), 42.0, "VIRAR"],
		"menu": [Vector2(w / 2 + 70, h - 60), 42.0, "MENU"],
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
	_message_time -= delta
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

func _text(pos: Vector2, text: String, font_size: int, color := Color.WHITE, centered := false) -> void:
	var font := ThemeDB.fallback_font
	if centered:
		pos.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, Color(0, 0, 0, 0.8))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _draw() -> void:
	if not _playing:
		return
	_text(Vector2(32, 52), "R$ %d    Missões: %d" % [missions.money, missions.completed], 34)
	_text(Vector2(32, 96), missions.title(), 30, Color(1, 0.85, 0.3))
	var target: Vector3 = missions.nearest()
	var info := "%d m" % car.global_position.distance_to(target)
	if missions.time_left > 0:
		info += "    %d s" % ceili(missions.time_left)
	_text(Vector2(32, 136), info, 30)
	_text(Vector2(size.x / 2, size.y - 130), "%d km/h" % roundi(absf(car.forward_speed()) * 3.6), 46, Color.WHITE, true)
	if _message_time > 0:
		_text(Vector2(size.x / 2, 250), _message, 48, Color.YELLOW, true)
	_arrow(target)
	_map(target)
	var buttons := _buttons()
	for id in buttons:
		var b: Array = buttons[id]
		draw_circle(b[0], b[1], Color(0, 0, 0, 0.6 if held.has(id) else 0.32))
		draw_arc(b[0], b[1], 0, TAU, 48, Color(1, 1, 1, 0.55), 3, true)
		var font_size := int(b[1] * (0.7 if id in ["left", "right"] else 0.33))
		_text(b[0] + Vector2(0, font_size * 0.35), b[2], font_size, Color.WHITE, true)

func _arrow(target: Vector3) -> void:
	var local := car.global_transform.affine_inverse() * target
	var angle := atan2(-local.x, local.z)
	draw_set_transform(Vector2(size.x / 2, 90), angle)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -48), Vector2(32, 30), Vector2(0, 12), Vector2(-32, 30)]), Color(0.13, 0.9, 0.45))
	draw_set_transform(Vector2.ZERO)

func _map(target: Vector3) -> void:
	var side := 240.0
	var origin := Vector2(size.x - side - 24, 24)
	var k := side / City.SIZE
	draw_rect(Rect2(origin, Vector2(side, side)), Color(0.12, 0.12, 0.14, 0.82))
	for r: Rect2 in city.buildings:
		draw_rect(Rect2(origin + r.position * k, r.size * k), Color(0.5, 0.52, 0.56, 0.9))
	for r: Rect2 in city.parks:
		draw_rect(Rect2(origin + r.position * k, r.size * k), Color(0.3, 0.6, 0.3, 0.9))
	for p: Vector3 in missions.targets:
		draw_circle(origin + Vector2(p.x, p.z) * k, 6, Color.YELLOW)
	draw_circle(origin + Vector2(target.x, target.z) * k, 7, Color(0.13, 0.9, 0.45))
	var pos := origin + Vector2(car.global_position.x, car.global_position.z) * k
	var f := car.global_transform.basis.z
	var dir := Vector2(f.x, f.z).normalized()
	var side_dir := dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([pos + dir * 11, pos - dir * 7 + side_dir * 7, pos - dir * 7 - side_dir * 7]), Color(1, 0.2, 0.2))
