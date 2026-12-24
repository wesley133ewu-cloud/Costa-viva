extends RefCounted
const MISSION := {
	"id": "m5", "name": "Oficina do Beto", "giver": "Beto", "reward": 1000,
	"start": "beto",
	"intro": [
		{"who": "Beto", "line": "Olha o tamanho desse menino! Entra, a casa ainda é sua."},
		{"who": "Rafa", "line": "Trouxe a escritura. Mas primeiro quero ver se a oficina ainda funciona."},
		{"who": "Beto", "line": "Arranja um carro, encosta aqui dentro e muda o que quiser. Depois a gente testa."},
	],
	"steps": [
		{"do": "tune", "at": Vector2(96, 160), "text": "Personalize um carro na oficina."},
		{"do": "go", "at": Vector2(64, 192), "car": true, "limit": 75.0, "text": "Teste o carro: primeiro ponto."},
		{"do": "go", "at": Vector2(128, 256), "car": true, "keep": true, "text": "Teste o carro: segundo ponto."},
		{"do": "go", "at": Vector2(192, 192), "car": true, "keep": true, "text": "Teste o carro: terceiro ponto."},
		{"do": "go", "at": Vector2(92, 160), "car": true, "keep": true, "text": "Volte para a oficina."},
		{"do": "talk", "npc": "beto", "text": "Fale com o Beto.", "scene": [
			{"who": "Beto", "line": "Anda que é uma beleza. Agora deixa eu ver essa escritura."},
			{"who": "Beto", "line": "Espera. Essa assinatura aqui embaixo... não é do seu pai."},
			{"who": "Rafa", "line": "Então de quem é?"},
			{"who": "Beto", "line": "De alguém que sabe falsificar muito bem. E que trabalha para a Viana."},
		]},
	],
}
