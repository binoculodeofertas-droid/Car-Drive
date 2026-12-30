extends Node3D
## Monta o bairro em grade: ruas, quarteirões, parques, postes e colisões.

const Look := preload("res://scripts/theme.gd")
const TILE := 16.0
const BLOCKS := 6
const TILES := BLOCKS * 3 + 1
const SIZE := TILES * TILE

var buildings: Array[Rect2] = []
var parks: Array[Rect2] = []
var lamps: Array[Vector3] = []
var _batches := {}
var _meshes := {}
var _solid := StaticBody3D.new()
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 7
	add_child(_solid)
	_ground()
	_roads()
	_blocks()
	_walls()
	_backdrop()
	_flush()

## Centro do cruzamento (i, j), com i e j de 0 a BLOCKS.
static func node_pos(i: int, j: int) -> Vector3:
	return Vector3(i * 3 * TILE + TILE / 2, 0, j * 3 * TILE + TILE / 2)

static func load_mesh(model: String) -> Mesh:
	var scene: Node = load("res://assets/city/%s.gltf" % model).instantiate()
	var found := scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = scene.mesh if scene is MeshInstance3D else found[0].mesh
	scene.free()
	return mesh

func _place(model: String, pos: Vector3, angle := 0.0, scale_by := TILE / 2, tall := 1.0) -> void:
	if not _batches.has(model):
		_batches[model] = []
		_meshes[model] = load_mesh(model)
	var basis := Basis(Vector3.UP, angle).scaled(Vector3(scale_by, scale_by * tall, scale_by))
	_batches[model].append(Transform3D(basis, pos))

func _flush() -> void:
	for model in _batches:
		# Divide por região para o celular desenhar só o que está à vista.
		var regions := {}
		for t: Transform3D in _batches[model]:
			var key := Vector2i(int(t.origin.x / 96.0), int(t.origin.z / 96.0))
			if not regions.has(key):
				regions[key] = []
			regions[key].append(t)
		for key in regions:
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			var tinted: bool = model.begins_with("building_")
			multi.use_colors = tinted
			multi.mesh = _tintable(_meshes[model]) if tinted else _meshes[model]
			multi.instance_count = regions[key].size()
			for k in regions[key].size():
				multi.set_instance_transform(k, regions[key][k])
				if tinted:
					var o: Vector3 = regions[key][k].origin
					multi.set_instance_color(k, Look.BUILDING_TINTS[absi(int(o.x * 7 + o.z * 3)) % Look.BUILDING_TINTS.size()])
			var node := MultiMeshInstance3D.new()
			node.multimesh = multi
			add_child(node)

func _tintable(mesh: Mesh) -> Mesh:
	var copy: Mesh = mesh.duplicate()
	for i in copy.get_surface_count():
		var mat: StandardMaterial3D = copy.surface_get_material(i).duplicate()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.85
		copy.surface_set_material(i, mat)
	return copy

