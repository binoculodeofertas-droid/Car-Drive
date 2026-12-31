extends Camera3D
## Quatro modos: perto, longe, cabine e cinematográfica.

const MODES := ["PERTO", "LONGE", "CABINE", "CINEMA"]

var car: VehicleBody3D
var mode := 0
var walker: CharacterBody3D
var shake := 0.0
var sensitivity := 1.0
var _orbit := 0.0
var _clock := 0.0

func next_mode() -> void:
	mode = (mode + 1) % MODES.size()
	snap()

func snap() -> void:
	_orbit = 0.0
	_follow(1.0, true)

func drag(amount: float) -> void:
	_orbit = clampf(_orbit - amount * 0.006 * sensitivity, -PI, PI)

func _ready() -> void:
	far = 600.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _process(delta: float) -> void:
	_follow(delta, false)

func _follow(delta: float, instant: bool) -> void:
	if not is_instance_valid(car) or not car.is_inside_tree():
		return
	_clock += delta
	if is_instance_valid(walker):
		_follow_walker(delta, instant)
		return
	var t := car.get_global_transform_interpolated()
	var forward := Vector3(t.basis.z.x, 0, t.basis.z.z).normalized()
	var rush := clampf(absf(car.forward_speed()) / 40.0, 0.0, 1.0)
	_orbit = lerpf(_orbit, 0.0, 1.0 - exp(-0.8 * delta))
	shake = move_toward(shake, 0.0, delta * 2.0)
	h_offset = randf_range(-shake, shake) * 0.35
	v_offset = randf_range(-shake, shake) * 0.35
	for part in car.body_parts:
		part.visible = mode != 2 or car.has_interior
	if mode == 2:
		var eye: Vector3 = t * car.cockpit_offset
		eye.y += sin(_clock * 22.0) * 0.008 * rush
		global_position = eye
		look_at(eye + t.basis.z.rotated(Vector3.UP, _orbit) * 10.0 - Vector3.UP * 0.6)
		fov = 75.0
		near = 0.04
		return
	var portrait := get_viewport().get_visible_rect().size.aspect() < 1.0
	var length: float = car.half_length
	var distance: float = [6.0, 10.5, 0.0, 9.0][mode] + length * 0.9 + rush * 2.0 + (3.0 if portrait else 0.0)
	var height: float = [2.6, 5.0, 0.0, 1.6][mode] + length * 0.55
	var angle := _orbit
	if mode == 3:
		angle += sin(_clock * 0.22) * 1.1
	var look := t.origin + Vector3(0, 1.2 + length * 0.2, 0)
	var wanted := t.origin - forward.rotated(Vector3.UP, angle) * distance + Vector3(0, height, 0)
	var query := PhysicsRayQueryParameters3D.create(look, wanted, 1, [car.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit and hit.collider is StaticBody3D:
		wanted = hit.position.lerp(look, 0.1)
	global_position = wanted if instant else global_position.lerp(wanted, 1.0 - exp(-(3.0 if mode == 3 else 8.0) * delta))
	look_at(look + forward * (4.0 if mode != 3 else 1.0))
	var wide: float = 56.0 if mode == 3 else 66.0 + rush * 14.0
	fov = wide if instant else lerpf(fov, wide, 1.0 - exp(-4.0 * delta))

func _follow_walker(delta: float, instant: bool) -> void:
	for part in car.body_parts:
		part.visible = true
	var t := walker.get_global_transform_interpolated()
	var forward := Vector3(sin(walker.heading + _orbit), 0, cos(walker.heading + _orbit))
	var look := t.origin + Vector3.UP * 1.45
	var wanted := t.origin - forward * 3.4 + Vector3.UP * 2.2
	var query := PhysicsRayQueryParameters3D.create(look, wanted, 1, [walker.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		wanted = hit.position.lerp(look, 0.12)
	global_position = wanted if instant else global_position.lerp(wanted, 1.0 - exp(-9.0 * delta))
	look_at(look + forward * 1.5)
	h_offset = 0.0
	v_offset = 0.0
	fov = 62.0
