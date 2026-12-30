extends Node
## Sequência de missões: entrega, táxi, corrida e coleta.

signal message(text: String)
signal progressed

const City := preload("res://scripts/city.gd")
enum { DELIVERY, TAXI, RACE, COLLECT }

var car: VehicleBody3D
var money := 0
var completed := 0
var type := DELIVERY
var loaded := false
var time_left := 0.0
var targets: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()

func start() -> void:
	_rng.randomize()
	_next()

func random_road_point() -> Vector3:
	while true:
		var road := _rng.randi_range(0, City.BLOCKS) * 3 * City.TILE + City.TILE / 2
		var along := _rng.randf_range(City.TILE, City.SIZE - City.TILE)
		var p := Vector3(road, 0, along) if _rng.randf() < 0.5 else Vector3(along, 0, road)
		if p.distance_to(car.global_position) > 90.0:
			return p
	return Vector3.ZERO

func _next() -> void:
	type = completed % 4
	loaded = false
	time_left = 0.0
	targets.clear()
	if type == COLLECT:
		for i in 6:
			targets.append(random_road_point())
		time_left = 160.0
	else:
		targets.append(random_road_point())
		if type == RACE:
			var d := targets[0] - car.global_position
			time_left = 10.0 + (absf(d.x) + absf(d.z)) / 15.0
	progressed.emit()

func nearest() -> Vector3:
	var best := targets[0]
	for p in targets:
		if p.distance_to(car.global_position) < best.distance_to(car.global_position):
			best = p
	return best

func title() -> String:
	match type:
		DELIVERY: return "Entrega: leve o pacote" if loaded else "Entrega: busque o pacote"
		TAXI: return "Táxi: leve o passageiro (pare no destino)" if loaded else "Táxi: pare para pegar o passageiro"
		RACE: return "Corrida contra o tempo"
	return "Coleta: faltam %d" % targets.size()

func _finish(value: int) -> void:
	money += value
	completed += 1
	message.emit("Missão concluída! +R$ %d" % value)
	_next()

func _physics_process(delta: float) -> void:
	if targets.is_empty():
		return
	if time_left > 0:
		time_left -= delta
		if time_left <= 0:
			message.emit("Tempo esgotado! Tente de novo")
			_next()
			return
	var here := car.global_position
	here.y = 0
	if type == COLLECT:
		for i in range(targets.size() - 1, -1, -1):
			if here.distance_to(targets[i]) < 5.0:
				targets.remove_at(i)
				progressed.emit()
		if targets.is_empty():
			_finish(400)
		return
	if here.distance_to(targets[0]) > 6.0:
		return
	if type == TAXI and car.linear_velocity.length() > 2.0:
		return
	if type == RACE:
		_finish(250)
	elif not loaded:
		loaded = true
		message.emit("Passageiro a bordo" if type == TAXI else "Pacote recolhido")
		targets[0] = random_road_point()
		progressed.emit()
	else:
		_finish(300 if type == TAXI else 200)
