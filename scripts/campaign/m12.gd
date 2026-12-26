extends RefCounted
const MISSION := {
	"id": "m12", "name": "Sobras do Império", "giver": "Duarte", "reward": 3000,
	"start": "duarte",
	"bonus": {"kind": "inteiro", "value": 50.0, "reward": 500, "text": "termine com pelo menos metade da vida"},
	"intro": [
		{"title": "EPÍLOGO", "line": "Sobras do Império"},
		{"who": "Duarte", "line": "O Viana está preso, mas os homens dele não receberam o aviso. Tem gente queimando papel no porto.", "walk": true},
		{"who": "Rafa", "line": "Que papel?"},
		{"who": "Duarte", "line": "Os contratos das casas da Vila. Se virarem cinza, o bairro perde na Justiça.", "close": true},
	],
	"steps": [
		{"do": "car", "text": "Arrume um carro."},
		{"do": "go", "at": Vector2(400, 109), "car": true, "limit": 100.0, "text": "Chegue ao porto antes que queimem tudo."},
		{"do": "sneak", "at": Vector2(525, 109), "guards": [[Vector2(463, 164), Vector2(463, 64)], [Vector2(491, 64), Vector2(491, 164)]],
			"text": "Atravesse o pátio a pé, sem ser visto."},
		{"do": "use", "at": Vector2(525, 109), "label": "PEGAR", "text": "Salve a caixa de contratos."},
		{"do": "fight", "at": Vector2(463, 109), "count": 4, "text": "Eles viram a caixa. Saia do porto na marra."},
		{"do": "talk", "npc": "osvaldo", "text": "Entregue os contratos ao Seu Osvaldo.", "scene": [
			{"who": "Osvaldo", "line": "Trinta e duas casas. A minha é a terceira da pilha."},
			{"who": "Rafa", "line": "Agora ninguém tira.", "close": true},
			{"who": "Osvaldo", "line": "Ninguém tira no papel. Na prática, sempre aparece um esperto.", "zoom": true},
		]},
	],
}
