extends Node3D
## Liga mundo, veículo, missões, câmera, som, clima e telas.

const City := preload("res://scripts/world/city.gd")
const Traffic := preload("res://scripts/world/traffic.gd")
const Car := preload("res://scripts/vehicles/car.gd")
const Missions := preload("res://scripts/core/missions.gd")
const GameState := preload("res://scripts/core/game_state.gd")
const Vehicles := preload("res://scripts/data/vehicles.gd")
const Campaign := preload("res://scripts/data/campaign.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Menu := preload("res://scripts/ui/menu.gd")
const Look := preload("res://scripts/theme.gd")
const Quality := preload("res://scripts/render/quality.gd")
const Scenery := preload("res://scripts/render/scenery.gd")
const Sky3D := preload("res://scripts/render/sky.gd")
const Effects := preload("res://scripts/vfx/effects.gd")
const Water := preload("res://scripts/vfx/water.gd")
const Sound := preload("res://scripts/audio/audio.gd")
const Rig := preload("res://scripts/camera/rig.gd")
const Player := preload("res://scripts/people/player.gd")
const Crowd := preload("res://scripts/people/crowd.gd")
const Signals := preload("res://scripts/world/signals.gd")
const Cockpit := preload("res://scripts/vehicles/cockpit.gd")
const Human := preload("res://scripts/people/human.gd")
const EnterableVehicle := preload("res://scripts/vehicles/enterable_vehicle.gd")
const LanManager := preload("res://scripts/core/lan_manager.gd")
const SharedMusic := preload("res://scripts/core/shared_music.gd")

const SPAWN := Vector3(4.4, 0.4, 24)

var state := GameState.new()
var city: Node3D
var scenery: Node3D
var sky: Node3D
var effects: Node3D
var water: Node3D
var sound: Node
var quality: Node
var camera: Camera3D
var missions: Node3D
var hud: Control
var menu: Control
var car: VehicleBody3D
var traffic: Array = []
var markers: Array[MeshInstance3D] = []
var walker: CharacterBody3D
var crowd: Node3D
var cockpit: Node3D
var signals: Node3D
var on_foot := false
var _session := 0
var siren := false
var playing := false
var _beacons: Array[OmniLight3D] = []
var _flipped := 0.0
var _was_wet := false
var own_car: VehicleBody3D   # o carro da garagem; "car" é o veículo em uso
var extra_vehicles: Array = []
var lan: Node
var shared_music: Node
var remote_players: Dictionary = {}
var _lan_status := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	state.load_game()
	sky = _child(Sky3D.new())
	city = _child(City.new())
	signals = _child(Signals.new())
	scenery = Scenery.new()
	scenery.city = city
	_child(scenery)
	effects = _child(Effects.new())
	water = _child(Water.new())
	sound = _child(Sound.new())
	camera = _child(Rig.new())
	quality = Quality.new()
	quality.state = state
	quality.sun = sky.sun
	quality.changed.connect(_on_quality)
	_child(quality)
	missions = Missions.new()
	missions.state = state
	_child(missions)
	walker = _child(Player.new())
	missions.walker = walker
	crowd = Crowd.new()
	crowd.city = city
	_child(crowd)
	spawn(state.vehicle)
	_in_car()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(hud)
	menu = Menu.new()
	menu.main = self
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(menu)
	missions.message.connect(hud.show_message)
	missions.progressed.connect(_on_progress)
	missions.ended.connect(_on_ended)
	lan = LanManager.new()
	lan.network_status.connect(_on_lan_status)
	lan.remote_player_moved.connect(_on_remote_player_moved)
	lan.remote_player_connected.connect(_on_remote_player_connected)
	lan.remote_player_disconnected.connect(_on_remote_player_disconnected)
	lan.remote_music_changed.connect(_on_remote_music_changed)
	_child(lan)
	shared_music = SharedMusic.new()
	_child(shared_music)
	_spawn_extra_world()
	apply_settings()
	get_tree().paused = true
	menu.open("home")

func _child(node: Node) -> Node:
	node.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(node)
	return node

## Troca o veículo do jogador.
func spawn(id: String, pos := SPAWN, yaw := 0.0) -> void:
	_in_car()
	cockpit = null
	if car is EnterableVehicle:
		car.set_occupied(false)
	if is_instance_valid(own_car):
		state.integrity[own_car.id] = own_car.integrity
		remove_child(own_car)
		own_car.queue_free()
	car = Car.new()
	own_car = car
	car.id = id
	_child(car)
	car.integrity = maxf(40.0, float(state.integrity.get(id, 100.0)))
	car.reset_to(pos, yaw)
	car.crashed.connect(_on_crash)
	effects.car = car
	camera.car = car
	crowd.vehicle = car
	crowd.focus = car
	missions.car = car
	for bot in traffic:
		bot.player = car
		bot.signals = signals
	siren = false
	water.active = false
	_beacons.clear()
	if id == "POLICE_SUV":
		for k in 2:
			var light := OmniLight3D.new()
			light.light_color = Color(1, 0.15, 0.2) if k == 0 else Color(0.2, 0.35, 1)
			light.position = Vector3(-0.6 + k * 1.2, 2.6, 0)
			light.omni_range = 11.0
			light.light_energy = 0.0
			car.add_child(light)
			_beacons.append(light)
	camera.snap()

## Moto e lancha na cidade; avião e helicóptero no campo de pouso.
func _spawn_extra_world() -> void:
	var field: Vector3 = city.airfield_center()
	var lake: Rect2 = city.lakes[0]
	var places := {
		"motorcycle": Vector3(8.6, 0.1, 30),
		"boat": Vector3(lake.get_center().x + 10.0, 0.1, lake.get_center().y),
		"plane": field + Vector3(-7, 0.1, 0),
		"helicopter": field + Vector3(10, 0.1, 0),
	}
	for kind: String in places:
		var vehicle := EnterableVehicle.new()
		vehicle.setup(kind)
		_child(vehicle)
		vehicle.reset_to(places[kind], 0.0)
		extra_vehicles.append(vehicle)

## Passa o controle, a câmera e os sistemas para outro veículo.
func _use(vehicle: VehicleBody3D) -> void:
	if is_instance_valid(cockpit):
		cockpit.queue_free()
	cockpit = null
	if car is EnterableVehicle and car != vehicle:
		car.set_occupied(false)
	car = vehicle
	if car is EnterableVehicle:
		car.set_occupied(true)
	effects.car = car
	camera.car = car
	crowd.vehicle = car
	missions.car = car
	for bot in traffic:
		bot.player = car

func _on_lan_status(text: String) -> void:
	_lan_status = text
	hud.show_message(text)

func host_lan() -> void:
	if lan:
		lan.host_game()

func join_lan(address := "127.0.0.1") -> void:
	if lan:
		lan.join_game(address)

func close_lan() -> void:
	if lan:
		lan.close_game()

func toggle_shared_music() -> void:
	if shared_music:
		shared_music.toggle()
		if lan:
			lan.broadcast_music(shared_music.playing)

func _on_remote_music_changed(playing: bool) -> void:
	if shared_music:
		shared_music.set_playing(playing)

func _spawn_remote_player(peer_id: int) -> Node3D:
	if remote_players.has(peer_id):
		return remote_players[peer_id]
	var remote := Human.new()
	remote.model = Human.CIVILIANS[absi(peer_id) % Human.CIVILIANS.size()]
	_child(remote)
	remote_players[peer_id] = remote
	return remote

func _on_remote_player_moved(peer_id: int, position: Vector3, yaw: float) -> void:
	if peer_id == multiplayer.get_unique_id():
		return
	var remote := _spawn_remote_player(peer_id)
	remote.play("walk" if remote.global_position.distance_to(position) > 0.15 else "idle")
	remote.global_position = remote.global_position.lerp(position, 0.55)
	remote.rotation.y = lerp_angle(remote.rotation.y, yaw, 0.55)

func _on_remote_player_connected(_peer_id: int) -> void:
	pass

func _on_remote_player_disconnected(peer_id: int) -> void:
	if remote_players.has(peer_id):
		remote_players[peer_id].queue_free()
		remote_players.erase(peer_id)

func _traffic(count: int) -> void:
	if traffic.size() == count:
		return
	for bot in traffic:
		bot.queue_free()
	traffic.clear()
	var models := ["sedan_taxi", "sedan_civil", "suv_rally", "sedan_luxury", "muscle_car", "ambulance"]
	for k in count:
		var bot := Traffic.new()
		bot.model = models[k % models.size()]
		bot.player = car
		var row := 1 + (k / 2) % City.BLOCKS
		var from := Vector2i(1 + (k % 2) * 3, row)
		bot.setup(from, from + Vector2i(1, 0), k + 1)
		_child(bot)
		traffic.append(bot)
	for bot in traffic:
		bot.others = traffic

func _on_quality(level: int) -> void:
	effects.set_low(level <= 1)
	sky.env.glow_enabled = level >= 3
	_traffic([0, 8, 12, 18, 24][level])
	crowd.populate([0, 10, 16, 26, 36][level])

func apply_settings() -> void:
	quality.apply()
	sound.set_volume(int(state.settings.volume))
	sky.choice = int(state.settings.time)
	sky.raining = bool(state.settings.rain)
	camera.sensitivity = float(state.settings.sensitivity)
	city.set_wet(sky.raining)
	_was_wet = sky.raining
	sky.update(0.0, camera.global_position)

func _resume() -> void:
	_session += int(not playing and menu.screen != "pause" and menu.screen != "settings")
	if not on_foot:
		walker.visible = false
		walker.human.process_mode = Node.PROCESS_MODE_INHERIT
	camera.snap()
	playing = true
	get_tree().paused = false
	menu.close()

func start_operation(data: Dictionary) -> void:
	_session += 1
	var mission := data.duplicate(true)
	mission.merge({"type": "OPERATION", "level": 1.0, "phase": 0, "index": 0, "class": ""})
	spawn(state.vehicle)
	car.integrity = 100.0
	_resume()
	missions.start(mission)

## Vitrine do menu: o personagem ao lado do carro escolhido.
func showroom() -> void:
	_in_car()
	var basis := car.global_transform.basis
	var at := car.global_position
	var side := basis.x.normalized()
	var front := basis.z.normalized()
	walker.visible = true
	walker.global_position = Vector3(at.x, 0.02, at.z) + side * (car.half_length * 0.2 + 1.7) + front * 1.2
	walker.rotation.y = atan2(front.x + side.x * 0.6, front.z + side.z * 0.6)
	walker.reset_physics_interpolation()
	walker.human.process_mode = Node.PROCESS_MODE_ALWAYS
	var span: float = 3.4 + car.half_length
	camera.global_position = at + front * span + side * span * 0.95 + Vector3.UP * 1.0
	var aim := at + side * 0.4 - front * 0.2 + Vector3.UP * 0.55
	camera.look_at(aim)
	# Desloca o enquadramento para a direita, fora do painel do menu.
	camera.look_at(aim - camera.global_transform.basis.x * 2.3)
	camera.fov = 48.0

func start_free() -> void:
	_session += 1
	missions.clear()
	spawn(state.vehicle)
	_resume()
	hud.show_message("Modo livre: explore Porto Sul")

func start_mission(data: Dictionary) -> void:
	_session += 1
	var id: String = state.vehicle
	if data["class"] != "":
		state.operator = data["class"]
		id = Vehicles.CLASSES[data["class"]].vehicle
		state.vehicle = id
	spawn(id)
	_resume()
	missions.start(data)

func pause() -> void:
	if not playing:
		return
	playing = false
	get_tree().paused = true
	hud.release()
	menu.open("pause")

func resume() -> void:
	_resume()

func quit_to_menu() -> void:
	missions.clear()
	playing = false
	state.integrity[car.id] = car.integrity
	state.save()
	menu.open("home")

func _on_ended(success: bool, _value: int) -> void:
	var data: Dictionary = missions.data.duplicate()
	if success:
		effects.shine(car.global_position + Vector3.UP * 2)
		hud.flash(Look.GOOD, 0.22)
	state.integrity[car.id] = car.integrity
	state.save()
	var session := _session
	await get_tree().create_timer(2.2).timeout
	# Se o jogador já começou outra coisa, não mostra o resultado antigo.
	if session == _session and playing and not missions.active():
		playing = false
		get_tree().paused = true
		hud.release()
		menu.result(success, hud.last_message, hud.last_mission)

func _on_crash(strength: float, local: Vector3) -> void:
	sound.hit(strength)
	effects.sparks(car.global_position + car.global_transform.basis * local + Vector3.UP * 0.6)
	hud.flash(Look.DANGER, strength * 0.35)
	if state.settings.shake:
		camera.shake = strength * 0.7
	if strength > 0.45:
		_debris(local)
		Engine.time_scale = 0.08
		await get_tree().create_timer(0.07, true, false, true).timeout
		Engine.time_scale = 1.0

## Peça que se solta numa batida forte.
func _debris(local: Vector3) -> void:
	var piece := RigidBody3D.new()
	piece.mass = 8.0
	var visual: Node3D = load("res://assets/vehicles/%s.glb" % ["debris-bumper", "debris-door", "debris-tire"][randi() % 3]).instantiate()
	visual.scale = Vector3.ONE * 1.6
	piece.add_child(visual)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 0.3, 0.5)
	shape.shape = box
	piece.add_child(shape)
	_child(piece)
	piece.global_position = car.global_position + car.global_transform.basis * (local * 1.3) + Vector3.UP * 1.4
	piece.linear_velocity = car.linear_velocity * 0.6 + Vector3(randf_range(-3, 3), 4, randf_range(-3, 3))
	piece.angular_velocity = Vector3(randf() * 8, randf() * 8, randf() * 8)
	get_tree().create_timer(6.0, false).timeout.connect(piece.queue_free)

