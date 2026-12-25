extends RefCounted
const MISSION := {
	"id": "m10", "name": "Duas Bandeiras", "giver": "Osvaldo", "reward": 2200,
	"start": "osvaldo",
	"bonus": {"kind": "inteiro", "value": 50.0, "reward": 400, "text": "termine com mais de 50 de vida"},
	"intro": [
		{"who": "Osvaldo", "line": "O livro derruba a Viana. Mas se Maré e Ladeira brigarem no dia do pregão, ninguém ouve."},
		{"who": "Rafa", "line": "Então eu junto as duas.", "close": true},
		{"who": "Osvaldo", "line": "Elas não ouvem conversa. Ouvem quem aguenta de pé."},
	],
	"steps": [
		{"do": "fight", "at": Vector2(-32, 146), "count": 2, "skin": "res://assets/characters/hero/gang_mare.png",
			"text": "Na praça, mostre à Maré que você é da área."},
		{"do": "use", "at": Vector2(-32, 146), "label": "FALAR", "text": "Fale com o chefe da Maré.", "scene": [
			{"who": "Chefe da Maré", "line": "Bate direito pra quem passou dez anos fora."},
			{"who": "Rafa", "line": "A Viana compra a Ladeira hoje e a Maré amanhã.", "close": true},
			{"who": "Chefe da Maré", "line": "Se a Ladeira for, a gente vai. Primeiro quero ver eles toparem."},
		]},
		{"do": "go", "at": Vector2(-64, -192), "car": true, "limit": 110.0, "text": "Leve o recado à Ladeira antes que a Maré mude de ideia."},
		{"do": "use", "at": Vector2(-64, -192), "label": "CONVIDAR", "text": "Chame a Ladeira para o pregão.", "scene": [
			{"who": "Chefe da Ladeira", "line": "A Maré mandou convite? O mundo vai acabar."},
			{"who": "Rafa", "line": "Vai, se ninguém aparecer. Começando pela sua rua."},
			{"who": "Chefe da Ladeira", "line": "A gente aparece. Mas a briga com eles continua depois.", "zoom": true},
		]},
		{"do": "talk", "npc": "osvaldo", "text": "Volte ao Seu Osvaldo.", "scene": [
			{"who": "Rafa", "line": "As duas vão estar lá."},
			{"who": "Osvaldo", "line": "Seu pai tentou isso por cinco anos. Agora procura o Capitão Duarte.", "close": true},
		]},
	],
}
