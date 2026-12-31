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
var siren := false
var playing := false
var _beacons: Array[OmniLight3D] = []
var _flipped := 0.0
var _was_wet := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	state.load_game()
	sky = _child(Sky3D.new())
	city = _child(City.new())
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
	spawn(state.vehicle)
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
	apply_settings()
	menu.open("home")
	get_tree().paused = true

func _child(node: Node) -> Node:
	node.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(node)
	return node

## Troca o veículo do jogador.
func spawn(id: String, pos := SPAWN, yaw := 0.0) -> void:
	if is_instance_valid(car):
		state.integrity[car.id] = car.integrity
		remove_child(car)
		car.queue_free()
	car = Car.new()
	car.id = id
	_child(car)
	car.integrity = maxf(40.0, float(state.integrity.get(id, 100.0)))
	car.reset_to(pos, yaw)
	car.crashed.connect(_on_crash)
	effects.car = car
	camera.car = car
	missions.car = car
	for bot in traffic:
		bot.player = car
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
	_traffic([0, 8, 12, 18, 24][level])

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
	playing = true
	get_tree().paused = false
	menu.close()

func start_free() -> void:
	missions.clear()
	spawn(state.vehicle)
	_resume()
	hud.show_message("Modo livre: explore Porto Sul")

func start_mission(data: Dictionary) -> void:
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
	await get_tree().create_timer(2.2).timeout
	if playing and not missions.active():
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

func action(pressed: bool, held: bool) -> void:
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
	car.reset_to(Vector3(pos.x, 1.0, pos.z), atan2(f.x, f.z))

func _process(delta: float) -> void:
	var paused := get_tree().paused
	car.throttle = 1.0 if hud.held.has("gas") else 0.0
	car.braking = 1.0 if hud.held.has("brake") else 0.0
	car.steer_input = (1.0 if hud.held.has("left") else 0.0) - (1.0 if hud.held.has("right") else 0.0)
	car.handbrake = hud.held.has("hand")
	car.wet = sky.raining
	sky.update(0.0 if paused else delta, camera.global_position)
	scenery.set_night(sky.night)
	for light in car.lights:
		light.visible = sky.night > 0.6 or sky.raining
	for k in _beacons.size():
		_beacons[k].light_energy = 5.0 if siren and (Time.get_ticks_msec() / 180 + k) % 2 == 0 else 0.0
	missions.siren = siren
	sound.update(car, paused, siren, water.active, sky.raining)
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
