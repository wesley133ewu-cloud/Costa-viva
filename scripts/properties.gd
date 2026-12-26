extends Node3D
## Houses for sale: buy one, then walk in, rest, change clothes and keep cars there.

const City := preload("res://scripts/city.gd")
const Economy := preload("res://scripts/economy.gd")
const Art := preload("res://scripts/theme.gd")
const Interiors := preload("res://scripts/interiors.gd")

const HOMES := [
	{"id": "mare", "name": "Casa na Maré", "near": Vector2(-100, 250), "price": 1500,
		"wall": Color("cfe0d6"), "floor": Color("8c6a4e")},
	{"id": "ladeira", "name": "Sobrado da Ladeira", "near": Vector2(-220, -250), "price": 4000,
		"wall": Color("e6b98f"), "floor": Color("6b4a32")},
	{"id": "mirante", "name": "Casa do Mirante", "near": Vector2(250, -330), "price": 9000,
		"wall": Color("dcdce4"), "floor": Color("4a4e57")},
]

var main: Node
var gates := {} # id -> position in front of the house
var _fronts := {} # id -> direction away from the facade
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
		_fronts[home.id] = at.basis.z.normalized()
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
				return {"label": "CASA", "action": open_home.bind(home.id)}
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


func open_home(id: String) -> void:
	for home in HOMES:
		if home.id == id:
			main.interiors.panel.show_panel(home.name, _home_rows.bind(id))


func _home_rows(id: String) -> Array:
	var rows := [["Entrar em casa", walk_in.bind(id)], ["Descansar e salvar", _rest_and_close.bind(id)]]
	var gate: Vector3 = gates[id]
	var car: CharacterBody3D = main.drive.parked_near(gate, 20.0)
	if car:
		var label: String = Interiors.car_name(car.get_child(0).get_meta("car"))
		rows.append(["Guardar na garagem: %s" % label, store.bind(car)])
	var garage: Array = main.menu.data.garage
	for i in garage.size():
		rows.append(["Retirar %s" % Interiors.car_name(garage[i].model), take_out.bind(id, i)])
	return rows


func walk_in(id: String) -> void:
	main.interiors.panel.close()
	for home in HOMES:
		if home.id == id:
			main.interiors.enter_home(home, gates[id], _fronts[id])


func _rest_and_close(id: String) -> void:
	main.interiors.panel.close()
	rest(id)


## Keeps the car and its parts. A car already in the garage just goes back in.
func store(car: CharacterBody3D) -> void:
	var garage: Array = main.menu.data.garage
	if not car.has_meta("entry"):
		if garage.size() >= Interiors.GARAGE_LIMIT:
			main.interiors.panel.say("Sua garagem está cheia (%d carros)." % Interiors.GARAGE_LIMIT)
			return
		garage.append({"model": car.get_child(0).get_meta("car"), "tune": car.get_meta("tune").duplicate(),
			"damage": car.get_meta("damage", 0.0)})
	main.drive.stow(car)
	main.interiors.panel.say("Carro guardado.")
	main.menu.save()


func take_out(id: String, index: int) -> void:
	var gate: Vector3 = gates[id]
	for along in [Vector3.RIGHT, Vector3.BACK]:
		if main.drive.deliver(main.menu.data.garage[index], gate, along):
			main.interiors.panel.say("O carro está na frente da casa.")
			return
	main.interiors.panel.say("Não há espaço aqui agora.")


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
