extends RefCounted
## 12 fases com 10 missões cada (120). As missões são geradas sempre iguais.

const PHASES := ["Centro Cívico", "Docas do Sul", "Viaduto Norte", "Distrito Industrial", "Terminal de Carga",
	"Orla Portuária", "Avenida Central", "Estação de Ônibus", "Pátio de Contêineres", "Complexo Alfandegário",
	"Torre de Controle", "Operação Protocolo Cinza"]
const PER_PHASE := 10
const TYPES := ["REACH_ZONE", "EXTINGUISH", "STOP_SUSPECTS", "ESCAPE_SPEED", "STEAL_DELIVER"]

static func mission(phase: int, index: int) -> Dictionary:
	var type: String = TYPES[(index + phase) % TYPES.size()]
	var level := 1.0 + phase * 0.08 + index * 0.015
	var data := {"id": "%d-%d" % [phase + 1, index + 1], "phase": phase, "index": index, "type": type,
		"level": level, "reward": int(150 + phase * 60 + index * 15), "class": ""}
	match type:
		"REACH_ZONE":
			data.count = 2 + mini(3, phase / 3)
			data.title = "Checkpoints: passe por %d pontos" % data.count
		"EXTINGUISH":
			data.count = 1 + mini(4, (phase + index) / 4)
			data["class"] = "BOMBEIRO"
			data.title = "Incêndio: apague %d foco(s)" % data.count
		"STOP_SUSPECTS":
			data.count = 1 + mini(2, phase / 4)
			data["class"] = "POLICIAL"
			data.title = "Perseguição: detenha %d suspeito(s)" % data.count
		"ESCAPE_SPEED":
			data.count = int(8 + phase + index / 2)
			data["class"] = "CORREDOR"
			data.title = "Fuga: acima de 70 km/h por %d s" % data.count
		"STEAL_DELIVER":
			data.count = 1
			data["class"] = "CORREDOR"
			data.title = "Carga: recolha e entregue sob perseguição"
	return data

static func key(data: Dictionary) -> String:
	return data.id
