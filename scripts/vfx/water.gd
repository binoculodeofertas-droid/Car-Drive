extends Node3D
## Jato de água do caminhão, com impacto e vapor.

const Fire := preload("res://scripts/vfx/fire.gd")
const RANGE := 26.0

var active := false
var _jet: CPUParticles3D
var _splash: CPUParticles3D

func _ready() -> void:
	_jet = Fire.particles(Color(0.6, 0.82, 1.0, 0.85), 70, 0.75, 0.7, false)
	_jet.spread = 4.0
	_jet.gravity = Vector3(0, -12, 0)
	_jet.emitting = false
	add_child(_jet)
	_splash = Fire.particles(Color(0.9, 0.95, 1.0, 0.6), 30, 0.7, 1.4, false)
	_splash.spread = 70.0
	_splash.initial_velocity_min = 2.0
	_splash.initial_velocity_max = 5.0
	_splash.emitting = false
	add_child(_splash)

## Mira no foco à frente mais próximo e o enfraquece.
func spray(car: Node3D, fires: Array, delta: float) -> void:
	_jet.emitting = active
	_splash.emitting = false
	if not active:
		return
	var from: Vector3 = car.global_position + Vector3.UP * 3.0 + car.global_transform.basis.z * 2.0
	var forward := car.global_transform.basis.z
	var target := car.global_position + forward * 16.0
	var hit: Node3D = null
	var best := RANGE
	for fire: Node3D in fires:
		var offset := fire.global_position - car.global_position
		var distance := offset.length()
		if fire.power > 0 and distance < best and forward.dot(offset.normalized()) > 0.3:
			best = distance
			hit = fire
	if hit:
		target = hit.global_position + Vector3.UP
		hit.douse(delta * 0.3)
		_splash.global_position = target
		_splash.emitting = true
	var flight := 0.65
	var velocity := (target - from) / flight
	velocity.y += 6.0 * flight
	_jet.global_position = from
	_jet.direction = velocity.normalized()
	_jet.initial_velocity_min = velocity.length() * 0.95
	_jet.initial_velocity_max = velocity.length() * 1.05
