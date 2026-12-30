extends Node3D
## Junta cidade, carro, trânsito, missões, câmera, som, dia e noite.

const City := preload("res://scripts/city.gd")
const Car := preload("res://scripts/car.gd")
const Traffic := preload("res://scripts/traffic.gd")
const Missions := preload("res://scripts/missions.gd")
const Hud := preload("res://scripts/hud.gd")

const SAVE := "user://save.json"
const DAY_LENGTH := 420.0

var city: Node3D
var car: VehicleBody3D
var missions: Node
var hud: Control
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var env := Environment.new()
var sky := ProceduralSkyMaterial.new()
var markers: Array[MeshInstance3D] = []
var engine_sound: AudioStreamPlayer
var skid_sound: AudioStreamPlayer
var crash_sound: AudioStreamPlayer
var clock := 0.25
var _flipped := 0.0

func _ready() -> void:
	_sky()
	city = City.new()
	add_child(city)
	car = Car.new()
	add_child(car)
	car.reset_to(Vector3(City.TILE / 2 - 3.6, 0.3, 24), 0)
	_traffic()
	missions = Missions.new()
	missions.car = car
	add_child(missions)
	_load()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.car = car
	hud.city = city
	hud.missions = missions
	missions.message.connect(hud.show_message)
	missions.progressed.connect(_on_progress)
	missions.start()
	layer.add_child(hud)
	hud.play_pressed.connect(func(): get_tree().paused = false)
	hud.reset_pressed.connect(_unflip)
	process_mode = Node.PROCESS_MODE_ALWAYS
	for node in [city, car, missions]:
		node.process_mode = Node.PROCESS_MODE_PAUSABLE
	camera.far = 600.0
	camera.fov = 68.0
	add_child(camera)
	camera.global_position = car.global_position + Vector3(0, 4, -9)
	camera.look_at(car.global_position + Vector3(0, 1.2, 0))
	_sounds()
	get_tree().paused = true

func _sky() -> void:
	var sky_resource := Sky.new()
	sky_resource.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.sky = sky_resource
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 120.0
	env.fog_depth_end = 450.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)

func _daylight(delta: float) -> void:
	clock = fmod(clock + delta / DAY_LENGTH, 1.0)
	var height := sin(clock * TAU)
	var day := clampf(height * 2.5 + 0.5, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(height) * 3.0, 0.0, 1.0)
	sun.rotation = Vector3(-maxf(0.25, absf(height)) * 1.2, clock * TAU * 0.5, 0)
	sun.light_energy = lerpf(0.12, 0.85, day)
	sun.light_color = Color(0.55, 0.65, 1.0).lerp(Color(1.0, 0.96, 0.9), day).lerp(Color(1.0, 0.6, 0.35), dusk * 0.6)
	var top := Color(0.03, 0.05, 0.12).lerp(Color(0.25, 0.48, 0.85), day)
	var horizon := Color(0.1, 0.13, 0.24).lerp(Color(0.66, 0.79, 0.93), day).lerp(Color(0.95, 0.55, 0.35), dusk * 0.7)
	sky.sky_top_color = top
	sky.sky_horizon_color = horizon
	sky.ground_horizon_color = horizon
	sky.ground_bottom_color = top
	env.ambient_light_color = Color(0.3, 0.35, 0.55).lerp(Color(0.72, 0.76, 0.85), day)
	env.ambient_light_energy = 0.6
	env.fog_light_color = horizon

func _traffic() -> void:
	var models := ["car_taxi", "car_police", "car_hatchback", "car_stationwagon"]
	var starts := []
	for j in range(1, City.BLOCKS + 1):
		starts.append([Vector2i(1, j), Vector2i(2, j)])
		starts.append([Vector2i(j, City.BLOCKS), Vector2i(j, City.BLOCKS - 1)])
		starts.append([Vector2i(City.BLOCKS - 1, j - 1), Vector2i(City.BLOCKS - 1, j)])
	var all := []
	for k in starts.size():
		var t := Traffic.new()
		t.model = models[k % models.size()]
		t.player = car
		t.setup(starts[k][0], starts[k][1], k + 1)
		t.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(t)
		all.append(t)
	for t in all:
		t.others = all

func _sounds() -> void:
	var make := func(path: String, loop: bool) -> AudioStreamPlayer:
		var player := AudioStreamPlayer.new()
		var stream: AudioStreamOggVorbis = load(path)
		stream.loop = loop
		player.stream = stream
		add_child(player)
		return player
	engine_sound = make.call("res://assets/audio/engine.ogg", true)
	skid_sound = make.call("res://assets/audio/skid.ogg", true)
	crash_sound = make.call("res://assets/audio/impact.ogg", false)
	engine_sound.play()
	skid_sound.volume_db = -80
	skid_sound.play()
	car.crashed.connect(func(strength: float):
		crash_sound.volume_db = linear_to_db(strength)
		crash_sound.play())

func _on_progress() -> void:
	for m in markers:
		m.queue_free()
	markers.clear()
	for p in missions.targets:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 2.2
		mesh.bottom_radius = 2.2
		mesh.height = 14.0
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.2, 1.0, 0.5, 0.35) if missions.type != Missions.COLLECT else Color(1.0, 0.85, 0.1, 0.45)
		mesh.material = mat
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = p + Vector3(0, 7, 0)
		add_child(node)
		markers.append(node)
	_save()

func _unflip() -> void:
	var f := car.global_transform.basis.z
	var pos := car.global_position
	car.reset_to(Vector3(pos.x, 0.6, pos.z), atan2(f.x, f.z))

func _load() -> void:
	if not FileAccess.file_exists(SAVE):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if data is Dictionary:
		missions.money = int(data.get("money", 0))
		missions.completed = int(data.get("completed", 0))

func _save() -> void:
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"money": missions.money, "completed": missions.completed}))

func _process(delta: float) -> void:
	var paused := get_tree().paused
	if not paused and not hud._playing:
		get_tree().paused = true
	car.throttle = 1.0 if hud.held.has("gas") else 0.0
	car.braking = 1.0 if hud.held.has("brake") else 0.0
	car.steer_input = (1.0 if hud.held.has("left") else 0.0) - (1.0 if hud.held.has("right") else 0.0)
	car.handbrake = hud.held.has("hand")
	_daylight(0.0 if paused else delta)

	var forward := car.global_transform.basis.z
	forward.y = 0
	forward = forward.normalized()
	var look := car.global_position + Vector3(0, 1.4, 0)
	var wanted := car.global_position - forward * 9.0 + Vector3(0, 4.2, 0)
	var query := PhysicsRayQueryParameters3D.create(look, wanted, 1, [car.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit and hit.collider is StaticBody3D:
		wanted = hit.position.lerp(look, 0.1)
	camera.global_position = camera.global_position.lerp(wanted, 1.0 - exp(-7.0 * delta))
	camera.look_at(look + forward * 4.0)

	var speed := absf(car.forward_speed())
	engine_sound.pitch_scale = 0.7 + speed / 22.0 + car.throttle * 0.15
	engine_sound.volume_db = -80.0 if paused else lerpf(-14.0, -4.0, car.throttle)
	skid_sound.volume_db = -8.0 if car.skidding and not paused else -80.0

	_flipped = _flipped + delta if car.global_transform.basis.y.y < 0.3 else 0.0
	if _flipped > 2.5 or car.global_position.y < -5:
		_unflip()
		_flipped = 0.0
