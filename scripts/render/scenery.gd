extends Node3D
## Enfeites do cenário: árvores, lâmpadas que acendem à noite, carros estacionados e nuvens.

const City := preload("res://scripts/city.gd")
const Look := preload("res://scripts/theme.gd")

var city: Node3D
var lamp := StandardMaterial3D.new()
var _clouds := Node3D.new()
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 21
	_trees()
	_lamps()
	_parked()
	_sky_clouds()

func _multi(mesh: Mesh, transforms: Array, colors: Array = []) -> void:
	# Agrupa por região para o que está longe ou fora da tela não ser desenhado.
	var regions := {}
	for k in transforms.size():
		var o: Vector3 = transforms[k].origin
		var key := Vector2i(floori(o.x / 96.0), floori(o.z / 96.0))
		if not regions.has(key):
			regions[key] = []
		regions[key].append(k)
	for key in regions:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = not colors.is_empty()
		multi.mesh = mesh
		multi.instance_count = regions[key].size()
		for i in regions[key].size():
			var k: int = regions[key][i]
			multi.set_instance_transform(i, transforms[k])
			if multi.use_colors:
				multi.set_instance_color(i, colors[k])
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		add_child(node)

func _flat(color: Color, tinted := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.vertex_color_use_as_albedo = tinted
	return mat

func _trees() -> void:
	var spots: Array[Vector3] = []
	for rect: Rect2 in city.parks:
		for i in 16:
			spots.append(Vector3(rect.position.x + _rng.randf_range(2, 30), 0, rect.position.y + _rng.randf_range(2, 30)))
	# Cinturão de árvores atrás dos prédios de borda.
	for i in 420:
		var along := _rng.randf_range(-60, City.SIZE + 60)
		var out := _rng.randf_range(20, 60)
		var side := i % 4
		var p := Vector3(along, -0.9, -out) if side == 0 else Vector3(along, -0.9, City.SIZE + out)
		if side >= 2:
			p = Vector3(-out if side == 2 else City.SIZE + out, -0.9, along)
		spots.append(p)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.28
	trunk.height = 1.8
	trunk.radial_segments = 6
	trunk.material = _flat(Look.TRUNK)
	var crown := SphereMesh.new()
	crown.radius = 1.5
	crown.height = 3.4
	crown.radial_segments = 8
	crown.rings = 4
	crown.material = _flat(Color.WHITE, true)
	var trunks := []
	var crowns := []
	var colors := []
	for p in spots:
		var s := _rng.randf_range(0.8, 1.5)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s)
		trunks.append(Transform3D(basis, p + Vector3(0, 0.9 * s, 0)))
		crowns.append(Transform3D(basis, p + Vector3(0, 3.0 * s, 0)))
		colors.append(Look.LEAVES[_rng.randi() % Look.LEAVES.size()])
	_multi(trunk, trunks)
	_multi(crown, crowns, colors)

func _lamps() -> void:
	lamp.albedo_color = Color(1.0, 0.92, 0.7)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.8, 0.45)
	var bulb := SphereMesh.new()
	bulb.radius = 0.22
	bulb.height = 0.3
	bulb.radial_segments = 8
	bulb.rings = 3
	bulb.material = lamp
	var list := []
	for p: Vector3 in city.lamps:
		list.append(Transform3D(Basis(), p))
	_multi(bulb, list)

func set_night(night: float) -> void:
	lamp.emission_energy_multiplier = night * 3.0

func _parked() -> void:
	var models := ["car_sedan", "car_hatchback", "car_stationwagon", "car_taxi"]
	var solid := StaticBody3D.new()
	add_child(solid)
	for i in City.BLOCKS:
		for j in City.BLOCKS:
			if _rng.randf() > 0.55:
				continue
			# Junto ao meio-fio, fora da faixa por onde o trânsito passa.
			var pos := Vector3((i * 3 + 1) * City.TILE - 1.4, 0.36, (j * 3 + 1) * City.TILE + _rng.randf_range(9, 23))
			var car: Node3D = load("res://assets/city/%s.gltf" % models[_rng.randi() % models.size()]).instantiate()
			car.scale = Vector3.ONE * 5.0
			car.position = pos
			add_child(car)
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(2.0, 1.4, 4.4)
			shape.shape = box
			shape.position = pos + Vector3(0, 0.5, 0)
			solid.add_child(shape)

func _sky_clouds() -> void:
	var puff := SphereMesh.new()
	puff.radius = 9.0
	puff.height = 9.0
	puff.radial_segments = 10
	puff.rings = 5
	var mat := _flat(Color(1, 1, 1, 0.55))
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.disable_fog = true
	puff.material = mat
	for i in 14:
		var center := Vector3(_rng.randf_range(-150, City.SIZE + 150), _rng.randf_range(85, 120), _rng.randf_range(-150, City.SIZE + 150))
		for k in 3:
			var part := MeshInstance3D.new()
			part.mesh = puff
			part.position = center + Vector3(k * 9 - 9, _rng.randf_range(-1, 2), _rng.randf_range(-4, 4))
			part.scale = Vector3.ONE * _rng.randf_range(0.7, 1.3)
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			_clouds.add_child(part)
	add_child(_clouds)

func _process(delta: float) -> void:
	for part: Node3D in _clouds.get_children():
		part.position.x += delta * 1.2
		if part.position.x > City.SIZE + 200:
			part.position.x = -200