func _on_progress() -> void:
	if missions.active():
		hud.last_mission = missions.data
	for m in markers:
		m.queue_free()
	markers.clear()
	for p: Vector3 in missions.targets:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 2.4
		mesh.bottom_radius = 2.4
		mesh.height = 14.0
		mesh.cap_top = false
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(Look.GOOD, 0.22)
		mesh.material = mat
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = p + Vector3(0, 7, 0)
		add_child(node)
		markers.append(node)

## Veículo mais próximo do personagem que dá para assumir (ou null).
func boardable() -> VehicleBody3D:
	var best: VehicleBody3D = null
	var room := 1.8
	for vehicle: VehicleBody3D in [own_car] + extra_vehicles:
		var gap: float = walker.global_position.distance_to(vehicle.global_position) - vehicle.half_length
		if gap < room:
			best = vehicle
			room = gap
	return best

func near_car() -> bool:
	return boardable() != null

func can_exit() -> bool:
	return not on_foot and car.linear_velocity.length() < 2.0

## Entra ou sai do carro.
func toggle_car() -> void:
	if on_foot:
		var vehicle := boardable()
		if vehicle:
			_use(vehicle)
			_in_car()
			camera.snap()
	elif can_exit():
		var basis := car.global_transform.basis
		var side := Vector3(basis.x.x, 0, basis.x.z).normalized()
		var from := car.global_position + Vector3.UP
		var spot := from + side * 2.0
		# Se a porta do motorista estiver bloqueada, desce pelo outro lado.
		var query := PhysicsRayQueryParameters3D.create(from, spot, 1, [car.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(query):
			spot = from - side * 2.0
		if car is EnterableVehicle:
			car.set_occupied(false)
			if car.kind == "boat":
				spot = city.shore(car.global_position)
		on_foot = true
		missions.on_foot = true
		car.throttle = 0.0
		car.braking = 1.0
		walker.process_mode = Node.PROCESS_MODE_PAUSABLE
		walker.visible = true
		walker.collision_layer = 2
		walker.collision_mask = 1
		walker.place(Vector3(spot.x, 0.1, spot.z), atan2(basis.z.x, basis.z.z))
		camera.walker = walker
		crowd.focus = walker
		siren = false
		water.active = false
		hud.release()
		camera.snap()

func _in_car() -> void:
	on_foot = false
	if missions:
		missions.on_foot = false
	walker.visible = false
	walker.collision_layer = 0
	walker.collision_mask = 0
	walker.process_mode = Node.PROCESS_MODE_DISABLED
	camera.walker = null
	if is_instance_valid(car):
		crowd.focus = car

func action(pressed: bool, held: bool) -> void:
	if on_foot:
		return
	match car.id:
		"POLICE_SUV":
			if pressed:
				siren = not siren
		"RUNNER_COUPE":
			car.boosting = held
		"FIRE_TRUCK":
			water.active = held

func unflip() -> void:
	var f := car.global_transform.basis.z
	var pos := car.global_position
	car.reset_to(Vector3(clampf(pos.x, 8.0, City.SIZE - 8.0), 1.0, clampf(pos.z, 8.0, City.SIZE - 8.0)), atan2(f.x, f.z))

func _process(delta: float) -> void:
	var paused := get_tree().paused
	var steer := (1.0 if hud.held.has("left") else 0.0) - (1.0 if hud.held.has("right") else 0.0)
	var forward := 1.0 if hud.held.has("gas") else 0.0
	var back := 1.0 if hud.held.has("brake") else 0.0
	if on_foot:
		walker.walk = forward - back
		walker.turn = steer
		walker.running = hud.held.has("hand")
		car.throttle = 0.0
		car.braking = 1.0
		car.steer_input = 0.0
		car.handbrake = true
	else:
		car.throttle = forward
		car.braking = back
		car.steer_input = steer
		car.handbrake = hud.held.has("hand")
	if lan:
		var me: Node3D = walker if on_foot else car
		lan.set_local_state(me.global_position, me.rotation.y)
	car.wet = sky.raining
	sky.update(0.0 if paused else delta, camera.global_position)
	scenery.set_night(sky.night)
	var dark: bool = sky.night > 0.6 or sky.raining
	for light in car.lights:
		light.visible = dark
	car.night = dark
	for bot in traffic:
		bot.night = dark
	for k in _beacons.size():
		_beacons[k].light_energy = 5.0 if siren and (Time.get_ticks_msec() / 180 + k) % 2 == 0 else 0.0
	missions.siren = siren
	sound.update(car, paused, siren, water.active, sky.raining)
	if camera.mode == 2 and not on_foot:
		if not is_instance_valid(cockpit):
			cockpit = Cockpit.new()
			cockpit.car = car
			car.add_child(cockpit)
		cockpit.visible = true
		cockpit.update()
	elif is_instance_valid(cockpit):
		cockpit.visible = false
	if paused:
		return
	water.spray(car, missions.fires, delta)
	quality.watch(delta)
	_flipped = _flipped + delta if car.global_transform.basis.y.y < 0.3 else 0.0
	if _flipped > 2.5 or car.global_position.y < -5:
		unflip()
		_flipped = 0.0

func _notification(what: int) -> void:
	# Botão voltar do Android e app em segundo plano pausam o jogo.
	if what in [NOTIFICATION_WM_GO_BACK_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and is_instance_valid(menu):
		pause()
