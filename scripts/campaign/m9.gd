extends RefCounted
const MISSION := {
	"id": "m9", "name": "Corrida pelo Livro", "giver": "Nando", "reward": 2000,
	"start": "nando",
	"bonus": {"kind": "rapido", "value": 180.0, "reward": 400, "text": "resolva em menos de 3 minutos"},
	"intro": [
		{"title": "CAPÍTULO 3", "line": "A Cidade é Nossa"},
		{"who": "Nando", "line": "O motorista do Viana leva o livro pro interior toda sexta. E ele não recusa um racha.", "walk": true},
		{"who": "Rafa", "line": "E se eu perder?"},
		{"who": "Nando", "line": "Aí eu não conserto nada do que quebrei. Não perde.", "close": true},
	],
	"steps": [
		{"do": "car", "text": "Arrume um carro rápido."},
		{"do": "go", "at": Vector2(-256, 6), "car": true, "text": "Vá até a largada."},
		{"do": "race", "from": Vector2(-256, 0), "route": [Vector2(-384, 0), Vector2(-690, -40), Vector2(-895, -5), Vector2(-800, 130)],
			"speed": 13.0, "text": "Passe pelos pontos antes do motorista da Viana."},
		{"do": "use", "at": Vector2(-800, 130), "label": "PEGAR", "text": "Pegue o livro de pagamentos."},
		{"do": "talk", "npc": "ze", "text": "Leve o livro para o Seu Zé ler.", "scene": [
			{"who": "Zé", "line": "Deixa eu pôr os óculos... Lemos, escrivão. Dois vereadores. Um delegado aposentado."},
			{"who": "Rafa", "line": "Isso derruba a Viana?", "close": true},
			{"who": "Zé", "line": "Isso derruba meio mundo. Guarda com quem não se vende."},
		]},
	],
}
