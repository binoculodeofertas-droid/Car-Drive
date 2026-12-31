extends Node3D
## Semáforos: alternam o verde entre as duas direções; o trânsito obedece.

const City := preload("res://scripts/world/city.gd")
const Lights := preload("res://scripts/vfx/car_lights.gd")
const CYCLE := 18.0
const YELLOW := 2.0
const COLORS := [Color(0.15, 1.0, 0.4), Color(1.0, 0.75, 0.1), Color(1.0, 0.1, 0.05)]

var clock := 0.0
var _dots: Array = [[], []]   # por eixo: 0 = ruas em X, 1 = ruas em Z

## 0 verde, 1 amarelo, 2 vermelho para quem anda no eixo (0 = X, 1 = Z).
func state_of(axis: int) -> int:
	var t := fmod(clock + axis * CYCLE / 2.0, CYCLE)
	if t < CYCLE / 2.0 - YELLOW:
		return 0
	return 1 if t < CYCLE / 2.0 else 2

func _ready() -> void:
	for i in City.BLOCKS:
		for j in City.BLOCKS:
			var corner := Vector3((i * 3 + 1) * City.TILE + 0.6, 0, (j * 3 + 1) * City.TILE + 0.6)
			for axis in 2:
				for k in 3:
					var dot := Lights.glow(COLORS[k], 0.6)
					dot.position = corner + Vector3(-0.45 if axis == 1 else 0.0, 4.6 - k * 0.3, -0.45 if axis == 0 else 0.0)
					dot.visibility_range_end = 120.0
					add_child(dot)
					_dots[axis].append([dot, k])

func _physics_process(delta: float) -> void:
	clock += delta
	for axis in 2:
		var now := state_of(axis)
		for entry in _dots[axis]:
			entry[0].visible = entry[1] == now
