extends RefCounted
## Os seis veículos e as três classes de operador.

const ORDER := ["FIRE_TRUCK", "POLICE_SUV", "RUNNER_COUPE", "CARGO_TRUCK", "CITY_BUS", "CIVIL_SEDAN"]

# accel em m/s², top em m/s, grip = aderência dos pneus, turn = esterço máximo (rad)
const SPECS := {
	"FIRE_TRUCK": {"name": "Caminhão de bombeiros", "model": "real/cars/fire", "scale": 1.0, "mass": 5200.0, "accel": 4.6, "top": 30.0, "brake": 0.75, "grip": 3.0, "turn": 0.52, "gears": 6, "price": 0},
	"POLICE_SUV": {"name": "SUV policial", "model": "real/cars/police_suv", "scale": 1.0, "mass": 2100.0, "accel": 7.6, "top": 46.0, "brake": 1.05, "grip": 3.1, "turn": 0.55, "gears": 6, "price": 0},
	"RUNNER_COUPE": {"name": "Cupê esportivo", "model": "vehicles/concept", "scale": 1.0, "mass": 1200.0, "accel": 9.4, "top": 55.0, "brake": 1.15, "grip": 3.2, "turn": 0.58, "gears": 6, "price": 0},
	"CARGO_TRUCK": {"name": "Caminhão de carga", "model": "vehicles/delivery", "scale": 2.1, "mass": 6500.0, "accel": 3.6, "top": 26.0, "brake": 0.6, "grip": 2.8, "turn": 0.48, "gears": 8, "price": 2500},
	"CITY_BUS": {"name": "Ônibus urbano", "model": "", "scale": 1.0, "mass": 8000.0, "accel": 3.0, "top": 23.0, "brake": 0.6, "grip": 2.9, "turn": 0.5, "gears": 5, "price": 4000},
	"CIVIL_SEDAN": {"name": "Sedã civil", "model": "real/cars/sedan", "scale": 1.0, "mass": 1350.0, "accel": 6.2, "top": 42.0, "brake": 1.0, "grip": 3.0, "turn": 0.56, "gears": 5, "price": 0},
}

const CLASSES := {
	"BOMBEIRO": {"vehicle": "FIRE_TRUCK", "action": "ÁGUA", "about": "Apaga incêndios com o jato de água"},
	"POLICIAL": {"vehicle": "POLICE_SUV", "action": "SIRENE", "about": "Persegue e detém suspeitos"},
	"CORREDOR": {"vehicle": "RUNNER_COUPE", "action": "NITRO", "about": "Fuga, carga e alta velocidade"},
}