func _box(center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center
	_solid.add_child(shape)

func _ground() -> void:
	_box(Vector3(SIZE / 2, -1, SIZE / 2), Vector3(SIZE + 80, 2, SIZE + 80))
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(SIZE * 3, SIZE * 3)
	var mat := StandardMaterial3D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var ramp := Gradient.new()
	ramp.set_color(0, Look.GRASS_DARK)
	ramp.set_color(1, Look.GRASS_LIGHT)
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = ramp
	mat.albedo_texture = texture
	mat.uv1_scale = Vector3(8, 8, 8)
	mat.roughness = 1.0
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = Vector3(SIZE / 2, -0.95, SIZE / 2)
	add_child(node)

func _roads() -> void:
	# O piso das ruas fica na altura do chão de colisão.
	var y := -0.8
	for x in TILES:
		for z in TILES:
			var road_x := x % 3 == 0
			var road_z := z % 3 == 0
			if not road_x and not road_z:
				continue
			var pos := Vector3((x + 0.5) * TILE, y, (z + 0.5) * TILE)
			if road_x and road_z:
				var edge_x := x == 0 or x == TILES - 1
				var edge_z := z == 0 or z == TILES - 1
				if edge_x and edge_z:
					var angle := 0.0
					if x == 0 and z == 0: angle = PI / 2
					elif x == 0: angle = PI
					elif z != 0: angle = -PI / 2
					_place("road_corner", pos, angle)
				elif edge_x:
					_place("road_tsplit", pos, 0.0 if x == 0 else PI)
				elif edge_z:
					_place("road_tsplit", pos, -PI / 2 if z == 0 else PI / 2)
				else:
					_place("road_junction", pos)
			else:
				var model := "road_straight"
				var along := z % 3 if road_x else x % 3
				if along == 1 and (x + z) % 2 == 0:
					model = "road_straight_crossing"
				_place(model, pos, 0.0 if road_x else PI / 2)

func _blocks() -> void:
	for i in BLOCKS:
		for j in BLOCKS:
			var origin := Vector3((i * 3 + 1) * TILE, 0, (j * 3 + 1) * TILE)
			var park := _rng.randi() % 6 == 0
			for a in 2:
				for b in 2:
					var pos := origin + Vector3((a + 0.5) * TILE, 0, (b + 0.5) * TILE)
					_place("base", pos + Vector3(0, -0.75, 0))
					if park:
						_park_lot(pos)
					else:
						var model := "building_" + "ABCDEFGH"[_rng.randi() % 8]
						var angle := PI if b == 0 else 0.0
						var tall := _rng.randf_range(0.9, 1.45)
						_place(model, pos + Vector3(0, -0.7 - 0.8 * (tall - 1.0), 0), angle, TILE / 2, tall)
						_box(pos + Vector3(0, 8, 0), Vector3(14.4, 16, 14.4))
			var rect := Rect2(origin.x, origin.z, TILE * 2, TILE * 2)
			if park:
				parks.append(rect)
			else:
				buildings.append(rect.grow(-1.0))
			_street_furniture(origin)

func _park_lot(pos: Vector3) -> void:
	for k in 5:
		var offset := Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6))
		_place("bush", pos + offset, _rng.randf() * TAU, _rng.randf_range(7.0, 13.0))
	_place("bench", pos + Vector3(0, 0.05, 5), 0.0, 6.0)
	if _rng.randf() < 0.15:
		_place("watertower", pos, 0.0, 12.0)

func _street_furniture(origin: Vector3) -> void:
	var side := TILE * 2
	for k in 4:
		var t := 4.0 + k * 8.0
		for spot in [[Vector3(t, 0, 0.6), PI / 2], [Vector3(t, 0, side - 0.6), -PI / 2]]:
			if k % 2 == 0:
				_place("streetlight", origin + spot[0], spot[1], 6.0)
				lamps.append(origin + spot[0] + Basis(Vector3.UP, spot[1]) * Vector3(-1.3, 5.6, 0))
				_box(origin + spot[0] + Vector3(0, 2, 0), Vector3(0.35, 4, 0.35))
	_place("firehydrant", origin + Vector3(0.8, 0, 9), 0.0, 4.0)
	_place("trafficlight_C", origin + Vector3(0.6, 0, 0.6), 0.0, 6.0)
	if _rng.randf() < 0.4:
		_place("dumpster", origin + Vector3(side - 1.4, 0, 20), PI / 2, 4.0)

## Prédios fora dos limites, só para fechar o horizonte.
func _backdrop() -> void:
	for k in range(-1, TILES + 1):
		var t := (k + 0.5) * TILE
		for spot in [[Vector3(t, -0.7, -TILE / 2), 0.0], [Vector3(t, -0.7, SIZE + TILE / 2), PI],
				[Vector3(-TILE / 2, -0.7, t), PI / 2], [Vector3(SIZE + TILE / 2, -0.7, t), -PI / 2]]:
			_place("building_" + "ABCDEFGH"[_rng.randi() % 8], spot[0], spot[1])

func _walls() -> void:
	for k in [[Vector3(SIZE / 2, 3, -1), Vector3(SIZE, 6, 2)], [Vector3(SIZE / 2, 3, SIZE + 1), Vector3(SIZE, 6, 2)],
			[Vector3(-1, 3, SIZE / 2), Vector3(2, 6, SIZE)], [Vector3(SIZE + 1, 3, SIZE / 2), Vector3(2, 6, SIZE)]]:
		_box(k[0], k[1])

## Asfalto e calçada molhados refletem o céu.
func set_wet(wet: bool) -> void:
	for model: String in _meshes:
		if not (model.begins_with("road_") or model == "base"):
			continue
		var mesh: Mesh = _meshes[model]
		for i in mesh.get_surface_count():
			var mat: StandardMaterial3D = mesh.surface_get_material(i)
			mat.roughness = 0.12 if wet else 0.9
			mat.metallic = 0.45 if wet else 0.0
			mat.albedo_color = Color(0.62, 0.65, 0.72) if wet else Color.WHITE
