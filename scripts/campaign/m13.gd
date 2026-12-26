extends RefCounted
const MISSION := {
	"id": "m13", "name": "A Última Oferta", "giver": "Osvaldo", "reward": 4000,
	"start": "osvaldo",
	"intro": [
		{"who": "Osvaldo", "line": "Apareceu um comprador de fora. Oferece dinheiro vivo, casa por casa, de noite.", "walk": true},
		{"who": "Rafa", "line": "Quem atende a porta?"},
		{"who": "Osvaldo", "line": "O mensageiro dele acabou de sair daqui. Descobre pra onde ele volta.", "close": true},
	],
	"steps": [
		{"do": "car", "text": "Arrume um carro."},
		{"do": "tail", "from": Vector2(0, -192), "route": [Vector2(0, 0), Vector2(192, 0), Vector2(192, -128)], "speed": 10.0,
			"text": "Siga o mensageiro sem chegar perto demais."},
		{"do": "fight", "at": Vector2(235, -128), "count": 4, "text": "Acabe com a festa do comprador."},
		{"do": "talk", "npc": "osvaldo", "text": "Volte e conte ao Seu Osvaldo.", "scene": [
			{"who": "Rafa", "line": "O comprador pegou a primeira balsa. Disse que o bairro dá trabalho demais."},
			{"who": "Osvaldo", "line": "Dá mesmo. É o melhor elogio que já ouvi.", "close": true},
		]},
	],
	"outro_with": "osvaldo",
	"outro": [
		{"pan": [Vector3(-10, 45, -130), Vector3(-35, 22, -165), Vector3(-58, 3, -200)], "line": "Sábado. A Vila da Ladeira inteira na rua."},
		{"who": "Osvaldo", "line": "Teu pai dizia que casa não é parede. É quem abre a porta quando você bate.", "walk": true},
		{"who": "Rafa", "line": "Então eu tenho casa em tudo que é canto.", "close": true},
		{"title": "FIM", "line": "Obrigado por jogar Coastline. Os trabalhos extras continuam pela cidade."},
	],
}
