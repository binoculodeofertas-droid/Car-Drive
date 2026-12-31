extends ColorRect
## Telas: início, fases, missões, garagem, ajustes, pausa e resultado.

const Look := preload("res://scripts/theme.gd")
const Campaign := preload("res://scripts/data/campaign.gd")
const Vehicles := preload("res://scripts/data/vehicles.gd")
const Sky3D := preload("res://scripts/render/sky.gd")
const Quality := preload("res://scripts/render/quality.gd")
const Operations := preload("res://scripts/data/operations.gd")

var main: Node
var screen := "home"
var _box := VBoxContainer.new()
var _back := "home"
var _center := CenterContainer.new()

func _ready() -> void:
	theme = Look.ui_theme()
	color = Color(Look.INK, 0.8)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_center)
	_box.add_theme_constant_override("separation", 12)
	_center.add_child(_box)
	_fit()

## O pai é uma CanvasLayer, então o tamanho é ajustado aqui.
func _fit() -> void:
	size = get_viewport_rect().size
	# Na tela inicial os botões ficam à esquerda, com a cena 3D à direita.
	var home := screen == "home"
	_center.size = Vector2(size.x * 0.46, size.y) if home else size
	color = Color(Look.INK, 0.08 if home else 0.82)

func _process(_delta: float) -> void:
	_fit()

func close() -> void:
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(self, "modulate:a", 0.0, Look.FADE)
	tween.tween_callback(hide)

func open(name_of_screen: String) -> void:
	screen = name_of_screen
	if screen == "home":
		main.showroom()
	show()
	modulate.a = 0.0
	create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(self, "modulate:a", 1.0, Look.FADE)
	_clear()
	match screen:
		"home": _home()
		"phases": _phases()
		"operations": _operations()
		"garage": _garage()
		"settings": _settings()
		"pause": _pause()
		"lan": _lan()

func _clear() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()

func _label(text: String, font_size: int, color_of := Look.TEXT) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color_of)
	_box.add_child(label)

func _button(parent: Node, text: String, action: Callable, width := 520.0, height := 72.0, enabled := true) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, height)
	button.add_theme_font_size_override("font_size", 28 if width >= 400 else 22)
	button.disabled = not enabled
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_box.add_child(grid)
	return grid

func _home() -> void:
	_back = "home"
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(Color(0.04, 0.06, 0.1, 0.86), 26))
	_box.add_child(panel)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	panel.add_child(list)
	for row in [["PROTOCOLO", 34, Look.TEXT], ["CINZA", 54, Look.ACCENT], ["Porto Sul  •  %d créditos" % main.state.credits, 22, Look.MUTED]]:
		_label(row[0], row[1], row[2])
		var label := _box.get_child(_box.get_child_count() - 1)
		_box.remove_child(label)
		list.add_child(label)
	_button(list, "OPERAÇÕES", func(): open("operations"), 420.0, 50.0)
	_button(list, "Campanha", func(): open("phases"), 420.0, 50.0)
	_button(list, "Explorar a cidade", main.start_free, 420.0, 50.0)
	_button(list, "Garagem", func(): open("garage"), 420.0, 50.0)
	_button(list, "Configurações", func(): open("settings"), 420.0, 50.0)
	_button(list, "Jogo em rede local", func(): open("lan"), 420.0, 50.0)
	_button(list, "Sair", func(): get_tree().quit(), 420.0, 46.0)

func _operations() -> void:
	_back = "home"
	_label("Operações", 46, Look.ACCENT)
	_label("Difíceis, em várias etapas. Cada uma libera a próxima.", 22, Look.MUTED)
	var open_next := true
	for data: Dictionary in Operations.LIST:
		var done: bool = main.state.done.has(data.id)
		_button(_box, "%s%s  (+%d)\n%s" % ["✓ " if done else "", data.title, data.reward, data.about if open_next else "Conclua a operação anterior"],
			main.start_operation.bind(data), 1150.0, 110.0, open_next)
		var button: Button = _box.get_child(_box.get_child_count() - 1)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 22)
		open_next = done
	_button(_box, "Voltar", func(): open("home"))

func _lan() -> void:
	_label("JOGO LAN", 44, Look.ACCENT)
	_label("Todos devem estar na mesma rede Wi-Fi", 22, Look.MUTED)
	var address := LineEdit.new()
	address.text = "127.0.0.1"
	address.placeholder_text = "IP do celular host"
	address.custom_minimum_size = Vector2(520, 64)
	address.add_theme_font_size_override("font_size", 26)
	_box.add_child(address)
	_button(_box, "Criar host", main.host_lan)
	_button(_box, "Entrar no host", func(): main.join_lan(address.text))
	_button(_box, "Encerrar LAN", main.close_lan)
	_button(_box, "Música compartilhada: ligar ou desligar", main.toggle_shared_music)
	_button(_box, "Voltar", func(): open("home"))

func _phases() -> void:
	_label("Fases", 46, Look.ACCENT)
	_label("Conclua 6 missões para liberar a próxima fase", 22, Look.MUTED)
	var grid := _grid(3)
	for p in Campaign.PHASES.size():
		var open_phase: bool = main.state.unlocked(p)
		var text := "%d. %s\n%s" % [p + 1, Campaign.PHASES[p], "%d/10" % main.state.done_in_phase(p) if open_phase else "bloqueada"]
		_button(grid, text, _missions.bind(p), 380.0, 90.0, open_phase)
	_button(_box, "Voltar", func(): open("home"))

