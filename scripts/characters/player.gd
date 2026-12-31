extends CharacterBody3D

signal entered_vehicle(vehicle: VehicleBody3D)
signal exited_vehicle

const WALK_SPEED := 4.2
const RUN_SPEED := 7.4
const ENTER_DISTANCE := 4.2

var vehicle: VehicleBody3D
var in_vehicle := true
var _visual: Node3D
var _yaw := 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.72
	shape.shape = capsule
	shape.position = Vector3(0, 0.94, 0)
	add_child(shape)
	_build_visual()
	visible = false
	set_physics_process(false)

func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.32
	body_mesh.height = 1.72
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.16, 0.24, 0.36)
	body_mat.roughness = 0.62
	body_mat.metallic = 0.08
	body_mesh.material = body_mat
	body.mesh = body_mesh
	body.position = Vector3(0, 0.94, 0)
	_visual.add_child(body)
	var jacket := MeshInstance3D.new()
	var jacket_mesh := BoxMesh.new()
	jacket_mesh.size = Vector3(0.72, 0.46, 0.32)
	jacket_mesh.material = body_mat
	jacket.mesh = jacket_mesh
	jacket.position = Vector3(0, 1.18, -0.02)
	_visual.add_child(jacket)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.20
	head_mesh.height = 0.40
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.74, 0.56, 0.43)
	head_mesh.material = skin
	head.mesh = head_mesh
	head.position = Vector3(0, 1.88, 0)
	_visual.add_child(head)

func attach_vehicle(value: VehicleBody3D) -> void:
	vehicle = value
	in_vehicle = true
	visible = false
	set_physics_process(false)
	if vehicle and vehicle.has_method("set_occupied"):
		vehicle.set_occupied(true)

func exit_vehicle() -> void:
	if not is_instance_valid(vehicle) or not in_vehicle:
		return
	in_vehicle = false
	visible = true
	set_physics_process(true)
	global_position = vehicle.exit_position() if vehicle.has_method("exit_position") else vehicle.global_position + vehicle.global_transform.basis.x * 2.5
	_yaw = vehicle.rotation.y
	rotation.y = _yaw
	if vehicle.has_method("set_occupied"):
		vehicle.set_occupied(false)
	exited_vehicle.emit()

func try_enter(candidates: Array) -> bool:
	if in_vehicle:
		return false
	var best: VehicleBody3D = null
	var best_distance := ENTER_DISTANCE
	for candidate in candidates:
		if not is_instance_valid(candidate) or not (candidate is VehicleBody3D):
			continue
		var distance := global_position.distance_to(candidate.global_position)
		if distance < best_distance:
			best = candidate
			best_distance = distance
	if best == null:
		return false
	vehicle = best
	in_vehicle = true
	visible = false
	set_physics_process(false)
	if vehicle.has_method("set_occupied"):
		vehicle.set_occupied(true)
	entered_vehicle.emit(vehicle)
	return true

func toggle_vehicle(candidates: Array) -> void:
	if in_vehicle:
		exit_vehicle()
	else:
		try_enter(candidates)

func move_input(forward: float, strafe: float, running: bool, look_yaw: float, delta: float) -> void:
	if in_vehicle:
		return
	var yaw_basis := Basis(Vector3.UP, look_yaw)
	var direction := -yaw_basis.z * forward + yaw_basis.x * strafe
	direction.y = 0.0
	if direction.length() > 0.05:
		direction = direction.normalized()
		_yaw = atan2(direction.x, direction.z)
		rotation.y = lerp_angle(rotation.y, _yaw, 1.0 - exp(-12.0 * delta))
	var speed := RUN_SPEED if running else WALK_SPEED
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	velocity.y = -6.0
	move_and_slide()
	if _visual and direction.length() > 0.1:
		_visual.position.y = absf(sin(Time.get_ticks_msec() * 0.014 * speed)) * 0.05
