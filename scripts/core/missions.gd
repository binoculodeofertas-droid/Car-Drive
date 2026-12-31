extends Node3D
## Execução das missões e do modo livre.

signal message(text: String)
signal ended(success: bool, value: int)
signal progressed

const City := preload("res://scripts/world/city.gd")
const Traffic := preload("res://scripts/world/traffic.gd")
const Fire := preload("res://scripts/vfx/fire.gd")

var car: VehicleBody3D
var state
var data := {}
var targets: Array[Vector3] = []
var fires: Array = []
var suspects: Array = []
var police: Array = []
var time_left := 0.0
var progress := 0.0
var busted := 0.0
var siren := false
var loaded := false
var _rng := RandomNumberGenerator.new()

func active() -> bool:
	return not data.is_empty()

func clear() -> void:
	for node in fires + suspects + police:
		node.queue_free()
	fires.clear()
	suspects.clear()
	police.clear()
	targets.clear()
	data = {}
	time_left = 0.0
	progress = 0.0
	busted = 0.0
	loaded = false
	progressed.emit()

func road_point(near: float = 60.0, far: float = 200.0) -> Vector3:
	for attempt in 200:
		var road := _rng.randi_range(0, City.BLOCKS) * 3 * City.TILE + City.TILE / 2
		var along := _rng.randf_range(City.TILE, City.SIZE - City.TILE)
		var p := Vector3(road, 0, along) if _rng.randf() < 0.5 else Vector3(along, 0, road)
		var d := p.distance_to(car.global_position)
		if d > near and d < far:
			return p
	return Vector3(City.TILE / 2, 0, City.TILE * 2)

func start(mission: Dictionary) -> void:
	clear()
	data = mission
	_rng.seed = hash(mission.id)
	match data.type:
		"REACH_ZONE":
			var total := 0.0
			var last := car.global_position
			for i in data.count:
				var p := road_point()
				total += absf(p.x - last.x) + absf(p.z - last.z)
				last = p
				targets.append(p)
			time_left = 20.0 + total / (9.0 * data.level)
		"EXTINGUISH":
			var total := 0.0
			for i in data.count:
				var p := road_point(50.0, 170.0)
				var fire := Fire.new()
				add_child(fire)
				# Encostado na calçada, para o caminhão poder chegar.
				var along_z := int(p.x / City.TILE) % 3 == 0
				fire.position = p + (Vector3(5.5, 0, 0) if along_z else Vector3(0, 0, 5.5))
				fires.append(fire)
				total += p.distance_to(car.global_position)
			time_left = 45.0 + total / 8.0 + data.count * 8.0
		"STOP_SUSPECTS":
			for i in data.count:
				suspects.append(_bot("coupe_sport", "flee", 10.0 + 3.0 * data.level, i))
			time_left = 100.0 + data.count * 45.0
		"ESCAPE_SPEED":
			time_left = data.count * 3.0 + 30.0
			police.append(_bot("police_cruiser", "chase", 12.0 * data.level, 0))
		"STEAL_DELIVER":
			targets.append(road_point())
			time_left = 110.0
	message.emit(data.title)
	progressed.emit()

func _bot(model: String, mode: String, speed: float, index: int) -> Node3D:
	var bot := Traffic.new()
	bot.model = model
	bot.cruise = speed
	bot.chase = mode == "chase"
	bot.flee = mode == "flee"
	bot.player = car
	var i := clampi(roundi(car.global_position.x / 48.0) + (2 if mode == "flee" else 3), 0, City.BLOCKS)
	if absf(i * 48.0 - car.global_position.x) < 60:
		i = (i + 3) % (City.BLOCKS + 1)
	var j := (index * 2 + 2) % City.BLOCKS
	bot.setup(Vector2i(i, j), Vector2i(i, j + 1), hash(data.id) + index)
	add_child(bot)
	return bot

func nearest() -> Vector3:
	var list: Array[Vector3] = []
	if data.get("type", "") == "STOP_SUSPECTS":
		for s in suspects:
			if s.health > 0:
				list.append(s.global_position)
	elif data.get("type", "") == "EXTINGUISH":
		for f in fires:
			if f.power > 0:
				list.append(f.global_position)
	elif data.get("type", "") == "REACH_ZONE" and not targets.is_empty():
		list.append(targets[0])
	else:
		list = targets
	var best := Vector3.ZERO
	var best_distance := 1.0e9
	for p in list:
		var d := p.distance_to(car.global_position)
		if d < best_distance:
			best = p
			best_distance = d
	return best

func status() -> String:
	if not active():
		return "Modo livre: explore Porto Sul"
	match data.type:
		"REACH_ZONE": return "Faltam %d checkpoint(s)" % targets.size()
		"EXTINGUISH": return "Focos ativos: %d  (segure ÁGUA)" % fires.filter(func(f): return f.power > 0).size()
		"STOP_SUSPECTS": return "Suspeitos: %d  (sirene perto ou bata)" % suspects.filter(func(s): return s.health > 0).size()
		"ESCAPE_SPEED": return "Acima de 70 km/h: %d / %d s" % [int(progress), data.count]
	return "Entregue a carga" if loaded else "Recolha a carga"

func _finish(success: bool, reason: String) -> void:
	var value := 0
	if success:
		value = state.complete(data)
	message.emit("Missão concluída! +%d créditos" % value if success else reason)
	clear()
	ended.emit(success, value)

func _physics_process(delta: float) -> void:
	if not active():
		return
	time_left -= delta
	if time_left <= 0:
		_finish(false, "Tempo esgotado")
		return
	var here := car.global_position
	here.y = 0
	var speed := car.linear_velocity.length()
	for unit in police:
		if unit.global_position.distance_to(here) < 9.0 and speed < 4.0:
			busted += delta
		else:
			busted = maxf(0.0, busted - delta)
		if busted > 3.0:
			_finish(false, "Você foi detido")
			return
	match data.type:
		"REACH_ZONE":
			if here.distance_to(targets[0]) < 6.0:
				targets.remove_at(0)
				progressed.emit()
				if targets.is_empty():
					_finish(true, "")
		"EXTINGUISH":
			if fires.all(func(f): return f.power <= 0):
				_finish(true, "")
		"STOP_SUSPECTS":
			for s in suspects:
				var d: float = s.global_position.distance_to(here)
				if s.health > 0 and d < 5.5 and speed > 5.0:
					s.health -= 55.0 * delta * speed / 8.0
				elif s.health > 0 and siren and d < 14.0:
					s.health -= 14.0 * delta
			if suspects.all(func(s): return s.health <= 0):
				_finish(true, "")
		"ESCAPE_SPEED":
			if absf(car.forward_speed()) * 3.6 >= 70.0:
				progress += delta
			if progress >= data.count:
				_finish(true, "")
		"STEAL_DELIVER":
			if here.distance_to(targets[0]) < 6.0 and speed < 6.0:
				if loaded:
					_finish(true, "")
					return
				loaded = true
				targets[0] = road_point(120.0, 260.0)
				police.append(_bot("police_cruiser", "chase", 11.0 * data.level, 1))
				message.emit("Carga a bordo. A polícia está vindo!")
				progressed.emit()
