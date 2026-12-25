extends RefCounted
const MISSION := {
	"id": "m7", "name": "Quebra-Quebra", "giver": "Nando", "reward": 1400,
	"start": "nando",
	"bonus": {"kind": "inteiro", "value": 60.0, "reward": 300, "text": "termine com mais de 60 de vida"},
	"intro": [
		{"who": "Nando", "line": "Rafa! Ligaram da oficina. Tem uns caras quebrando tudo agora!", "close": true},
		{"who": "Rafa", "line": "Quantos?"},
		{"who": "Nando", "line": "O bastante. Corre!"},
	],
	"steps": [
		{"do": "go", "at": Vector2(80, 160), "car": true, "limit": 90.0, "text": "Chegue à oficina antes que destruam tudo."},
		{"do": "fight", "at": Vector2(80, 160), "count": 3, "text": "Derrube os capangas da Viana."},
		{"do": "talk", "npc": "beto", "text": "Veja como o Beto está.", "scene": [
			{"who": "Beto", "line": "Chegou na hora. Mais um pouco e levavam as ferramentas do seu pai."},
			{"who": "Rafa", "line": "Eles sabiam dos recibos. Quem contou?"},
			{"who": "Beto", "line": "Não sei. Mas tem coisa pior. Ligaram da praça: jogaram o Nando numa van.", "close": true},
			{"who": "Rafa", "line": "Pra onde?"},
			{"who": "Beto", "line": "Pro porto.", "zoom": true},
		]},
	],
}
