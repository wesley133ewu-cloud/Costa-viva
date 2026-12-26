extends RefCounted
## Repeatable side jobs: same format as the missions, paid every time.
const JOBS := [
	{"id": "entrega", "name": "Entrega Expressa", "job": true, "reward": 180, "start": "duarte", "steps": [
		{"do": "car", "text": "Entre em um veículo."},
		{"do": "go", "at": Vector2(-137, 32), "car": true, "limit": 90.0, "text": "Entregue no estacionamento antes do tempo."},
	]},
	{"id": "corrida", "name": "Corrida do Interior", "job": true, "reward": 300, "start": "ze", "steps": [
		{"do": "car", "text": "Entre em um veículo."},
		{"do": "go", "at": Vector2(-895, -5), "car": true, "limit": 120.0, "text": "Corrida: 1 de 5."},
		{"do": "go", "at": Vector2(-800, 130), "car": true, "keep": true, "text": "Corrida: 2 de 5."},
		{"do": "go", "at": Vector2(-800, 340), "car": true, "keep": true, "text": "Corrida: 3 de 5."},
		{"do": "go", "at": Vector2(-960, 175), "car": true, "keep": true, "text": "Corrida: 4 de 5."},
		{"do": "go", "at": Vector2(-895, -5), "car": true, "keep": true, "text": "Corrida: 5 de 5."},
	]},
	{"id": "desafio", "name": "Desafio de Direção", "job": true, "reward": 350, "start": "beto", "steps": [
		{"do": "car", "text": "Entre em um veículo."},
		{"do": "go", "at": Vector2(0, 192), "car": true, "limit": 70.0, "text": "Desafio: 1 de 4."},
		{"do": "go", "at": Vector2(-192, 192), "car": true, "keep": true, "text": "Desafio: 2 de 4."},
		{"do": "go", "at": Vector2(0, 320), "car": true, "keep": true, "text": "Desafio: 3 de 4."},
		{"do": "go", "at": Vector2(92, 160), "car": true, "keep": true, "text": "Desafio: 4 de 4."},
	]},
	{"id": "seguranca", "name": "Vigia da Vila", "job": true, "reward": 250, "start": "osvaldo", "steps": [
		{"do": "fight", "at": Vector2(-64, -192), "count": 3, "text": "Expulse os arruaceiros da Vila da Ladeira."},
	]},
	{"id": "porto", "name": "Carga no Cais", "job": true, "reward": 280, "start": Vector2(400, 96), "steps": [
		{"do": "car", "text": "Entre em um veículo."},
		{"do": "use", "at": Vector2(463, 109), "label": "CARREGAR", "text": "Desça e carregue a encomenda no cais."},
		{"do": "car", "text": "Volte para o carro."},
		{"do": "go", "at": Vector2(92, 160), "car": true, "limit": 120.0, "text": "Entregue na oficina antes do prazo."},
	]},
	{"id": "aeroporto", "name": "Passageiro do Aeroporto", "job": true, "reward": 320, "start": Vector2(375, 9), "steps": [
		{"do": "car", "text": "Entre em um veículo."},
		{"do": "go", "at": Vector2(384, 0), "car": true, "text": "Pare na esquina para o passageiro subir."},
		{"do": "go", "at": Vector2(-64, -192), "car": true, "limit": 110.0, "text": "Leve o passageiro até a Vila a tempo."},
	]},
	{"id": "remedios", "name": "Remédios da Vila", "job": true, "reward": 260, "start": Vector2(-9, 201), "steps": [
		{"do": "car", "text": "Entre em um veículo."},
		{"do": "go", "at": Vector2(-137, 32), "car": true, "text": "Busque a encomenda da farmácia."},
		{"do": "go", "at": Vector2(-64, -192), "car": true, "limit": 90.0, "text": "Entregue na Vila antes que seja tarde."},
	]},
	{"id": "racha", "name": "Racha do Litoral", "job": true, "reward": 500, "start": Vector2(9, 329), "steps": [
		{"do": "car", "text": "Entre em um carro rápido."},
		{"do": "go", "at": Vector2(0, 327), "car": true, "text": "Alinhe na largada."},
		{"do": "race", "from": Vector2(0, 320), "route": [Vector2(-192, 320), Vector2(-192, 192), Vector2(0, 192), Vector2(0, 320)],
			"speed": 12.5, "text": "Passe pelos pontos antes do rival."},
	]},
]
