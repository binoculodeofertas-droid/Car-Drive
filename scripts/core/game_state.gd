extends RefCounted
## Progresso e preferências salvos no aparelho.

const Campaign := preload("res://scripts/data/campaign.gd")
const Vehicles := preload("res://scripts/data/vehicles.gd")
const PATH := "user://protocolo_cinza_mission_progress_v1.json"
const OLD_PATH := "user://save.json"

var credits := 0
var done := {}
var operator := "CORREDOR"
var vehicle := "RUNNER_COUPE"
var owned: Array = ["FIRE_TRUCK", "POLICE_SUV", "RUNNER_COUPE", "CIVIL_SEDAN"]
var integrity := {}
var settings := {"quality": 0, "fps": 60, "time": 0, "rain": false, "volume": 8, "shake": true, "show_fps": false, "sensitivity": 1.0}

func load_game() -> void:
	var path := PATH if FileAccess.file_exists(PATH) else OLD_PATH
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return
	credits = int(data.get("credits", data.get("money", 0)))
	done = data.get("done", {})
	operator = data.get("operator", operator)
	vehicle = data.get("vehicle", vehicle)
	owned = data.get("owned", owned)
	integrity = data.get("integrity", {})
	settings.merge(data.get("settings", {}), true)

func save() -> void:
	# Grava num arquivo temporário e troca, para não corromper se o app fechar no meio.
	var file := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if not file:
		return
	file.store_string(JSON.stringify({"version": 1, "credits": credits, "done": done, "operator": operator,
		"vehicle": vehicle, "owned": owned, "integrity": integrity, "settings": settings}))
	file.close()
	DirAccess.rename_absolute(PATH + ".tmp", PATH)

func done_in_phase(phase: int) -> int:
	var n := 0
	for i in Campaign.PER_PHASE:
		if done.has(Campaign.mission(phase, i).id):
			n += 1
	return n

## Fase liberada com 6 missões concluídas na anterior.
func unlocked(phase: int) -> bool:
	return phase == 0 or done_in_phase(phase - 1) >= 6

func complete(data: Dictionary) -> int:
	var value: int = data.reward if not done.has(data.id) else data.reward / 4
	credits += value
	done[data.id] = true
	save()
	return value

func buy(id: String) -> bool:
	var price: int = Vehicles.SPECS[id].price
	if id in owned or credits < price:
		return false
	credits -= price
	owned.append(id)
	save()
	return true
