extends CharacterBody3D

enum State { WALK, IDLE, FLEE, CROSS }

const City := preload("res://scripts/world/city.gd")

var state := State.WALK
var target := Vector3.ZERO
var walk_speed := 1.45
var run_speed := 4.2
var _rng := RandomNumberGenerator.new()
var _timer := 0.0
var _body: MeshInstance3D

func setup(position: Vector3, seed_value: int) -> void:
	_rng.seed = seed_value
	self.position = position
	walk_speed = _rng.randf_range(1.2, 1.7)
	run_speed = walk_speed * 2.7
	_pick_target()

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.58
	shape.shape = capsule
	shape.position = Vector3(0, 0.86, 0)
	add_child(shape)
	_build_visual()

func _build_visual() -> void:
	_body = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.28
	mesh.height = 1.58
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.from_hsv(_rng.randf(), 0.45, 0.62)
	mat.roughness = 0.75
	mesh.material = mat
	_body.mesh = mesh
	_body.position = Vector3(0, 0.86, 0)
	add_child(_body)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.17
	head_mesh.height = 0.34
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.72, 0.55, 0.42)
	head_mesh.material = skin
	head.mesh = head_mesh
	head.position = Vector3(0, 1.68, 0)
	add_child(head)

func _pick_target() -> void:
	var gx := _rng.randi_range(0, City.BLOCKS)
	var gz := _rng.randi_range(0, City.BLOCKS)
	var base := City.node_pos(gx, gz)
	if _rng.randf() < 0.5:
		target = base + Vector3(_rng.randf_range(-6.0, 6.0), 0.1, 7.5)
	else:
		target = base + Vector3(7.5, 0.1, _rng.randf_range(-6.0, 6.0))
	_timer = _rng.randf_range(5.0, 13.0)
	state = State.WALK

func scare(from: Vector3) -> void:
	state = State.FLEE
	_timer = 3.0
	var away := global_position - from
	away.y = 0
	if away.length() < 0.1:
		away = Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
	target = global_position + away.normalized() * 16.0
	target.y = 0.1

func _physics_process(delta: float) -> void:
	_timer -= delta
	if state == State.IDLE:
		velocity = Vector3(0, -3, 0)
		move_and_slide()
		if _timer <= 0:
			_pick_target()
		return
	if state == State.FLEE and _timer <= 0:
		_pick_target()
	if _timer <= 0 or global_position.distance_to(target) < 1.0:
		if state == State.WALK and _rng.randf() < 0.22:
			state = State.IDLE
			_timer = _rng.randf_range(1.5, 4.0)
			return
		_pick_target()
	var direction := target - global_position
	direction.y = 0
	if direction.length() < 0.08:
		return
	direction = direction.normalized()
	var speed := run_speed if state == State.FLEE else walk_speed
	velocity = direction * speed
	velocity.y = -3.0
	move_and_slide()
	rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), 1.0 - exp(-9.0 * delta))
	if _body:
		_body.position.y = 0.86 + absf(sin(Time.get_ticks_msec() * 0.012 * speed)) * 0.04