func _missions(phase: int) -> void:
	_clear()
	_label(Campaign.PHASES[phase], 40, Look.ACCENT)
	var grid := _grid(2)
	for i in Campaign.PER_PHASE:
		var data := Campaign.mission(phase, i)
		var mark := "✓ " if main.state.done.has(data.id) else ""
		_button(grid, "%s%d. %s  (+%d)" % [mark, i + 1, data.title, data.reward], main.start_mission.bind(data), 590.0, 82.0)
	_button(_box, "Voltar", func(): open("phases"))

func _garage() -> void:
	_label("Garagem  •  %d créditos" % main.state.credits, 40, Look.ACCENT)
	var classes := _grid(3)
	for id: String in Vehicles.CLASSES:
		var mark := "● " if main.state.operator == id else ""
		_button(classes, mark + id + "\n" + Vehicles.CLASSES[id].about, _choose_class.bind(id), 390.0, 90.0)
	var grid := _grid(3)
	for id: String in Vehicles.ORDER:
		var spec: Dictionary = Vehicles.SPECS[id]
		var owned: bool = id in main.state.owned
		var health := int(main.state.integrity.get(id, 100))
		var info := ("Integridade %d%%" % health) if owned else "Comprar: %d" % spec.price
		var mark := "● " if main.state.vehicle == id else ""
		_button(grid, "%s%s\n%s  •  %d km/h" % [mark, spec.name, info, int(spec.top * 3.6)], _choose_vehicle.bind(id), 390.0, 90.0, owned or main.state.credits >= spec.price)
	var current: String = main.state.vehicle
	var damage := 100 - int(main.state.integrity.get(current, 100))
	if damage > 0:
		_button(_box, "Reparar veículo (%d)" % mini(damage * 3, main.state.credits), func():
			main.state.credits -= mini(damage * 3, main.state.credits)
			main.state.integrity[current] = 100.0
			if main.car.id == current:
				main.car.repair()
			main.state.save()
			open("garage"))
	_button(_box, "Voltar", func(): open("home"))

func _choose_class(id: String) -> void:
	main.state.operator = id
	_choose_vehicle(Vehicles.CLASSES[id].vehicle)

func _choose_vehicle(id: String) -> void:
	if not id in main.state.owned and not main.state.buy(id):
		return
	main.state.vehicle = id
	main.spawn(id)
	main.state.save()
	open("garage")

func _cycle(key: String, values: Array) -> void:
	var at := 0
	for i in values.size():
		if str(values[i]) == str(main.state.settings[key]) or (values[i] is int and int(main.state.settings[key]) == values[i]):
			at = i
	main.state.settings[key] = values[(at + 1) % values.size()]
	main.state.save()
	main.apply_settings()
	open("settings")

func _settings() -> void:
	_label("Configurações", 44, Look.ACCENT)
	var s: Dictionary = main.state.settings
	var yes := func(v) -> String: return "Ligado" if v else "Desligado"
	var grid := _grid(2)
	for row in [
			["Gráficos: " + Quality.NAMES[int(s.quality)], "quality", [0, 1, 2, 3, 4]],
			["Limite de FPS: %d" % int(s.fps), "fps", [30, 45, 60]],
			["Período: " + Sky3D.TIMES[int(s.time)], "time", [0, 1, 2, 3]],
			["Chuva: " + yes.call(s.rain), "rain", [false, true]],
			["Volume: %d" % int(s.volume), "volume", [0, 2, 4, 6, 8, 10]],
			["Sensibilidade da câmera: %.1f" % float(s.sensitivity), "sensitivity", [0.5, 1.0, 1.5]],
			["Tremor da tela: " + yes.call(s.shake), "shake", [false, true]],
			["Mostrar FPS: " + yes.call(s.show_fps), "show_fps", [false, true]]]:
		_button(grid, row[0], _cycle.bind(row[1], row[2]), 520.0)
	_label("Pessoas: Microsoft Rocketbox (licença MIT, © 2020 Microsoft)", 18, Look.MUTED)
	# Crédito exigido pela licença CC BY 4.0 do cupê.
	_label("Cupê: \"Car Concept\", de Eric Chadwick, © 2024 Darmstadt Graphics Group GmbH — CC BY 4.0 (modificado)\ncreativecommons.org/licenses/by/4.0", 18, Look.MUTED)
	_button(_box, "Voltar", func(): open(_back))

func _pause() -> void:
	_back = "pause"
	_label("PAUSA", 64, Look.ACCENT)
	_button(_box, "Continuar", main.resume)
	_button(_box, "Configurações", func(): open("settings"))
	_button(_box, "Encerrar e voltar ao menu", main.quit_to_menu)

func result(success: bool, text: String, data: Dictionary) -> void:
	show()
	modulate.a = 1.0
	screen = "result"
	_clear()
	_label("MISSÃO CONCLUÍDA" if success else "MISSÃO FALHOU", 58, Look.GOOD if success else Look.DANGER)
	_label(text, 28)
	if data.get("type", "") == "OPERATION":
		if not success:
			_button(_box, "Tentar novamente", main.start_operation.bind(data))
		else:
			_button(_box, "Operações", func(): open("operations"))
	elif success and data.index + 1 < Campaign.PER_PHASE:
		_button(_box, "Próxima missão", main.start_mission.bind(Campaign.mission(data.phase, data.index + 1)))
	elif not success:
		_button(_box, "Tentar novamente", main.start_mission.bind(data))
	_button(_box, "Menu principal", main.quit_to_menu)
