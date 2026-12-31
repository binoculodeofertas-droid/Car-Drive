extends VehicleBody3D
## Veículo do jogador: suspensão por roda, câmbio automático, ABS, tração, nitro e danos.

signal crashed(strength: float, local_point: Vector3)

const Vehicles := preload("res://scripts/data/vehicles.gd")
const Bus := preload("res://scripts/vehicles/bus_body.gd")

var id := "RUNNER_COUPE"
var spec: Dictionary
var throttle := 0.0
var braking := 0.0
var steer_input := 0.0
var handbrake := false
var boosting := false
var wet := false

var integrity := 100.0
var nitro := 100.0
var rpm := 900.0
var gear := 1
var skidding := false
var half_length := 2.3
var has_interior := false
var cockpit_offset := Vector3(0.35, 1.45, 0.1)
var lights: Array[SpotLight3D] = []
var body_parts: Array[Node3D] = []

var _front: Array[VehicleWheel3D] = []
var _rear: Array[VehicleWheel3D] = []
var _last_velocity := Vector3.ZERO
var _shift_time := 0.0
var _hit_wait := 0.0
var _smoke: CPUParticles3D

func _ready() -> void:
	spec = Vehicles.SPECS[id]
	mass = spec.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.15, 0)
	var size := _build_bus() if id == "CITY_BUS" else _build_model()
	half_length = size.z / 2
	cockpit_offset = Vector3(size.x * 0.18, minf(size.y * 0.72, 2.4), size.z * (0.34 if size.z > 6 else 0.06))
	if id == "RUNNER_COUPE":
		has_interior = true
		cockpit_offset = Vector3(0.0, 0.98, 0.25)   # banco central do carro-conceito
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, size.y * 0.65, size.z)
	shape.shape = box
	shape.position = Vector3(0, size.y * 0.55, 0)
	add_child(shape)
	for side in [-0.65, 0.65]:
		var light := SpotLight3D.new()
		light.position = Vector3(side, 1.0, half_length)
		light.rotation = Vector3(-0.12, PI, 0)
		light.spot_range = 32.0
		light.spot_angle = 30.0
		light.light_energy = 4.0
		light.light_color = Color(1.0, 0.95, 0.82)
		light.visible = false
		add_child(light)
		lights.append(light)
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_hit)

func _wheel(pos: Vector3, radius: float, front: bool, visual: Node3D) -> void:
	var wheel := VehicleWheel3D.new()
	var rest := 0.2
	wheel.position = pos + Vector3(0, rest, 0)
	wheel.wheel_radius = radius
	wheel.wheel_rest_length = rest
	wheel.suspension_travel = 0.24
	wheel.suspension_stiffness = 48.0 if mass < 3000 else 38.0
	wheel.damping_compression = 2.4
	wheel.damping_relaxation = 3.6
	wheel.suspension_max_force = mass * 12.0
	wheel.wheel_friction_slip = spec.grip
	wheel.wheel_roll_influence = 0.12
	wheel.use_as_steering = false
	wheel.use_as_traction = not front
	wheel.add_child(visual)
	add_child(wheel)
	(_front if front else _rear).append(wheel)

func _build_model() -> Vector3:
	var model: Node3D = load("res://assets/%s.glb" % spec.model).instantiate()
	var k: float = spec.scale
	var size := Vector3.ZERO
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var visual := MeshInstance3D.new()
		visual.mesh = part.mesh
		visual.scale = Vector3.ONE * k
		if part.name.begins_with("wheel-front") or part.name.begins_with("wheel-back-"):
			# Rodas com o eixo na origem: o raio vem da própria malha.
			var radius: float = part.mesh.get_aabb().size.y * k / 2 if id != "CARGO_TRUCK" else 0.3 * k
			_wheel(part.position * k, radius, "front" in part.name, visual)
		else:
			visual.position = part.position * k
			add_child(visual)
			body_parts.append(visual)
			if part.name == "body":
				size = part.mesh.get_aabb().size * k
	model.free()
	return Vector3(size.x, size.y + 0.3, size.z)

func _build_bus() -> Vector3:
	var body := Bus.build()
	add_child(body)
	body_parts.append(body)
	for z in [3.1, -2.9]:
		for x in [-1.2, 1.2]:
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.55
			mesh.bottom_radius = 0.55
			mesh.height = 0.4
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("15171a")
			mat.roughness = 0.9
			mesh.material = mat
			var tire := MeshInstance3D.new()
			tire.mesh = mesh
			tire.rotation.z = PI / 2
			var holder := Node3D.new()
			holder.add_child(tire)
			_wheel(Vector3(x, 0.55, z), 0.55, z > 0, holder)
	return Vector3(2.7, 3.2, 9.6)

func forward_speed() -> float:
	return linear_velocity.dot(global_transform.basis.z)

func _gearbox(speed: float, delta: float) -> void:
	var count: int = spec.gears
	var band: float = spec.top / count
	_shift_time -= delta
	var wanted := clampi(int(absf(speed) / band) + 1, 1, count)
	# Histerese: só reduz com folga, para não ficar trocando na divisa.
	if wanted > gear or (wanted < gear and absf(speed) < (gear - 1) * band - 1.5):
		gear = wanted
		_shift_time = 0.18
	var inside := clampf((absf(speed) - (gear - 1) * band) / band, 0.0, 1.0)
	var target := lerpf(1100.0 if gear == 1 else 3200.0, 6800.0, inside)
	if throttle > 0 and absf(speed) < 2.0:
		target = 2600.0
	rpm = lerpf(rpm, target, 1.0 - exp(-10.0 * delta))

