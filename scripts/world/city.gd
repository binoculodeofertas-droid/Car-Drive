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
var _surfaces: Array[StandardMaterial3D] = []
var _asphalt: StandardMaterial3D
var _concrete: StandardMaterial3D
var _grass: StandardMaterial3D
var _batches := {}
var _meshes := {}
var _solid := StaticBody3D.new()
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 7
	add_child(_solid)
	_asphalt = _surface("asphalt", 5.0, Color(0.72, 0.72, 0.74))
	_concrete = _surface("concrete", 4.0, Color(0.86, 0.93, 1.05))
	_grass = _surface("grass_tropical", 5.0, Color(0.55, 0.62, 0.48))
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
	var path := "res://assets/%s.glb" % model if model.begins_with("real/") else "res://assets/city/%s.gltf" % model
	var scene: Node = load(path).instantiate()
	var found := scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = scene.mesh if scene is MeshInstance3D else found[0].mesh
	scene.free()
	return mesh

## Material de chão com textura fotográfica (Poly Haven, CC0), medida em metros.
func _surface(tex: String, meters: float, tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var base := "res://assets/real/textures/%s_" % tex
	mat.albedo_texture = load(base + "albedo.jpg")
	mat.albedo_color = tint
	mat.normal_enabled = true
	mat.normal_texture = load(base + "normal.jpg")
	mat.roughness_texture = load(base + "roughness.jpg")
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE / meters
	mat.set_meta("tint", tint)
	_surfaces.append(mat)
	return mat

func _slab(center: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = center
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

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
			var tinted := false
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

const HOUSES := ["retail_shop", "cinema_neon", "police_station", "fire_station", "hospital", "food_diner",
		"repair_garage", "car_dealership", "strip_mall", "skyscraper_office", "gas_station"]
const LOT := 14.6

## Asfalto por baixo de tudo e as faixas pintadas por cima.
func _roads() -> void:
	# Um pedaço por ladrilho: o celular só desenha o que está à vista.
	for x in TILES:
		for z in TILES:
			if x % 3 == 0 or z % 3 == 0:
				_slab(Vector3((x + 0.5) * TILE, -0.1, (z + 0.5) * TILE), Vector3(TILE, 0.2, TILE), _asphalt)
	var yellow: Array[Transform3D] = []
	var white: Array[Transform3D] = []
	for i in BLOCKS + 1:
		for j in BLOCKS:
			var c := node_pos(i, j)
			var d := node_pos(j, i)
			# Eixo amarelo tracejado e faixas de pedestres, nas duas direções.
			for k in 7:
				yellow.append(Transform3D(Basis.from_scale(Vector3(0.18, 1, 3.0)), c + Vector3(0, 0.012, 11.0 + k * 4.4)))
				yellow.append(Transform3D(Basis.from_scale(Vector3(3.0, 1, 0.18)), d + Vector3(11.0 + k * 4.4, 0.012, 0)))
			for k in 9:
				for end in [8.0, 40.0]:
					white.append(Transform3D(Basis.from_scale(Vector3(0.6, 1, 2.6)), c + Vector3(-5.6 + k * 1.4, 0.012, end)))
					white.append(Transform3D(Basis.from_scale(Vector3(2.6, 1, 0.6)), d + Vector3(end, 0.012, -5.6 + k * 1.4)))
	_stripes(yellow, Color(0.95, 0.72, 0.12))
	_stripes(white, Color(0.92, 0.92, 0.9))

func _stripes(list: Array[Transform3D], color: Color) -> void:
	var regions := {}
	for t in list:
		var key := Vector2i(int(t.origin.x / 96.0), int(t.origin.z / 96.0))
		if not regions.has(key):
			regions[key] = []
		regions[key].append(t)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	mesh.material = mat
	for key in regions:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = regions[key].size()
		for k in regions[key].size():
			multi.set_instance_transform(k, regions[key][k])
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

func _building(model: String, pos: Vector3, angle: float, solid: bool) -> void:
	var path := "real/buildings/" + model
	_place(path, pos, angle, LOT)
	if solid:
		var size: Vector3 = _meshes[path].get_aabb().size * LOT
		_box(pos + Vector3(0, size.y / 2, 0), size * Vector3(0.95, 1.0, 0.95))

func _blocks() -> void:
	var next := 0
	for i in BLOCKS:
		for j in BLOCKS:
			var origin := Vector3((i * 3 + 1) * TILE, 0, (j * 3 + 1) * TILE)
			var park := _rng.randi() % 6 == 0
			# Calçada com meio-fio baixo em volta do quarteirão.
			var middle := origin + Vector3(TILE, 0, TILE)
			_slab(middle + Vector3(0, -0.04, 0), Vector3(TILE * 2 + 2.4, 0.18, TILE * 2 + 2.4), _concrete)
			if park:
				_slab(middle + Vector3(0, 0.02, 0), Vector3(TILE * 2 - 3.0, 0.1, TILE * 2 - 3.0), _grass)
			for a in 2:
				for b in 2:
					var pos := origin + Vector3((a + 0.5) * TILE, 0, (b + 0.5) * TILE)
					if park:
						_park_lot(pos)
					else:
						# Percorre a lista em ordem para não repetir vizinhos.
						_building(HOUSES[next % HOUSES.size()], pos + Vector3(0, 0.05, 0), PI if b == 0 else 0.0, true)
						next += 5
			var rect := Rect2(origin.x, origin.z, TILE * 2, TILE * 2)
			if park:
				parks.append(rect)
			else:
				buildings.append(rect.grow(-1.0))
			_street_furniture(origin)

func _park_lot(pos: Vector3) -> void:
	_place("bench", pos + Vector3(0, 0.05, 5), 0.0, 6.0)
	if _rng.randf() < 0.15:
		_place("watertower", pos, 0.0, 12.0)

func _street_furniture(origin: Vector3) -> void:
	var side := TILE * 2
	for k in 4:
		var t := 4.0 + k * 8.0
		for spot in [[Vector3(t, 0, -0.5), PI / 2], [Vector3(t, 0, side + 0.5), -PI / 2]]:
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
	# Calçada por fora do bairro, sob os prédios de borda.
	for k in [[Vector3(SIZE / 2, -0.09, -TILE / 2), Vector3(SIZE + TILE * 2, 0.18, TILE)],
			[Vector3(SIZE / 2, -0.09, SIZE + TILE / 2), Vector3(SIZE + TILE * 2, 0.18, TILE)],
			[Vector3(-TILE / 2, -0.09, SIZE / 2), Vector3(TILE, 0.18, SIZE)],
			[Vector3(SIZE + TILE / 2, -0.09, SIZE / 2), Vector3(TILE, 0.18, SIZE)]]:
		_slab(k[0], k[1], _concrete)
	for k in range(-1, TILES + 1):
		var t := (k + 0.5) * TILE
		for spot in [[Vector3(t, 0, -TILE / 2), 0.0], [Vector3(t, 0, SIZE + TILE / 2), PI],
				[Vector3(-TILE / 2, 0, t), PI / 2], [Vector3(SIZE + TILE / 2, 0, t), -PI / 2]]:
			_place("real/buildings/skyscraper_office_far", spot[0], spot[1], LOT, _rng.randf_range(0.55, 1.15))

func _walls() -> void:
	for k in [[Vector3(SIZE / 2, 3, -1), Vector3(SIZE, 6, 2)], [Vector3(SIZE / 2, 3, SIZE + 1), Vector3(SIZE, 6, 2)],
			[Vector3(-1, 3, SIZE / 2), Vector3(2, 6, SIZE)], [Vector3(SIZE + 1, 3, SIZE / 2), Vector3(2, 6, SIZE)]]:
		_box(k[0], k[1])

## Asfalto e calçada molhados refletem o céu.
func set_wet(wet: bool) -> void:
	for mat in _surfaces:
		mat.roughness = 0.15 if wet else 1.0
		mat.metallic = 0.4 if wet else 0.0
		var tint: Color = mat.get_meta("tint")
		mat.albedo_color = tint * Color(0.62, 0.65, 0.72) if wet else tint
