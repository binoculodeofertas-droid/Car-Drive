extends Node3D
## Enfeites do cenário: árvores, lâmpadas que acendem à noite, carros estacionados e nuvens.

const City := preload("res://scripts/world/city.gd")
const Look := preload("res://scripts/theme.gd")

var city: Node3D
var lamp := StandardMaterial3D.new()
var pool := StandardMaterial3D.new()
var _clouds := Node3D.new()
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 21
	_trees()
	_lamps()
	_parked()
	_sky_clouds()
	_port()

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
		for i in 9:
			spots.append(Vector3(rect.position.x + _rng.randf_range(2, 30), 0, rect.position.y + _rng.randf_range(2, 30)))
	# Cinturão de árvores atrás dos prédios de borda.
	for i in 180:
		var along := _rng.randf_range(-60, City.SIZE + 60)
		var out := _rng.randf_range(20, 60)
		var side: int = [0, 2, 3][i % 3]
		var p := Vector3(along, -0.9, -out) if side == 0 else Vector3(along, -0.9, City.SIZE + out)
		if side >= 2:
			p = Vector3(-out if side == 2 else City.SIZE + out, -0.9, along)
		spots.append(p)
	# Palmeiras: o litoral de Porto Sul (modelos CC0 do catálogo Mint).
	for model in ["palm_coconut", "palm_date"]:
		var scene: Node = load("res://assets/real/nature/%s.glb" % model).instantiate()
		var mesh: Mesh = scene.find_children("*", "MeshInstance3D", true, false)[0].mesh
		scene.free()
		var height: float = mesh.get_aabb().size.y
		var list := []
		for k in range(0 if model == "palm_coconut" else 1, spots.size(), 2):
			var s := _rng.randf_range(5.5, 8.5) / height
			list.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), spots[k]))
		_multi(_windy(mesh), list)

## Balança a copa com o vento; o tronco fica firme.
func _windy(mesh: Mesh) -> Mesh:
	var copy: Mesh = mesh.duplicate()
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D albedo : source_color, filter_linear_mipmap;
uniform float height = 1.0;
void vertex() {
	float bend = pow(clamp(VERTEX.y / height, 0.0, 1.0), 2.0) * height * 0.025;
	float phase = TIME * 1.6 + MODEL_MATRIX[3].x + NODE_POSITION_WORLD.z + INSTANCE_CUSTOM.x;
	VERTEX.x += sin(phase + float(INSTANCE_ID)) * bend;
	VERTEX.z += cos(phase * 0.7 + float(INSTANCE_ID)) * bend * 0.6;
}
void fragment() {
	vec4 c = texture(albedo, UV);
	if (c.a < 0.4) discard;
	ALBEDO = c.rgb;
	ROUGHNESS = 0.9;
}
"""
	for i in copy.get_surface_count():
		var old := copy.surface_get_material(i) as BaseMaterial3D
		if old == null or old.albedo_texture == null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("albedo", old.albedo_texture)
		mat.set_shader_parameter("height", mesh.get_aabb().size.y)
		copy.surface_set_material(i, mat)
	return copy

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
	# Mancha de luz no chão sob cada poste.
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.75, 0.4, 0.55))
	gradient.set_color(1, Color(1.0, 0.7, 0.3, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	pool.albedo_texture = texture
	pool.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pool.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pool.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var disc := PlaneMesh.new()
	disc.size = Vector2(9, 9)
	disc.material = pool
	var floor_list := []
	for p: Vector3 in city.lamps:
		floor_list.append(Transform3D(Basis(), Vector3(p.x, 0.07, p.z)))
	_multi(disc, floor_list)

func set_night(night: float) -> void:
	lamp.emission_energy_multiplier = night * 3.0
	pool.albedo_color.a = night * 0.8

func _parked() -> void:
	var models := ["sedan_civil", "suv_rally", "sedan_luxury", "coupe_sport"]
	var solid := StaticBody3D.new()
	add_child(solid)
	for i in City.BLOCKS:
		for j in City.BLOCKS:
			if _rng.randf() > 0.55:
				continue
			# Junto ao meio-fio, fora da faixa por onde o trânsito passa.
			var pos := Vector3((i * 3 + 1) * City.TILE - 2.3, 0.0, (j * 3 + 1) * City.TILE + _rng.randf_range(9, 23))
			var car: Node3D = load("res://assets/real/traffic/%s.glb" % models[_rng.randi() % models.size()]).instantiate()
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

## Orla portuária ao sul: cais, água, contêineres e guindastes.
func _port() -> void:
	var edge := City.SIZE + City.TILE
	var quay := BoxMesh.new()
	quay.size = Vector3(City.SIZE + 160, 0.3, 46)
	quay.material = _flat(Color("6d7278"))
	_multi(quay, [Transform3D(Basis(), Vector3(City.SIZE / 2, -0.95, edge + 23))])
	var water := PlaneMesh.new()
	water.size = Vector2(City.SIZE * 3, 260)
	var sea := _flat(Color("1f5c73"))
	sea.roughness = 0.08
	sea.metallic = 0.6
	water.material = sea
	_multi(water, [Transform3D(Basis(), Vector3(City.SIZE / 2, -0.85, edge + 176))])
	var box := BoxMesh.new()
	box.size = Vector3(6.0, 2.6, 2.4)
	box.material = _flat(Color.WHITE, true)
	var places := []
	var colors := []
	var paint := [Color("b5473a"), Color("2f6690"), Color("d99a2b"), Color("4f8a5b"), Color("8d99ae")]
	for i in 220:
		var base := Vector3(_rng.randi_range(0, 46) * 6.4, 0, edge + 6 + _rng.randi_range(0, 7) * 3.2)
		for level in _rng.randi_range(1, 4):
			places.append(Transform3D(Basis(), base + Vector3(0, 0.5 + level * 2.65 - 2.65, 0)))
			colors.append(paint[_rng.randi() % paint.size()])
	_multi(box, places, colors)
	var beam := BoxMesh.new()
	beam.size = Vector3.ONE
	beam.material = _flat(Color("e0a526"))
	var parts := []
	for i in 4:
		var x := 40.0 + i * 82.0
		var z := edge + 40
		for leg in [Vector3(-6, 0, -3), Vector3(6, 0, -3), Vector3(-6, 0, 3), Vector3(6, 0, 3)]:
			parts.append(Transform3D(Basis().scaled(Vector3(0.9, 34, 0.9)), Vector3(x, 16, z) + leg))
		parts.append(Transform3D(Basis().scaled(Vector3(14, 2.2, 8)), Vector3(x, 34, z)))
		parts.append(Transform3D(Basis().scaled(Vector3(1.6, 1.6, 44)), Vector3(x, 36, z + 8)))
		parts.append(Transform3D(Basis().scaled(Vector3(0.2, 16, 0.2)), Vector3(x, 28, z + 24)))
	_multi(beam, parts)