var night := false
var _lights: Node3D

func _update_lights() -> void:
	if _lights == null:
		_lights = load("res://scripts/vfx/car_lights.gd").new()
		_lights.half_length = half_length
		add_child(_lights)
	var turn := 0
	if absf(forward_speed()) < 14.0 and absf(steer_input) > 0.5:
		turn = 1 if steer_input > 0 else -1
	_lights.show_state(braking > 0 or handbrake, night, turn)

func _physics_process(delta: float) -> void:
	_update_lights()
	_hit_wait -= delta
	var speed := forward_speed()
	_gearbox(speed, delta)
	var top: float = spec.top
	var limit := lerpf(spec.turn, 0.13, clampf(absf(speed) / top, 0, 1))
	var steer_angle := move_toward(steering, steer_input * limit, delta * 2.3)
	steering = steer_angle
	_set_ackermann_steering(steer_angle)
	var health := lerpf(0.5, 1.0, integrity / 100.0)
	var per_wheel: float = mass * spec.accel / 2.0
	var grip: float = spec.grip * (0.62 if wet else 1.0)
	var use_nitro := boosting and nitro > 1.0 and throttle > 0
	nitro = clampf(nitro + delta * (-28.0 if use_nitro else 7.0), 0.0, 100.0)
	if use_nitro:
		top *= 1.25
		per_wheel *= 1.45
	engine_force = 0.0
	brake = 0.0
	var brake_power: float = mass / 30.0 * spec.brake
	if throttle > 0 and _shift_time <= 0:
		var curve := clampf(1.0 - pow(maxf(speed, 0.0) / (top * health), 3), 0.0, 1.0)
		engine_force = per_wheel * throttle * curve * health
	if braking > 0:
		if speed > 1.0:
			brake = brake_power * braking * (0.7 if wet else 1.0)
		else:
			engine_force = -per_wheel * 0.55 * braking * clampf(1.0 + speed / 12.0, 0, 1)
	if throttle == 0 and braking == 0:
		brake = brake_power * 0.13   # freio-motor
	var lateral := absf(linear_velocity.dot(global_transform.basis.x))
	skidding = lateral > 3.5
	var traction_limited := false
	var abs_limited := false
	for wheel in _front + _rear:
		var slip := grip
		if wheel in _rear:
			slip = grip * (0.38 if handbrake else 0.93)
		wheel.wheel_friction_slip = slip
		if not handbrake and wheel.get_skidinfo() < 0.5:
			traction_limited = traction_limited or throttle > 0.0
			abs_limited = abs_limited or braking > 0.0
	if traction_limited:
		engine_force *= 0.8
	if abs_limited:
		brake *= 0.8
	if handbrake:
		engine_force *= 0.5
		brake = brake_power * 0.27
	var drag := -linear_velocity * linear_velocity.length() * 0.0009 * mass / 2.0
	apply_central_force(drag - global_transform.basis.y * absf(speed) * mass * 0.05)
	_last_velocity = linear_velocity
	_damage_smoke()

func _set_ackermann_steering(angle: float) -> void:
	if _front.is_empty() or _rear.is_empty():
		return
	var front_z := 0.0
	var rear_z := 0.0
	for wheel in _front:
		front_z += wheel.position.z
	for wheel in _rear:
		rear_z += wheel.position.z
	var wheelbase := absf(front_z / _front.size() - rear_z / _rear.size())
	if absf(angle) < 0.0001 or wheelbase < 0.001:
		for wheel in _front:
			wheel.steering = angle
		return
	var turn_sign := signf(angle)
	var turn_radius := wheelbase / tan(absf(angle))
	for wheel in _front:
		var radius := maxf(0.1, turn_radius - turn_sign * wheel.position.x)
		wheel.steering = turn_sign * atan(wheelbase / radius)

func _on_hit(_body: Node) -> void:
	var change := _last_velocity - linear_velocity
	if change.length() < 3.0 or _hit_wait > 0:
		return
	_hit_wait = 0.4
	var strength := clampf(change.length() / 20.0, 0.1, 1.0)
	integrity = maxf(0.0, integrity - strength * 28.0)
	var local := global_transform.basis.inverse() * (-change.normalized()) * half_length
	_dent(local, strength)
	crashed.emit(strength, local)

## Amassa as peças do lado atingido.
func _dent(local: Vector3, strength: float) -> void:
	for part in body_parts:
		part.scale.z = maxf(part.scale.z * (1.0 - strength * 0.025), 0.1)
		part.rotation.y += signf(local.x) * strength * 0.012

func repair() -> void:
	integrity = 100.0
	var k: float = spec.scale
	for part in body_parts:
		part.scale = Vector3.ONE * k
		part.rotation = Vector3.ZERO

func _damage_smoke() -> void:
	if _smoke == null:
		_smoke = CPUParticles3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.0, 1.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.15, 0.15, 0.17, 0.5)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		quad.material = mat
		_smoke.mesh = quad
		_smoke.amount = 14
		_smoke.lifetime = 1.3
		_smoke.local_coords = false
		_smoke.direction = Vector3.UP
		_smoke.spread = 20.0
		_smoke.initial_velocity_min = 1.0
		_smoke.initial_velocity_max = 2.0
		_smoke.gravity = Vector3(0, 0.6, 0)
		_smoke.position = Vector3(0, 1.2, half_length * 0.7)
		_smoke.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_smoke)
	_smoke.emitting = integrity < 45.0

func reset_to(pos: Vector3, yaw: float) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	reset_physics_interpolation()
