extends RefCounted
const MISSION := {
	"id": "m6", "name": "A Assinatura", "giver": "Beto", "reward": 1200,
	"start": "beto",
	"bonus": {"kind": "limpo", "reward": 300, "text": "não seja visto cometendo crimes"},
	"intro": [
		{"title": "CAPÍTULO 2", "line": "A Assinatura"},
		{"who": "Beto", "line": "Passei a noite olhando essa escritura. Quem imitou a letra do seu pai sabia o que estava fazendo."},
		{"who": "Rafa", "line": "Alguém do cartório?", "close": true},
		{"who": "Beto", "line": "O Seu Osvaldo conhece todo mundo de lá. Pergunta pra ele."},
	],
	"steps": [
		{"do": "talk", "npc": "osvaldo", "text": "Pergunte ao Seu Osvaldo sobre o cartório.", "scene": [
			{"who": "Osvaldo", "line": "O nome é Lemos. Escrivão. Ano passado andava de ônibus, agora tem um cupê vermelho.", "walk": true},
			{"who": "Rafa", "line": "E pra onde vai esse cupê?"},
			{"who": "Osvaldo", "line": "Sai do Centro e some pelos lados do porto. Vai atrás, mas de longe.", "zoom": true},
		]},
		{"do": "car", "text": "Arrume um carro."},
		{"do": "tail", "from": Vector2(0, 0), "route": [Vector2(192, 0), Vector2(384, 0), Vector2(384, 128)], "speed": 10.0,
			"text": "Siga o cupê vermelho, nem perto nem longe demais."},
		{"do": "sneak", "at": Vector2(525, 109), "guards": [[Vector2(463, 64), Vector2(463, 164)], [Vector2(491, 164), Vector2(491, 64)]],
			"text": "Entre no pátio a pé, sem ser visto."},
		{"do": "use", "at": Vector2(525, 109), "label": "EXAMINAR", "text": "Examine a pasta que o Lemos deixou."},
		{"do": "talk", "npc": "nando", "text": "Mostre os recibos ao Nando.", "scene": [
			{"who": "Rafa", "line": "Recibos. A Viana pagou o Lemos pela escritura falsa."},
			{"who": "Nando", "line": "Recibos... Que bom. Que bom mesmo.", "close": true},
			{"who": "Rafa", "line": "Tá tudo bem contigo?"},
			{"who": "Nando", "line": "Tá. Só cansaço.", "zoom": true},
		]},
	],
}
