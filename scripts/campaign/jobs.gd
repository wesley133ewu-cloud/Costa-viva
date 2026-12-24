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
]
