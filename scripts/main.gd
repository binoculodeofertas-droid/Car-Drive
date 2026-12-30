extends Node3D
## Junta cidade, carro, trânsito, missões, câmera, som, dia e noite.

const City := preload("res://scripts/city.gd")
const Car := preload("res://scripts/car.gd")
const Traffic := preload("res://scripts/traffic.gd")
const Missions := preload("res://scripts/missions.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Look := preload("res://scripts/theme.gd")
const Quality := preload("res://scripts/render/quality.gd")
const Scenery := preload("res://scripts/render/scenery.gd")
const Effects := preload("res://scripts/vfx/effects.gd")

const SAVE := "user://save.json"
const DAY_LENGTH := 420.0

var city: Node3D
var scenery: Node3D
var effects: Node3D
var quality: Node
var _shake := 0.0
var _money := 0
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
	scenery = Scenery.new()
	scenery.city = city
	add_child(scenery)
	effects = Effects.new()
	effects.car = car
	add_child(effects)
	quality = Quality.new()
	quality.sun = sun
	quality.changed.connect(effects.set_low)
	add_child(quality)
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
	hud.quality = quality
	missions.message.connect(hud.show_message)
	missions.progressed.connect(_on_progress)
	missions.start()
	_money = missions.money
	layer.add_child(hud)
	hud.play_pressed.connect(func(): get_tree().paused = false)
	hud.reset_pressed.connect(_unflip)
	process_mode = Node.PROCESS_MODE_ALWAYS
	for node in [city, car, missions, scenery, effects]:
		node.process_mode = Node.PROCESS_MODE_PAUSABLE
	camera.far = 600.0
	camera.fov = 68.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.tonemap_white = 1.6
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 120.0
	env.fog_depth_end = 450.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_opacity = 0.75
	sun.shadow_blur = 1.5
	add_child(sun)

func _daylight(delta: float) -> void:
	clock = fmod(clock + delta / DAY_LENGTH, 1.0)
	var height := sin(clock * TAU)
	var day := clampf(height * 2.5 + 0.5, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(height) * 3.0, 0.0, 1.0)
	sun.rotation = Vector3(-maxf(0.25, absf(height)) * 1.2, clock * TAU * 0.5, 0)
	sun.light_energy = lerpf(0.25, 0.85, day)
	sun.light_color = Color(0.55, 0.65, 1.0).lerp(Color(1.0, 0.9, 0.76), day).lerp(Color(1.0, 0.6, 0.35), dusk * 0.6)
	var top := Color(0.03, 0.05, 0.12).lerp(Color(0.25, 0.48, 0.85), day)
	var horizon := Color(0.1, 0.13, 0.24).lerp(Color(0.66, 0.79, 0.93), day).lerp(Color(0.95, 0.55, 0.35), dusk * 0.7)
	sky.sky_top_color = top
	sky.sky_horizon_color = horizon
	sky.ground_horizon_color = horizon
	sky.ground_bottom_color = top
	env.ambient_light_color = Color(0.48, 0.54, 0.8).lerp(Color(0.66, 0.68, 0.76), day)
	env.ambient_light_energy = 0.6
	env.fog_light_color = horizon
	if scenery:
		scenery.set_night(1.0 - day)
		for light in car.lights:
			light.visible = day < 0.35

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
		crash_sound.play()
		effects.sparks(car.global_position + car.global_transform.basis.z * 2.0 + Vector3.UP * 0.6)
		hud.flash(Look.DANGER, strength * 0.35)
		if quality.shake:
			_shake = strength * 0.7
		if strength > 0.45:
			_hit_stop())

func _hit_stop() -> void:
	Engine.time_scale = 0.08
	await get_tree().create_timer(0.07, true, false, true).timeout
	Engine.time_scale = 1.0

func _on_progress() -> void:
	if missions.money > _money:
		effects.shine(car.global_position + Vector3.UP)
		hud.flash(Look.GOOD, 0.22)
	_money = missions.money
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
		mat.albedo_color = Color(Look.GOOD, 0.3) if missions.type != Missions.COLLECT else Color(Look.ACCENT, 0.45)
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

	_follow(delta)
	if not paused:
		quality.watch(delta)

	var speed := absf(car.forward_speed())
	engine_sound.pitch_scale = 0.7 + speed / 22.0 + car.throttle * 0.15
	engine_sound.volume_db = -80.0 if paused else lerpf(-14.0, -4.0, car.throttle)
	skid_sound.volume_db = -8.0 if car.skidding and not paused else -80.0

	_flipped = _flipped + delta if car.global_transform.basis.y.y < 0.3 else 0.0
	if _flipped > 2.5 or car.global_position.y < -5:
		_unflip()
		_flipped = 0.0

func _follow(delta: float) -> void:
	var t := car.get_global_transform_interpolated()
	var forward := t.basis.z
	forward.y = 0
	forward = forward.normalized()
	var rush := clampf(absf(car.forward_speed()) / 40.0, 0.0, 1.0)
	var portrait := get_viewport().get_visible_rect().size.aspect() < 1.0
	var distance := (12.0 if portrait else 8.4) + rush * 2.2
	var look := t.origin + Vector3(0, 1.4, 0)
	var wanted := t.origin - forward * distance + Vector3(0, 3.8 + rush * 0.6, 0)
	var query := PhysicsRayQueryParameters3D.create(look, wanted, 1, [car.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit and hit.collider is StaticBody3D:
		wanted = hit.position.lerp(look, 0.1)
	camera.global_position = camera.global_position.lerp(wanted, 1.0 - exp(-8.0 * delta))
	camera.look_at(look + forward * 4.0)
	camera.fov = lerpf(camera.fov, 66.0 + rush * 14.0, 1.0 - exp(-4.0 * delta))
	_shake = move_toward(_shake, 0.0, delta * 2.0)
	camera.h_offset = randf_range(-_shake, _shake) * 0.35
	camera.v_offset = randf_range(-_shake, _shake) * 0.35
