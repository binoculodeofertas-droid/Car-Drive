extends VehicleBody3D

signal entered
signal exited

var id := "MOTORCYCLE"
var kind := "motorcycle"
var integrity := 100.0
var nitro := 100.0
var rpm := 900.0
var gear := 1
var throttle := 0.0
var braking := 0.0
var steer_input := 0.0
var handbrake := false
var boosting := false
var wet := false
var night := false
var occupied := false
var skidding := false
var has_interior := false
var cockpit_offset := Vector3(0, 1.4, 0.2)
var half_length := 2.5
var half_width := 1.0
var door_side := 1.0
var lights: Array[SpotLight3D] = []
var body_parts: Array[Node3D] = []
var spec: Dictionary
var _visual: Node3D
var _engine_force := 0.0

func setup(vehicle_kind: String) -> void:
	kind = vehicle_kind
	id = {
		"motorcycle": "MOTORCYCLE",
		"plane": "AIRPLANE",
		"helicopter": "HELICOPTER",
		"boat": "BOAT"
	}[kind]
	spec = {
		"MOTORCYCLE": {"top": 55.0, "mass": 260.0, "accel": 13.0},
		"AIRPLANE": {"top": 95.0, "mass": 2300.0, "accel": 16.0},
		"HELICOPTER": {"top": 85.0, "mass": 1800.0, "accel": 14.0},
		"BOAT": {"top": 42.0, "mass": 1400.0, "accel": 7.0}
	}[id]
	mass = spec.mass
	linear_damp = 0.12
	angular_damp = 0.8
	_build_visual()
	_add_collision()
	_add_light()
	contact_monitor = true
	max_contacts_reported = 6

func _add_collision() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	match kind:
		"plane": box.size = Vector3(10.0, 2.5, 10.0)
		"helicopter": box.size = Vector3(4.0, 2.5, 8.0)
		"boat": box.size = Vector3(3.2, 1.2, 8.2)
		_: box.size = Vector3(0.9, 1.3, 2.4)
	shape.shape = box
	shape.position = Vector3(0, box.size.y / 2.0, 0)
	add_child(shape)
	var slick := PhysicsMaterial.new()
	slick.friction = 0.05
	physics_material_override = slick
	if kind == "motorcycle" or kind == "boat":
		axis_lock_angular_x = true
		axis_lock_angular_z = true

func _mat(color: Color, metallic := 0.0, roughness := 0.35) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	mat.clearcoat = 0.6
	mat.clearcoat_roughness = 0.16
	return mat

func _box(size: Vector3, color: Color, position: Vector3) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color)
	result.mesh = mesh
	result.position = position
	_visual.add_child(result)
	body_parts.append(result)
	return result

func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	match kind:
		"motorcycle":
			half_length = 1.2
			half_width = 0.5
			_box(Vector3(0.55, 0.28, 1.8), Color(0.12, 0.14, 0.18), Vector3(0, 0.55, 0))
			_box(Vector3(0.42, 0.72, 0.62), Color(0.12, 0.32, 0.72), Vector3(0, 1.05, -0.12))
			for z in [-0.78, 0.78]:
				var wheel := MeshInstance3D.new()
				var cylinder := CylinderMesh.new()
				cylinder.top_radius = 0.40
				cylinder.bottom_radius = 0.40
				cylinder.height = 0.16
				cylinder.material = _mat(Color(0.02, 0.02, 0.025), 0.0, 0.95)
				wheel.mesh = cylinder
				wheel.rotation.z = PI * 0.5
				wheel.position = Vector3(0, 0.42, z)
				_visual.add_child(wheel)
				body_parts.append(wheel)
		"plane":
			half_length = 5.0
			half_width = 5.0
			_box(Vector3(2.2, 1.5, 8.5), Color(0.88, 0.90, 0.92), Vector3(0, 1.8, 0))
			_box(Vector3(16.0, 0.16, 2.8), Color(0.82, 0.84, 0.88), Vector3(0, 1.9, 0.5))
			_box(Vector3(0.16, 3.0, 3.0), Color(0.82, 0.84, 0.88), Vector3(0, 3.0, -3.2))
		"helicopter":
			half_length = 4.0
			half_width = 2.0
			_box(Vector3(3.2, 2.0, 7.0), Color(0.18, 0.28, 0.20), Vector3(0, 1.5, 0))
			_box(Vector3(2.5, 1.0, 2.0), Color(0.10, 0.16, 0.22), Vector3(0, 2.1, 3.2))
			_box(Vector3(11.0, 0.10, 0.25), Color(0.08, 0.08, 0.09), Vector3(0, 3.2, 0))
			_box(Vector3(0.25, 0.20, 5.0), Color(0.10, 0.10, 0.11), Vector3(0, 0.75, -5.5))
		"boat":
			half_length = 4.2
			half_width = 1.6
			_box(Vector3(3.0, 0.55, 8.0), Color(0.92, 0.94, 0.95), Vector3(0, 0.45, 0))
			_box(Vector3(2.2, 0.85, 3.2), Color(0.08, 0.18, 0.30), Vector3(0, 1.05, -1.3))
			_box(Vector3(1.8, 0.58, 1.2), Color(0.06, 0.12, 0.16), Vector3(0, 1.85, -1.2))

