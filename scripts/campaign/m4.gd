extends RefCounted
const MISSION := {
	"id": "m4", "name": "Estrada do Interior", "giver": "Nando", "reward": 800,
	"start": "nando",
	"intro": [
		{"pan": [Vector3(-700, 60, 60), Vector3(-760, 45, 140), Vector3(-900, 0, 60)], "line": "O interior alimenta a cidade. E também é nele que a Viana quer passar a nova rodovia."},
		{"who": "Nando", "line": "Pega a estrada de terra a oeste. A fazenda do Seu Zé é a Boa Vista."},
	],
	"steps": [
		{"do": "go", "at": Vector2(-850, 86), "car": true, "text": "Dirija até a Fazenda Boa Vista."},
		{"do": "talk", "npc": "ze", "text": "Converse com o Seu Zé.", "scene": [
			{"who": "Zé", "line": "Seu pai deixou uma pasta comigo. Disse que um dia alguém vinha buscar."},
			{"who": "Rafa", "line": "E o senhor nunca abriu?"},
			{"who": "Zé", "line": "Palavra é palavra. Antes, me leva estes queijos no Sítio Três Irmãos."},
		]},
		{"do": "use", "at": Vector2(-860, 248), "label": "ENTREGAR", "text": "Entregue os queijos no Sítio Três Irmãos."},
		{"do": "talk", "npc": "ze", "text": "Volte para pegar a pasta.", "scene": [
			{"who": "Zé", "line": "Aqui está. Escritura da oficina e da rua inteira em volta."},
			{"who": "Rafa", "line": "Então ninguém pode vender aquilo sem mim."},
		]},
		{"do": "talk", "npc": "nando", "text": "Volte à cidade e fale com o Nando.", "scene": [
			{"who": "Nando", "line": "Escritura! Isso muda tudo. Mostra para o Beto."},
		]},
	],
}
