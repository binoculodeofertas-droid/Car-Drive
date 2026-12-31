extends Node3D
## Fumaça de pneu, marcas de derrapagem, faíscas e brilho de coleta (tudo reaproveitado).

const MARKS := 240

var car: VehicleBody3D
var _smoke: Array[CPUParticles3D] = []
var _sparks: CPUParticles3D
var _exhaust: CPUParticles3D
var _spray: Array[CPUParticles3D] = []
var _shine: CPUParticles3D
var _marks := MultiMesh.new()
var _next_mark := 0
var _mark_wait := 0.0

func _ready() -> void:
	for side in [-0.9, 0.9]:
		var smoke := _emitter(Color(0.86, 0.87, 0.9, 0.45), 24, 0.9, 0.55)
		smoke.emitting = false
		smoke.direction = Vector3.UP
		smoke.spread = 40.0
		smoke.initial_velocity_min = 0.6
		smoke.initial_velocity_max = 1.6
		smoke.gravity = Vector3(0, 0.8, 0)
		smoke.set_meta("side", side)
		_smoke.append(smoke)
	_exhaust = _emitter(Color(0.55, 0.56, 0.6, 0.22), 12, 0.8, 0.18)
	_exhaust.direction = Vector3.UP
	_exhaust.spread = 30.0
	_exhaust.initial_velocity_min = 0.3
	_exhaust.initial_velocity_max = 0.9
	_exhaust.gravity = Vector3(0, 0.5, 0)
	for side in [-0.9, 0.9]:
		var spray := _emitter(Color(0.75, 0.84, 0.95, 0.4), 24, 0.45, 0.22)
		spray.direction = Vector3.UP
		spray.spread = 40.0
		spray.initial_velocity_min = 1.5
		spray.initial_velocity_max = 4.0
		spray.gravity = Vector3(0, -12, 0)
		spray.emitting = false
		spray.set_meta("side", side)
		_spray.append(spray)
	_sparks = _burst(Color(1.0, 0.72, 0.25), 28, 0.5, 0.14, 9.0, -14.0)
	_shine = _burst(Color(0.3, 1.0, 0.65), 40, 0.9, 0.28, 8.0, -6.0)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(0.32, 0.9)
	mesh.material = _material(Color(0.04, 0.04, 0.05, 0.5), false)
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.mesh = mesh
	_marks.instance_count = MARKS
	for i in MARKS:
		_marks.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -50, 0)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = _marks
	node.custom_aabb = AABB(Vector3(-50, -2, -50), Vector3(500, 6, 500))
	add_child(node)

func _material(color: Color, billboard: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.billboard_keep_scale = true
		mat.vertex_color_use_as_albedo = true
		var gradient := Gradient.new()
		gradient.set_color(0, Color.WHITE)
		gradient.set_color(1, Color(1, 1, 1, 0))
		var dot := GradientTexture2D.new()
		dot.gradient = gradient
		dot.fill = GradientTexture2D.FILL_RADIAL
		dot.fill_from = Vector2(0.5, 0.5)
		dot.fill_to = Vector2(1.0, 0.5)
		mat.albedo_texture = dot
	return mat

func _emitter(color: Color, amount: int, lifetime: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size * 2.0
	quad.material = _material(color, true)
	p.mesh = quad
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(p)
	return p

func _burst(color: Color, amount: int, lifetime: float, size: float, speed: float, gravity: float) -> CPUParticles3D:
	var p := _emitter(color, amount, lifetime, size)
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	return p

func sparks(at: Vector3) -> void:
	_sparks.global_position = at
	_sparks.restart()

func shine(at: Vector3) -> void:
	_shine.global_position = at
	_shine.restart()

func set_low(low: bool) -> void:
	for smoke in _smoke:
		smoke.amount = 10 if low else 24

func _process(delta: float) -> void:
	if not is_instance_valid(car):
		return
	var t := car.get_global_transform_interpolated()
	var active: bool = car.skidding and car.linear_velocity.length() > 4.0
	for smoke in _smoke:
		smoke.global_position = t * Vector3(smoke.get_meta("side"), 0.2, -car.half_length * 0.6)
		smoke.emitting = active
	_exhaust.global_position = t * Vector3(0.5, 0.35, -car.half_length - 0.1)
	_exhaust.emitting = car.linear_velocity.length() < 8.0
	for spray in _spray:
		spray.global_position = t * Vector3(spray.get_meta("side"), 0.1, -car.half_length * 0.7)
		spray.emitting = car.wet and car.linear_velocity.length() > 5.0
	_mark_wait -= delta
	if active and _mark_wait <= 0:
		_mark_wait = 0.035
		for smoke in _smoke:
			var pos := t * Vector3(smoke.get_meta("side"), 0, -car.half_length * 0.6)
			pos.y = 0.04
			var v := car.linear_velocity
			_marks.set_instance_transform(_next_mark, Transform3D(Basis(Vector3.UP, atan2(v.x, v.z)), pos))
			_next_mark = (_next_mark + 1) % MARKS
