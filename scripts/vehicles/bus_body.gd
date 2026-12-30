extends RefCounted
## Carroceria do ônibus (o pacote de modelos não tem um).

static func _part(parent: Node3D, size: Vector3, pos: Vector3, color: Color, metal := 0.1, rough := 0.5, glow := 0.0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = rough
	if glow > 0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	parent.add_child(node)

static func build() -> Node3D:
	var bus := Node3D.new()
	var paint := Color("2a9d8f")
	var glass := Color("18242f")
	_part(bus, Vector3(2.7, 1.1, 9.6), Vector3(0, 1.15, 0), paint, 0.35, 0.35)
	_part(bus, Vector3(2.6, 1.05, 9.3), Vector3(0, 2.22, 0), glass, 0.6, 0.15)
	_part(bus, Vector3(2.7, 0.35, 9.6), Vector3(0, 2.92, 0), Color("e9edf0"), 0.2, 0.4)
	_part(bus, Vector3(1.8, 0.25, 3.0), Vector3(0, 3.22, -1.0), Color("c7ced4"))
	for i in 7:
		for x in [-1.33, 1.33]:
			_part(bus, Vector3(0.07, 1.05, 0.16), Vector3(x, 2.22, -4.3 + i * 1.43), Color("e9edf0"))
	for z in [3.6, -0.6]:
		_part(bus, Vector3(0.05, 1.9, 1.1), Vector3(-1.37, 1.55, z), glass, 0.6, 0.15)
	_part(bus, Vector3(2.2, 0.35, 0.08), Vector3(0, 2.9, 4.82), Color("ffb547"), 0.0, 0.5, 1.2)
	# Traseira: painel do motor, grades e faixa
	_part(bus, Vector3(2.7, 0.75, 0.1), Vector3(0, 1.95, -4.78), paint, 0.35, 0.35)
	_part(bus, Vector3(2.72, 0.12, 9.62), Vector3(0, 1.45, 0), Color("ffb547"))
	for k in 4:
		_part(bus, Vector3(1.3, 0.07, 0.08), Vector3(0, 0.75 + k * 0.16, -4.82), Color("15171a"))
	for x in [-0.95, 0.95]:
		_part(bus, Vector3(0.45, 0.22, 0.08), Vector3(x, 0.95, 4.82), Color("fff4d0"), 0.0, 0.3, 1.0)
		_part(bus, Vector3(0.35, 0.3, 0.08), Vector3(x, 1.05, -4.82), Color("d62839"), 0.0, 0.3, 0.8)
		_part(bus, Vector3(0.12, 0.5, 0.25), Vector3(x * 1.6, 2.35, 4.7), Color("222222"))
	return bus
