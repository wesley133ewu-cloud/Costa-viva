extends RefCounted
const MISSION := {
	"id": "m3", "name": "Entrega no Cais", "giver": "Nando", "reward": 650,
	"start": "nando",
	"intro": [
		{"who": "Nando", "line": "O Duarte não fala com estranho. Mas fala com quem leva a encomenda dele."},
		{"who": "Nando", "line": "Está no estacionamento. Não abre."},
	],
	"steps": [
		{"do": "use", "at": Vector2(-137, 32), "label": "PEGAR", "text": "Pegue a encomenda no estacionamento."},
		{"do": "go", "at": Vector2(406, 26), "car": true, "text": "Leve a encomenda de carro até o porto."},
		{"do": "talk", "npc": "duarte", "text": "Entregue ao Capitão Duarte.", "scene": [
			{"who": "Duarte", "line": "Intacta. Já é mais do que o último garoto conseguiu."},
			{"who": "Rafa", "line": "Quero saber o que a Viana traz pelo porto."},
			{"who": "Duarte", "line": "Máquinas de demolição. Chegam à noite, sem nome na carga."},
			{"who": "Duarte", "line": "Se quer provar alguma coisa, vai precisar de papel. O Seu Zé, no interior, guarda uns."},
		]},
		{"do": "talk", "npc": "nando", "text": "Volte e conte ao Nando.", "scene": [
			{"who": "Rafa", "line": "Máquinas de demolição. Eles não vão esperar ninguém vender."},
			{"who": "Nando", "line": "Então a gente também não espera. Descansa e vai atrás desses papéis."},
		]},
	],
}
