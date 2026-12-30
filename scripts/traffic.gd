extends AnimatableBody3D
## Carro do trânsito: anda na faixa da direita e escolhe um caminho em cada cruzamento.

const City := preload("res://scripts/city.gd")
const LANE := 3.6

var player: Node3D
var others: Array = []
var model := "car_taxi"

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
	var visual: Node3D = load("res://assets/city/%s.gltf" % model).instantiate()
	visual.scale = Vector3.ONE * 5.0
	visual.position.y = 0.36
	add_child(visual)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.4, 4.6)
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
	var dir := _direction()
	var center := City.node_pos(_from.x, _from.y)
	var exit := center + dir * 9.0 + _right(dir) * LANE
	_path.clear()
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
	for other in [player] + others:
		if other == self or other == null:
			continue
		var offset: Vector3 = other.global_position - global_position
		var ahead := offset.dot(forward)
		if ahead > 0 and ahead < 9.0 and absf(offset.dot(global_transform.basis.x)) < 2.2:
			return true
	return false

func _physics_process(delta: float) -> void:
	_speed = move_toward(_speed, 0.0 if _blocked() else 9.0, delta * (20.0 if _speed > 0 else 6.0))
	if _path.is_empty():
		_choose_next()
	var target := _path[0]
	var offset := target - position
	offset.y = 0
	if offset.length() < 0.6:
		_path.pop_front()
		return
	var yaw := atan2(offset.x, offset.z)
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * 8.0))
	position += offset.normalized() * minf(_speed * delta, offset.length())
