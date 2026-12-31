extends AnimatableBody3D
## Carro do trânsito: anda na faixa da direita e escolhe um caminho em cada cruzamento.

const City := preload("res://scripts/world/city.gd")
const LANE := 3.6
const Lights := preload("res://scripts/vfx/car_lights.gd")

var player: Node3D
var others: Array = []
var model := "sedan_taxi"
var cruise := 9.0
var chase := false      # viatura: escolhe o caminho até o jogador
var flee := false       # suspeito: escolhe o caminho para longe
var health := 100.0
var signals: Node3D
var night := false
var _lights: Node3D
var _turning := 0

var _beacons: Array[OmniLight3D] = []
var _from := Vector2i.ZERO
var _to := Vector2i(1, 0)
var _path: Array[Vector3] = []
var _speed := 0.0
var _rng := RandomNumberGenerator.new()

func setup(from: Vector2i, to: Vector2i, seed_value: int) -> void:
	_rng.seed = seed_value
	_from = from
	_to = to
	var dir := _direction()
	position = City.node_pos(from.x, from.y) + dir * 12.0 + _right(dir) * LANE
	_path = [_entry_point()]
	rotation.y = atan2(dir.x, dir.z)

func _ready() -> void:
	sync_to_physics = false
	var visual: Node3D = load("res://assets/real/traffic/%s.glb" % model).instantiate()
	add_child(visual)
	_lights = Lights.new()
	add_child(_lights)
	if chase:
		for k in 2:
			var light := OmniLight3D.new()
			light.light_color = Color(1, 0.15, 0.2) if k == 0 else Color(0.2, 0.35, 1)
			light.position = Vector3(-0.6 + k * 1.2, 2.4, 0)
			light.omni_range = 9.0
			add_child(light)
			_beacons.append(light)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 1.5, 4.6)
	shape.shape = box
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)

func _direction() -> Vector3:
	return Vector3(_to.x - _from.x, 0, _to.y - _from.y)

static func _right(dir: Vector3) -> Vector3:
	return dir.cross(Vector3.UP)

func _entry_point() -> Vector3:
	var dir := _direction()
	return City.node_pos(_to.x, _to.y) - dir * 9.0 + _right(dir) * LANE

func _choose_next() -> void:
	var options: Array[Vector2i] = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var next: Vector2i = _to + d
		if next != _from and next.x >= 0 and next.y >= 0 and next.x <= City.BLOCKS and next.y <= City.BLOCKS:
			options.append(next)
	var old_dir := _direction()
	_from = _to
	_to = options[_rng.randi() % options.size()]
	if (chase or flee) and player and _rng.randf() < 0.85:
		var sign_value := 1.0 if chase else -1.0
		var best := 1.0e9
		for option in options:
			var score := City.node_pos(option.x, option.y).distance_to(player.global_position) * sign_value
			if score < best:
				best = score
				_to = option
	var dir := _direction()
	var center := City.node_pos(_from.x, _from.y)
	var exit := center + dir * 9.0 + _right(dir) * LANE
	_path.clear()
	var side := old_dir.cross(dir).y
	_turning = 0 if dir == old_dir else (1 if side > 0 else -1)
	if dir != old_dir:
		var entry := center - old_dir * 9.0 + _right(old_dir) * LANE
		var corner := center + _right(old_dir) * LANE + _right(dir) * LANE
		for k in range(1, 6):
			var t := k / 6.0
			_path.append(entry.lerp(corner, t).lerp(corner.lerp(exit, t), t))
	_path.append(exit)
	_path.append(_entry_point())

func _blocked() -> bool:
	var forward := global_transform.basis.z
	for other in ([] if chase else [player]) + others:
		if other == self or not is_instance_valid(other):
			continue
		var offset: Vector3 = other.global_position - global_position
		var ahead := offset.dot(forward)
		if ahead > 0 and ahead < 9.0 and absf(offset.dot(global_transform.basis.x)) < 2.2:
			return true
	return false

## Vermelho: para antes do cruzamento (só quem ainda não entrou nele).
func _red_light() -> bool:
	if signals == null or chase or flee or _path.size() != 1:
		return false
	var dir := _direction()
	var left := (_entry_point() - position).dot(dir)
	return left > 0.3 and left < 6.0 and signals.state_of(0 if absf(dir.x) > 0.5 else 1) != 0

func _physics_process(delta: float) -> void:
	for k in _beacons.size():
		_beacons[k].light_energy = 4.0 if (Time.get_ticks_msec() / 180 + k) % 2 == 0 else 0.0
	var stop := health <= 0 or _red_light() or (_blocked() and not (chase or flee))
	_speed = move_toward(_speed, 0.0 if stop else cruise, delta * (20.0 if stop else 6.0))
	_lights.show_state(stop, night, _turning if _path.size() > 1 else 0)
	if _path.is_empty():
		_choose_next()
	var target := _path[0]
	var offset := target - position
	offset.y = 0
	if offset.length() < maxf(0.6, _speed * delta * 1.2):
		_path.pop_front()
		return
	var yaw := atan2(offset.x, offset.z)
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * 8.0))
	position += offset.normalized() * minf(_speed * delta, offset.length())
