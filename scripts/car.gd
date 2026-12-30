extends VehicleBody3D
## Carro do jogador: suspensão, direção sensível à velocidade, freio de mão e batidas.

signal crashed(strength: float)

var lights: Array[SpotLight3D] = []

const SCALE := 5.0
const TOP_SPEED := 42.0   # m/s, cerca de 150 km/h

var throttle := 0.0
var braking := 0.0
var steer_input := 0.0
var handbrake := false
var skidding := false

var _front: Array[VehicleWheel3D] = []
var _rear: Array[VehicleWheel3D] = []
var _last_velocity := Vector3.ZERO

func _ready() -> void:
	mass = 900.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.1, 0)
	var model: Node3D = load("res://assets/city/car_sedan.gltf").instantiate()
	var parts := model.find_children("*", "MeshInstance3D", true, false)
	for part: MeshInstance3D in parts:
		var visual := MeshInstance3D.new()
		visual.mesh = part.mesh
		visual.scale = Vector3.ONE * SCALE
		if "wheel" in part.name:
			var front := "front" in part.name
			var wheel := VehicleWheel3D.new()
			var rest := 0.18
			wheel.position = part.position * SCALE + Vector3(0, rest, 0)
			wheel.wheel_radius = 0.41
			wheel.wheel_rest_length = rest
			wheel.suspension_travel = 0.22
			wheel.suspension_stiffness = 45.0
			wheel.damping_compression = 2.3
			wheel.damping_relaxation = 3.5
			wheel.suspension_max_force = 12000.0
			wheel.wheel_friction_slip = 3.0 if front else 2.8
			wheel.wheel_roll_influence = 0.15
			wheel.use_as_steering = front
			wheel.use_as_traction = not front
			wheel.add_child(visual)
			add_child(wheel)
			(_front if front else _rear).append(wheel)
		else:
			add_child(visual)
	model.free()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.0, 4.6)
	shape.shape = box
	shape.position = Vector3(0, 0.65, 0)
	add_child(shape)
	for side in [-0.65, 0.65]:
		var light := SpotLight3D.new()
		light.position = Vector3(side, 0.8, 2.3)
		light.rotation = Vector3(-0.12, PI, 0)
		light.spot_range = 32.0
		light.light_energy = 4.0
		light.spot_angle = 30.0
		light.light_color = Color(1.0, 0.95, 0.82)
		light.visible = false
		add_child(light)
		lights.append(light)
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_hit)

func forward_speed() -> float:
	return linear_velocity.dot(global_transform.basis.z)

func _physics_process(delta: float) -> void:
	var speed := forward_speed()
	var limit := lerpf(0.55, 0.13, clampf(absf(speed) / TOP_SPEED, 0, 1))
	steering = move_toward(steering, steer_input * limit, delta * 2.2)
	engine_force = 0.0
	brake = 0.0
	if throttle > 0:
		engine_force = 3400.0 * throttle * clampf(1.0 - speed / TOP_SPEED, 0, 1)
	if braking > 0:
		if speed > 1.0:
			brake = 30.0 * braking
		else:
			engine_force = -1900.0 * braking * clampf(1.0 + speed / 12.0, 0, 1)
	if throttle == 0 and braking == 0:
		brake = 4.0
	for wheel in _rear:
		wheel.wheel_friction_slip = 1.1 if handbrake else 2.8
	if handbrake:
		engine_force *= 0.5
		brake = 8.0
	apply_central_force(-global_transform.basis.y * absf(speed) * 40.0)   # aderência
	var lateral := absf(linear_velocity.dot(global_transform.basis.x))
	skidding = lateral > 3.5
	_last_velocity = linear_velocity

func _on_hit(_body: Node) -> void:
	var change := (_last_velocity - linear_velocity).length()
	if change > 3.0:
		crashed.emit(clampf(change / 20.0, 0.1, 1.0))

func reset_to(pos: Vector3, yaw: float) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	reset_physics_interpolation()
