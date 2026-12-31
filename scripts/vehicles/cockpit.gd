extends Node3D
## Cabine 3D: painel, volante que gira, velocímetro, conta-giros e mãos.

const Arms := preload("res://scripts/people/arms.gd")
const Look := preload("res://scripts/theme.gd")

var car: VehicleBody3D
var _wheel: Node3D
var _arms: Node3D
var _speed_needle: Node3D
var _rpm_needle: Node3D
var _speed_text: Label3D

func _ready() -> void:
	var eye: Vector3 = car.cockpit_offset
	var center := eye + Vector3(0, -0.34, 0.52)
	if car.has_interior:
		center = Vector3(0.0, eye.y - 0.27, eye.z + 0.6)
	else:
		_build(eye, center)
	_arms = Arms.new()
	_arms.wheel_center = center
	add_child(_arms)

func _mat(color: Color, rough := 0.6, glow := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	if glow > 0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	return mat

func _part(mesh: Mesh, pos: Vector3, mat: Material, parent: Node3D = self, rot := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.rotation = rot
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func _cyl(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	return mesh

func _build(eye: Vector3, center: Vector3) -> void:
	var dash := _mat(Color("17150f"), 0.9)
	var trim := _mat(Color("0b0a08"), 0.7)
	var chrome := _mat(Color("8f8a82"), 0.4)
	chrome.metallic = 0.25
	var x := eye.x
	# Painel, capô do quadro de instrumentos, colunas e teto.
	_part(_box(Vector3(2.0, 0.34, 0.45)), Vector3(0, eye.y - 0.56, eye.z + 0.82), dash)
	_part(_box(Vector3(2.0, 0.035, 0.5)), Vector3(0, eye.y - 0.375, eye.z + 0.84), trim)
	_part(_box(Vector3(0.52, 0.07, 0.2)), Vector3(x, eye.y - 0.215, eye.z + 0.78), trim)
	for side in [-1.0, 1.0]:
		_part(_box(Vector3(0.045, 1.0, 0.045)), Vector3(side * 1.06, eye.y + 0.02, eye.z + 0.72), trim, self, Vector3(-0.55, 0, side * 0.12))
		_part(_box(Vector3(0.12, 0.45, 1.3)), Vector3(side * 1.0, eye.y - 0.55, eye.z + 0.1), dash)
	_part(_box(Vector3(2.0, 0.06, 0.5)), Vector3(0, eye.y + 0.43, eye.z + 0.45), trim)
	_part(_box(Vector3(0.3, 0.09, 0.03)), Vector3(0, eye.y + 0.36, eye.z + 0.62), chrome)
	# Painel inferior, friso do painel.
	_part(_box(Vector3(2.1, 0.6, 0.12)), Vector3(0, eye.y - 0.98, eye.z + 0.66), trim)
	_part(_box(Vector3(1.9, 0.01, 0.012)), Vector3(0, eye.y - 0.5, eye.z + 0.59), chrome)
	# Mostradores.
	for k in 2:
		var pos := Vector3(x + (0.12 if k == 0 else -0.12), eye.y - 0.305, eye.z + 0.6)
		_part(_cyl(0.078, 0.012), pos, _mat(Color("05070a"), 0.3), self, Vector3(PI / 2, 0, 0))
		var ring := TorusMesh.new()
		ring.inner_radius = 0.074
		ring.outer_radius = 0.084
		_part(ring, pos, chrome, self, Vector3(PI / 2, 0, 0))
		var pivot := Node3D.new()
		pivot.position = pos + Vector3(0, 0, -0.012)
		add_child(pivot)
		_part(_box(Vector3(0.006, 0.062, 0.004)), Vector3(0, 0.028, 0), _mat(Color("ff4330"), 0.3, 1.5), pivot)
		if k == 0:
			_speed_needle = pivot
		else:
			_rpm_needle = pivot
	_speed_text = Label3D.new()
	_speed_text.pixel_size = 0.001
	_speed_text.font_size = 34
	_speed_text.modulate = Look.TEXT
	_speed_text.position = Vector3(x + 0.19, eye.y - 0.215, eye.z + 0.67)
	_speed_text.rotation.y = PI
	add_child(_speed_text)
	# Volante com três raios e coluna de direção.
	_wheel = Node3D.new()
	_wheel.position = center
	add_child(_wheel)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.172
	rim.outer_radius = 0.208
	_part(rim, Vector3.ZERO, trim, _wheel, Vector3(PI / 2, 0, 0))
	for angle in [PI / 2, -PI / 2, PI]:
		var spoke := Node3D.new()
		spoke.rotation.z = angle
		_wheel.add_child(spoke)
		_part(_box(Vector3(0.032, 0.17, 0.02)), Vector3(0, 0.09, 0), dash, spoke)
	_part(_cyl(0.058, 0.04), Vector3.ZERO, dash, _wheel, Vector3(PI / 2, 0, 0))
	_part(_box(Vector3(0.022, 0.03, 0.04)), Vector3(0, 0.19, 0), _mat(Look.ACCENT, 0.4), _wheel)
	_part(_cyl(0.025, 0.4), center + Vector3(0, -0.04, 0.2), trim, self, Vector3(PI / 2 + 0.2, 0, 0))

func update() -> void:
	if not visible:
		return
	var steer := clampf(car.steering * 2.6, -1.3, 1.3)
	_arms.hold(car.cockpit_offset, steer)
	if _wheel:
		_wheel.rotation.z = -steer
		var kmh := absf(car.forward_speed()) * 3.6
		_speed_needle.rotation.z = 2.2 - clampf(kmh / 220.0, 0.0, 1.0) * 4.4
		_rpm_needle.rotation.z = 2.2 - clampf(car.rpm / 8000.0, 0.0, 1.0) * 4.4
		_speed_text.text = "%d km/h" % roundi(kmh)
