extends RefCounted
const MISSION := {
	"id": "m1", "name": "Primeiro Dia na Costa", "giver": "Nando", "reward": 300,
	"start": Vector2(465, -325.5),
	"intro": [
		{"pan": [Vector3(120, 130, 420), Vector3(-60, 70, 300), Vector3(-30, 0, 80)], "line": "Coastline. Dez anos depois, o cheiro de maresia continua o mesmo."},
		{"who": "Rafa", "line": "O Nando disse que me esperava na praça. Primeiro, sair deste aeroporto."},
	],
	"steps": [
		{"do": "leave_airport", "text": "Saia do aeroporto."},
		{"do": "car", "text": "Arrume um meio de transporte."},
		{"do": "go", "at": Vector2(-22, 128), "car": true, "text": "Dirija até a praça."},
		{"do": "talk", "npc": "nando", "text": "Fale com o Nando.", "scene": [
			{"who": "Nando", "line": "Rafa! Olha só, voltou mesmo. Achei que era conversa."},
			{"who": "Rafa", "line": "O Beto escreveu. Disse que a oficina do meu pai está em risco."},
			{"who": "Nando", "line": "Não é só a oficina. Uma tal de Viana Empreendimentos quer o bairro inteiro."},
			{"who": "Nando", "line": "Toma uns trocados para começar. Amanhã eu te mostro como a cidade está."},
		]},
	],
}
