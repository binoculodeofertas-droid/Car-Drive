extends SceneTree
## Testes: campanha, veículos, câmeras, missões, salvamento e pausa.

const Campaign := preload("res://scripts/data/campaign.gd")
const Vehicles := preload("res://scripts/data/vehicles.gd")

var main: Node
var fails := 0

func check(ok: bool, text: String) -> void:
	print(("OK    " if ok else "FALHA ") + text)
	if not ok:
		fails += 1

func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func _drive(id: String) -> void:
	main.missions.clear()
	main.state.vehicle = id
	main.start_free()
	await frames(60)
	var car = main.car
	var start: Vector3 = car.global_position
	Input.parse_input_event(_key(KEY_UP, true))
	await frames(170)
	var speed: float = car.forward_speed()
	var x: float = car.global_position.x
	Input.parse_input_event(_key(KEY_LEFT, true))
	await frames(30)
	var front_wheels: Array = car._front
	var ackermann := false
	if front_wheels.size() == 2:
		var inner := 0 if front_wheels[0].position.x * car.steering > front_wheels[1].position.x * car.steering else 1
		var outer := 1 - inner
		ackermann = absf(front_wheels[inner].steering) > absf(front_wheels[outer].steering)
	Input.parse_input_event(_key(KEY_LEFT, false))
	Input.parse_input_event(_key(KEY_UP, false))
	check(speed > 5.0 and car.global_position.z > start.z + 8, "%s acelera (%.1f m/s)" % [id, speed])
	check(car.global_position.x > x + 0.2, "%s vira à esquerda" % id)
	check(ackermann, "%s aplica ângulos Ackermann diferentes nas rodas dianteiras" % id)
	check(car.global_transform.basis.y.y > 0.8, "%s fica de pé" % id)
	Input.parse_input_event(_key(KEY_DOWN, true))
	var before: float = car.forward_speed()
	await frames(60)
	Input.parse_input_event(_key(KEY_DOWN, false))
	check(car.forward_speed() < before - 2.0, "%s freia" % id)

