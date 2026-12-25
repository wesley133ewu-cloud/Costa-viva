extends RefCounted
const MISSION := {
	"id": "m8", "name": "Resgate no Porto", "giver": "Beto", "reward": 1800,
	"start": "beto",
	"intro": [
		{"who": "Beto", "line": "O pátio de contêineres. É pra lá que levam quem eles querem assustar."},
		{"who": "Rafa", "line": "Ele é meu amigo desde os sete anos. Vou buscar.", "close": true},
	],
	"steps": [
		{"do": "go", "at": Vector2(400, 109), "car": true, "text": "Vá até o pátio de contêineres."},
		{"do": "fight", "at": Vector2(463, 109), "count": 4, "text": "Derrube os guardas do pátio."},
		{"do": "escort", "npc": "nando", "from": Vector2(491, 109), "at": Vector2(-22, 128), "stars": 2,
			"text": "A Viana chamou a polícia. Despiste e leve o Nando à praça."},
		{"do": "talk", "npc": "nando", "text": "Fale com o Nando.", "scene": [
			{"who": "Nando", "line": "Antes que você me agradeça... fui eu que contei dos recibos.", "close": true},
			{"who": "Rafa", "line": "Você o quê?", "zoom": true},
			{"who": "Nando", "line": "Eu devia dinheiro pra eles. Disseram que era só avisar. Achei que ninguém ia se machucar."},
			{"who": "Rafa", "line": "Era a oficina do meu pai, Nando."},
			{"who": "Nando", "line": "Eu sei. Por isso vou consertar. O Viana anota cada pagamento num livro, e eu sei quem carrega.", "close": true},
		]},
	],
}