func _add_light() -> void:
	var light := SpotLight3D.new()
	light.position = Vector3(0, 1.2, half_length)
	light.rotation = Vector3(-0.15, PI, 0)
	light.spot_range = 38.0
	light.spot_angle = 28.0
	light.light_energy = 5.0
	light.visible = false
	add_child(light)
	lights.append(light)

func set_occupied(value: bool) -> void:
	occupied = value
	if value:
		entered.emit()
	else:
		exited.emit()

func exit_position() -> Vector3:
	return global_position + global_transform.basis.x * door_side * (half_width + 1.2) + Vector3(0, 0.4, 0)

func reset_to(position: Vector3, yaw: float) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = Transform3D(Basis(Vector3.UP, yaw), position)
	reset_physics_interpolation()

func forward_speed() -> float:
	return linear_velocity.dot(global_transform.basis.z)

func lateral_speed() -> float:
	return linear_velocity.dot(global_transform.basis.x)

func repair() -> void:
	integrity = 100.0

func _physics_process(delta: float) -> void:
	steering = steer_input * 0.4
	if not occupied:
		linear_velocity = linear_velocity.move_toward(Vector3.ZERO, 0.8 * delta)
		angular_velocity = angular_velocity.move_toward(Vector3.ZERO, 1.2 * delta)
		return
	match kind:
		"boat":
			var forward := global_transform.basis.z
			apply_central_force(forward * throttle * spec.accel * mass)
			angular_velocity.y = steer_input * clampf(absf(forward_speed()) / 5.0, 0.2, 1.0) * 1.0
			linear_velocity *= 1.0 - delta * 0.08
		"plane":
			var forward := global_transform.basis.z
			apply_central_force(forward * throttle * spec.accel * mass)
			apply_central_force(global_transform.basis.y * (throttle * mass * 9.0 + clampf(linear_velocity.length() / 30.0, 0.0, 1.0) * mass * 4.0))
			apply_torque(global_transform.basis.y * steer_input * mass)
			apply_torque(global_transform.basis.x * -braking * mass * 0.75)
			linear_velocity *= 1.0 - delta * 0.012
		"helicopter":
			apply_central_force(Vector3.UP * (mass * 7.0 + throttle * mass * 7.0))
			var forward := global_transform.basis.z
			apply_central_force(forward * throttle * spec.accel * mass * 0.65)
			apply_torque(global_transform.basis.y * steer_input * mass)
			apply_torque(global_transform.basis.x * braking * mass * 0.6)
		_:
			var forward := global_transform.basis.z
			apply_central_force(forward * throttle * spec.accel * mass)
			angular_velocity.y = steer_input * clampf(forward_speed() / 6.0, -1.0, 1.0) * 1.7
			# Os pneus não deixam a moto deslizar de lado.
			linear_velocity -= global_transform.basis.x * lateral_speed() * minf(1.0, delta * 8.0)
			if braking > 0:
				linear_velocity = linear_velocity.move_toward(Vector3.ZERO, braking * 10.0 * delta)
			apply_central_force(-linear_velocity * 0.45)
	rpm = clampf(900.0 + absf(forward_speed()) * 140.0 + throttle * 2100.0, 900.0, 7000.0)
	gear = clampi(int(absf(forward_speed()) / 12.0) + 1, 1, 6)
