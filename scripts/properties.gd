extends Node3D
## Houses for sale: buy one, then rest there to heal, pass the time and save.

const City := preload("res://scripts/city.gd")
const Economy := preload("res://scripts/economy.gd")
const Art := preload("res://scripts/theme.gd")

const HOMES := [
	{"id": "mare", "name": "Casa na Maré", "near": Vector2(-100, 250), "price": 1500},
	{"id": "ladeira", "name": "Sobrado da Ladeira", "near": Vector2(-220, -250), "price": 4000},
	{"id": "mirante", "name": "Casa do Mirante", "near": Vector2(250, -330), "price": 9000},
]

var main: Node
var gates := {} # id -> position in front of the house
var _signs := {}
var _confirm := ""
var _confirm_time := 0.0


func _ready() -> void:
	for home in HOMES:
		var best: Dictionary = main.city.houses[0]
		for house: Dictionary in main.city.houses:
			if Vector2(house.at.origin.x, house.at.origin.z).distance_to(home.near) < Vector2(best.at.origin.x, best.at.origin.z).distance_to(home.near):
				best = house
		var at: Transform3D = best.at
		var gate: Vector3 = at * Vector3(0, 0, best.size.y / 2.0 + 5.0)
		gates[home.id] = gate
		var board := Node3D.new()
		board.transform = Transform3D(at.basis, at * Vector3(2.4, 0, best.size.y / 2.0 + 4.0))
		add_child(board)
		var post := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.12, 1.6, 0.12)
		post.mesh = box
		post.position.y = 0.8
		board.add_child(post)
		var text := Label3D.new()
		text.font = Art.body_font()
		text.font_size = 48
		text.outline_size = 14
		text.pixel_size = 0.007
		text.position.y = 1.9
		text.visibility_range_end = 60.0
		board.add_child(text)
		_signs[home.id] = text


func owned(id: String) -> bool:
	return id in main.menu.data.owned


func spawn_point() -> Vector3:
	var id: String = main.menu.data.home
	return gates[id] + Vector3(0, 0.3, 0) if gates.has(id) and owned(id) else City.SPAWN


func offer() -> Dictionary:
	var player: CharacterBody3D = main.player
	for home in HOMES:
		if player.position.distance_to(gates[home.id]) < 3.0:
			if owned(home.id):
				return {"label": "DESCANSAR", "action": rest.bind(home.id)}
			var label := "CONFIRMAR" if _confirm == home.id else "COMPRAR"
			return {"label": label, "action": buy.bind(home.id)}
	return {}


## The first press asks, the second one pays.
func buy(id: String) -> void:
	for home in HOMES:
		if home.id != id or owned(id):
			continue
		var data: Dictionary = main.menu.data
		if int(data.money) < home.price:
			main.missions._announce("%s: R$ %d. Saldo insuficiente." % [home.name, home.price])
		elif _confirm != id:
			_confirm = id
			_confirm_time = 6.0
			main.missions._announce("Comprar %s por R$ %d?" % [home.name, home.price])
		elif Economy.spend(data, home.price):
			_confirm = ""
			data.owned.append(id)
			data.home = id
			main.missions._announce("%s é sua." % home.name)
			main.menu.save()


func rest(id: String) -> void:
	main.menu.data.home = id
	main.player.health = 100.0
	main._day_phase = fposmod(main._day_phase + TAU / 4.0, TAU)
	main._update_day_cycle()
	var fade: ColorRect = main.menu._fade
	fade.modulate.a = 1.0
	create_tween().tween_property(fade, "modulate:a", 0.0, 1.2)
	main.missions._announce("Você descansou. Jogo salvo.")
	main.menu.save()


func _process(delta: float) -> void:
	_confirm_time -= delta
	if _confirm_time <= 0.0:
		_confirm = ""
	if main.menu == null:
		return
	for home in HOMES:
		_signs[home.id].text = "SUA CASA" if owned(home.id) else "À VENDA\nR$ %d" % home.price
