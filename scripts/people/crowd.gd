extends Node3D
## Pedestres nas calçadas. Só anima quem está perto e foge de carro que chega.

const Human := preload("res://scripts/people/human.gd")
const City := preload("res://scripts/world/city.gd")

const RANGE := 75.0

var city: Node3D
var focus: Node3D          # quem a câmera segue
var vehicle: Node3D
var _walkers: Array = []
var _rng := RandomNumberGenerator.new()

## Cada pedestre dá voltas na calçada de um quarteirão.
func populate(count: int) -> void:
	if _walkers.size() == count:
		return
	for w in _walkers:
		w.node.queue_free()
	_walkers.clear()
	_rng.seed = 7
	for k in count:
		var node := Human.new()
		node.model = Human.CIVILIANS[k % Human.CIVILIANS.size()]
		add_child(node)
		var walker := {"node": node, "block": Vector2i(-1, -1), "t": 0.0, "speed": _rng.randf_range(1.0, 1.5),
			"dir": 1.0 if k % 2 == 0 else -1.0, "dodge": Vector3.ZERO}
		_walkers.append(walker)

func _corner(block: Vector2i, t: float) -> Vector3:
	var origin := Vector3((block.x * 3 + 1) * City.TILE, 0, (block.y * 3 + 1) * City.TILE)
	var side := City.TILE * 2 + 0.6
	var d := fposmod(t, side * 4)
	var k := int(d / side)
	var r := d - k * side
	var local: Vector3 = [Vector3(r, 0, 0), Vector3(side, 0, r), Vector3(side - r, 0, side), Vector3(0, 0, side - r)][k]
	return origin + local - Vector3(0.3, 0, 0.3) + Vector3.UP * 0.05

## Leva o pedestre para um quarteirão perto do jogador.
func _relocate(w: Dictionary, around: Vector3) -> void:
	var bx := clampi(int(around.x / (City.TILE * 3)) + _rng.randi_range(-1, 1), 0, City.BLOCKS - 1)
	var bz := clampi(int(around.z / (City.TILE * 3)) + _rng.randi_range(-1, 1), 0, City.BLOCKS - 1)
	w.block = Vector2i(bx, bz)
	w.t = _rng.randf() * 130.0

func _physics_process(delta: float) -> void:
	if focus == null:
		return
	var here := focus.global_position
	var speed := 0.0
	if is_instance_valid(vehicle):
		speed = vehicle.linear_velocity.length()
	for w in _walkers:
		var node: Node3D = w.node
		if w.block.x < 0 or node.position.distance_to(here) > RANGE * 1.3:
			_relocate(w, here)
			node.position = _corner(w.block, w.t)
		node.visible = true
		var away := Vector3.ZERO
		if speed > 3.0 and is_instance_valid(vehicle):
			var gap: Vector3 = node.position - vehicle.global_position
			gap.y = 0
			if gap.length() < 5.0 + speed * 0.35:
				away = gap.normalized()
		var before := node.position
		if away != Vector3.ZERO:
			w.dodge += away * 6.0 * delta
			node.play("run")
		else:
			w.dodge = w.dodge.move_toward(Vector3.ZERO, delta * 1.2)
			w.t += w.speed * w.dir * delta
			node.play("walk", w.speed / 1.3)
		node.position = _corner(w.block, w.t) + w.dodge
		var step := node.position - before
		if step.length() > 0.001 and step.length() < 2.0:
			node.rotation.y = atan2(step.x, step.z)