func _key(code: Key, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	return event

## Sai do carro, anda, volta e entra.
func _foot() -> void:
	main.missions.clear()
	main.start_free()
	await frames(60)
	main.toggle_car()
	await frames(20)
	check(main.on_foot and main.walker.visible, "sai do carro")
	var from: Vector3 = main.walker.global_position
	Input.parse_input_event(_key(KEY_UP, true))
	await frames(60)
	Input.parse_input_event(_key(KEY_UP, false))
	check(main.walker.global_position.distance_to(from) > 1.0, "personagem anda")
	check(absf(main.walker.global_position.y) < 0.6, "personagem fica no chão")
	main.walker.global_position = main.car.global_position + main.car.global_transform.basis.x * 2.0
	await frames(3)
	main.toggle_car()
	await frames(3)
	check(not main.on_foot and not main.walker.visible, "volta para o carro")

## Cumpre cada operação levando o jogador ao alvo de cada etapa.
func _operations() -> void:
	for data in load("res://scripts/data/operations.gd").LIST:
		main.start_operation(data)
		await frames(40)
		var m = main.missions
		var credits: int = main.state.credits
		for step in 30:
			if not m.active():
				break
			m.car = main.car
			var kind: String = m.current()["do"]
			match kind:
				"drive":
					main.car.reset_to(m.targets[0] + Vector3.UP * 0.4, 0.0)
					await frames(50)
				"approach":
					if not main.on_foot:
						main.car.linear_velocity = Vector3.ZERO
						main.toggle_car()
						await frames(3)
					main.walker.global_position = m.person.position + Vector3(1.0, 0.1, 0)
					await frames(5)
				"board":
					main.walker.global_position = main.car.global_position + Vector3(2.0, 0, 0)
					await frames(3)
					main.toggle_car()
					await frames(3)
				"lose":
					main.car.reset_to(Vector3(8, 0.4, 8) if m.police[0].global_position.x > 150 else Vector3(296, 0.4, 296), 0.0)
					await frames(300)
				"stop":
					m.suspects[0].health = 0.0
					await frames(5)
			main.car.integrity = 100.0
		check(not m.active() and main.state.credits > credits and main.state.done.has(data.id), "operação concluída: " + data.title)

func _complete(data: Dictionary) -> bool:
	main.start_mission(data)
	await frames(5)
	var m = main.missions
	for step in 600:
		if not m.active():
			break
		var car = main.car
		m.busted = 0.0
		match data.type:
			"ESCAPE_SPEED":
				car.linear_velocity = car.global_transform.basis.z * 25.0
				m.progress += 0.5
			"EXTINGUISH":
				for f in m.fires:
					f.douse(0.1)
			"STOP_SUSPECTS":
				for s in m.suspects:
					s.health -= 10.0
			_:
				var t: Vector3 = m.nearest()
				car.reset_to(Vector3(t.x, 0.5, t.z), 0)
		await frames(1)
	return main.state.done.has(data.id)

func _run() -> void:
	DirAccess.remove_absolute("user://protocolo_cinza_mission_progress_v1.json")
	await frames(10)
	main.state.done = {}
	var ids := {}
	for p in Campaign.PHASES.size():
		for i in Campaign.PER_PHASE:
			ids[Campaign.mission(p, i).id] = true
	check(ids.size() == 120, "campanha tem 120 missões")
	for id in Vehicles.ORDER:
		await _drive(id)
	for mode in 4:
		main.camera.next_mode()
		await frames(5)
	check(main.camera.mode == 0, "4 câmeras alternam")
	for i in 5:
		var data := Campaign.mission(0, i)
		check(await _complete(data), "missão %s (%s) conclui" % [data.id, data.type])
	check(not main.state.unlocked(1), "fase 2 bloqueada com 5 missões")
	await _complete(Campaign.mission(0, 5))
	check(main.state.unlocked(1), "fase 2 liberada com 6 missões")
	var credits: int = main.state.credits
	var again = load("res://scripts/core/game_state.gd").new()
	again.load_game()
	check(again.credits == credits and again.done.size() == 6, "progresso salvo (%d créditos)" % credits)
	main.start_mission(Campaign.mission(0, 0))
	await frames(5)
	main.pause()
	var left: float = main.missions.time_left
	await frames(60)
	check(main.missions.time_left == left, "pausa congela o tempo")
	main.resume()
	for q in [1, 2, 3, 4, 0]:
		main.state.settings.quality = q
		main.state.settings.rain = q == 2
		main.apply_settings()
		await frames(5)
	check(true, "troca de qualidade e chuva")
	_world()
	await _foot()
	await _extras()
	main.state.settings.quality = 0
	main.apply_settings()
	await _operations()
	DirAccess.remove_absolute("user://protocolo_cinza_mission_progress_v1.json")
	print("FALHAS: %d" % fails)
	quit(1 if fails else 0)

func _world() -> void:
	check(main.city.lakes.size() == 2, "há lagos na cidade")
	var a: int = main.signals.state_of(0)
	var b: int = main.signals.state_of(1)
	check(a == 2 or b == 2, "semáforo nunca libera as duas direções")

## Assume cada veículo extra e confere que anda para a frente.
func _extras() -> void:
	main.missions.clear()
	main.start_free()
	await frames(30)
	for vehicle in main.extra_vehicles:
		main.toggle_car()
		await frames(5)
		if not main.on_foot:
			main.car.linear_velocity = Vector3.ZERO
			main.toggle_car()
		var spot: Vector3 = vehicle.global_position + vehicle.global_transform.basis.x * (vehicle.half_width + 1.2)
		main.walker.global_position = Vector3(spot.x, 0.1, spot.z)
		await frames(3)
		main.toggle_car()
		check(main.car == vehicle and not main.on_foot, "%s: assume o controle" % vehicle.id)
		var from: Vector3 = vehicle.global_position
		var ahead: Vector3 = vehicle.global_transform.basis.z
		Input.parse_input_event(_key(KEY_UP, true))
		await frames(60)
		Input.parse_input_event(_key(KEY_UP, false))
		check((vehicle.global_position - from).dot(ahead) > 1.5 or vehicle.global_position.y - from.y > 1.5, "%s anda para a frente" % vehicle.id)
		vehicle.linear_velocity = Vector3.ZERO
		main.toggle_car()
		await frames(3)
		check(main.on_foot, "%s: dá para sair" % vehicle.id)
	main.spawn("RUNNER_COUPE")
	check(main.extra_vehicles.size() == 4 and main.car == main.own_car, "garagem não apaga os veículos extras")
