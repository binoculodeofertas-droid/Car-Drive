extends Node3D
## Foco de incêndio: chamas, fumaça e luz que diminuem com a água.

var power := 1.0
var _flames: CPUParticles3D
var _smoke: CPUParticles3D
var _light := OmniLight3D.new()
var _box: MeshInstance3D

static func particles(color: Color, amount: int, life: float, size: float, additive: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = color
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	var dot := GradientTexture2D.new()
	dot.gradient = gradient
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	mat.albedo_texture = dot
	quad.material = mat
	p.mesh = quad
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.direction = Vector3.UP
	p.gravity = Vector3(0, 1.5, 0)
	return p

func _ready() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.0, 1.2, 2.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("2b1d16")
	mesh.material = mat
	_box = MeshInstance3D.new()
	_box.mesh = mesh
	_box.position.y = 0.6
	add_child(_box)
	_flames = particles(Color(1.0, 0.45, 0.1, 0.85), 36, 0.9, 2.6, true)
	_flames.position.y = 1.2
	_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_flames.emission_sphere_radius = 1.1
	_flames.initial_velocity_min = 1.0
	_flames.initial_velocity_max = 3.0
	add_child(_flames)
	_smoke = particles(Color(0.12, 0.11, 0.11, 0.7), 22, 3.5, 4.0, false)
	_smoke.position.y = 3.0
	_smoke.spread = 15.0
	_smoke.initial_velocity_min = 2.0
	_smoke.initial_velocity_max = 3.5
	add_child(_smoke)
	_light.position.y = 2.5
	_light.light_color = Color(1.0, 0.5, 0.2)
	_light.omni_range = 16.0
	add_child(_light)

func douse(amount: float) -> void:
	power = maxf(0.0, power - amount)

func _process(_delta: float) -> void:
	_flames.scale_amount_min = power * 0.7 + 0.1
	_flames.scale_amount_max = power + 0.2
	_flames.emitting = power > 0.0
	_smoke.emitting = power > 0.0
	_light.light_energy = power * randf_range(2.5, 4.0)
