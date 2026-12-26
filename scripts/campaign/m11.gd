extends RefCounted
const MISSION := {
	"id": "m11", "name": "O Pregão", "giver": "Duarte", "reward": 5000,
	"start": "duarte",
	"intro": [
		{"title": "ÚLTIMO CAPÍTULO", "line": "O Pregão"},
		{"pan": [Vector3(360, 60, -20), Vector3(310, 35, -70), Vector3(256, 2, -128)],
			"line": "Arena Maré. Hoje a Viana quer vender o bairro inteiro num leilão fechado."},
		{"who": "Duarte", "line": "A corregedoria chega em vinte minutos. Se o Viana sair antes, ele some."},
		{"who": "Rafa", "line": "Ele não vai a lugar nenhum.", "close": true},
	],
	"steps": [
		{"do": "go", "at": Vector2(196, -128), "car": true, "text": "Vá até a Arena Maré."},
		{"do": "fight", "at": Vector2(235, -128), "count": 5, "text": "Passe pelos seguranças da Viana."},
		{"do": "car", "text": "O Viana fugiu! Entre em um carro."},
		{"do": "ram", "from": Vector2(192, 0), "route": [Vector2(0, 0), Vector2(0, 192), Vector2(-192, 192), Vector2(-192, 320)],
			"speed": 14.0, "model": "rally_sedan_quindim", "paint": 3, "text": "Pare o carro do Viana batendo nele."},
		{"do": "talk", "npc": "viana", "here": true, "text": "Confronte o Viana.", "scene": [
			{"who": "Viana", "line": "Você não faz ideia de com quem está mexendo. Essa cidade tem dono.", "close": true},
			{"who": "Rafa", "line": "Tem. E hoje todo mundo veio cobrar."},
			{"who": "Duarte", "line": "Ricardo Viana, o livro está com a corregedoria. O pregão acabou."},
			{"who": "Viana", "line": "Meus advogados vão...", "zoom": true},
			{"who": "Duarte", "line": "Vão precisar ser muito bons. E arrumar outro escrivão."},
		]},
	],
	"outro_with": "beto",
	"outro": [
		{"pan": [Vector3(55, 22, 200), Vector3(72, 11, 178), Vector3(96, 3, 160)], "line": "Uma semana depois."},
		{"who": "Beto", "line": "Chegou a placa nova. Lê aí.", "walk": true},
		{"who": "Rafa", "line": "Oficina Antônio e Filho.", "close": true},
		{"who": "Beto", "line": "Seu pai ia fingir que não chorou."},
		{"who": "Rafa", "line": "A Maré, a Ladeira, o Seu Zé, o Capitão... ninguém vendeu."},
		{"who": "Beto", "line": "E o Nando passa aqui toda manhã pra pagar o que deve. De vassoura na mão.", "close": true},
		{"title": "FIM DO CAPÍTULO 3", "line": "Falta varrer as sobras. O Capitão Duarte quer falar com você."},
	],
}
