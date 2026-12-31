extends RefCounted
## Operações: missões longas, de várias etapas, de carro e a pé.
## Etapas: drive (chegar de carro), approach (ir a pé até a pessoa), board (voltar ao carro),
## lose (despistar a polícia), stop (parar o suspeito).

const LIST := [
	{"id": "op-1", "title": "Resgate sob Pressão", "reward": 1500, "min_integrity": 55.0,
		"about": "Há um ferido do outro lado da cidade. Chegue, desça, busque a pessoa e leve-a ao hospital sem destruir o carro.",
		"stages": [
			{"do": "drive", "text": "Corra até o local do chamado", "time": 55.0},
			{"do": "approach", "text": "Desça do carro e alcance o ferido", "time": 25.0, "who": "Female_Adult_07"},
			{"do": "board", "text": "Volte ao carro com o ferido", "time": 30.0},
			{"do": "drive", "text": "Leve ao hospital com cuidado", "time": 65.0}]},
	{"id": "op-2", "title": "O Contato", "reward": 2400, "min_integrity": 45.0,
		"about": "Um informante só fala pessoalmente. Depois do encontro a polícia corrompida virá atrás de vocês.",
		"stages": [
			{"do": "drive", "text": "Vá ao ponto de encontro", "time": 50.0},
			{"do": "approach", "text": "A pé, fale com o informante", "time": 22.0, "who": "Business_Male_01"},
			{"do": "board", "text": "Leve o informante até o carro", "time": 25.0},
			{"do": "lose", "text": "Despiste as duas viaturas", "time": 90.0, "units": 2},
			{"do": "drive", "text": "Chegue ao esconderijo", "time": 50.0}]},
	{"id": "op-3", "title": "Caçada Final", "reward": 4000, "min_integrity": 35.0,
		"about": "Pare o carro em fuga, renda o motorista a pé e leve-o à delegacia.",
		"stages": [
			{"do": "stop", "text": "Alcance e pare o suspeito (bata nele)", "time": 100.0},
			{"do": "approach", "text": "Desça e renda o suspeito", "time": 20.0, "who": "Male_Adult_01"},
			{"do": "board", "text": "Coloque o suspeito no carro", "time": 25.0},
			{"do": "lose", "text": "Os comparsas chegaram: despiste-os", "time": 80.0, "units": 3},
			{"do": "drive", "text": "Entregue na delegacia", "time": 55.0}]},
]
