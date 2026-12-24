extends RefCounted
const MISSION := {
	"id": "m2", "name": "Conhecendo a Cidade", "giver": "Nando", "reward": 500,
	"start": "nando",
	"intro": [
		{"who": "Nando", "line": "Passa no Centro, desce até o píer e depois sobe para a Ladeira."},
		{"who": "Nando", "line": "Na Ladeira, procura o Seu Osvaldo. Ele sabe de tudo que acontece aqui."},
	],
	"steps": [
		{"do": "go", "at": Vector2(3.5, 0), "text": "Visite o Centro."},
		{"do": "go", "at": Vector2(-150, 421), "text": "Veja o Píer do Farol."},
		{"do": "go", "at": Vector2(-64, -192), "text": "Suba até a Vila da Ladeira."},
		{"do": "talk", "npc": "osvaldo", "text": "Fale com o Seu Osvaldo.", "scene": [
			{"who": "Osvaldo", "line": "Você é o filho do Antônio. Tem o mesmo jeito de olhar."},
			{"who": "Rafa", "line": "Quem é essa Viana que está comprando tudo?"},
			{"who": "Osvaldo", "line": "Gente de terno. Oferece pouco, e quem recusa começa a ter problema."},
			{"who": "Osvaldo", "line": "A Maré e a Ladeira brigam entre si, e enquanto isso eles avançam."},
			{"who": "Osvaldo", "line": "No cais, o Capitão Duarte vê o que entra e sai. Comece por ele."},
		]},
	],
}
