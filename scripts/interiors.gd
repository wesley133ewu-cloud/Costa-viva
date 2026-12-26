extends Node3D
## Shops and the player's houses. A room is built on the way in and freed on the way out,
## so closed doors cost nothing.

const CarModel := preload("res://scripts/car_model.gd")
const Art := preload("res://scripts/theme.gd")
const Hero := preload("res://scripts/hero_model.gd")
const Economy := preload("res://scripts/economy.gd")
const Stats := preload("res://scripts/stats.gd")
const Look := preload("res://scripts/look.gd")
const ShopPanel := preload("res://scripts/shop_panel.gd")

const ROOM := Vector3(0, 160, 900) # Over the sea, far beyond the streaming distance.
const DOOR_REACH := 2.6
const PLACES := {
	"roupas": {"name": "VENTO SUL ROUPAS", "near": Vector2(0, 100), "button": "ROUPAS",
		"size": Vector2(11, 9), "wall": Color("e3cdb4"), "floor": Color("8c6a4e"), "clerk": "rubro"},
	"barbeiro": {"name": "BARBEARIA DO TIÃO", "near": Vector2(-110, 140), "button": "CORTE",
		"size": Vector2(10, 9), "wall": Color("9fc4c0"), "floor": Color("5a5f66"), "clerk": "noite"},
	"lanchonete": {"name": "LANCHONETE CAIS 9", "near": Vector2(60, 220), "button": "PEDIR",
		"size": Vector2(12, 10), "wall": Color("e8a86c"), "floor": Color("a8a49a"), "clerk": "praia"},
	"academia": {"name": "ACADEMIA MARÉ FORTE", "near": Vector2(-60, 40), "button": "TREINAR",
		"size": Vector2(13, 10), "wall": Color("7d8798"), "floor": Color("3c3f46"), "clerk": "atleta"},
	"carros": {"name": "FAROL VEÍCULOS", "near": Vector2(130, 110), "button": "CARROS",
		"size": Vector2(18, 13), "wall": Color("d6d8dc"), "floor": Color("6e7076"), "clerk": "social"},
}
const CLOTHES := [["", "Roupa de sempre", 0], ["praia", "Conjunto de praia", 250], ["rubro", "Camisa rubra e jeans", 300],
	["noite", "Preto da noite", 350], ["atleta", "Uniforme de treino", 400], ["social", "Roupa social", 600]]
const STYLES := [["", "Raspado", 30], ["curto", "Curto", 50], ["moicano", "Moicano", 80], ["black", "Black power", 90]]
const DYE := 40
const FOOD := [["Pão na chapa", 15, 20], ["Açaí na tigela", 30, 40], ["Prato feito", 45, 70]]
const TRAINING := [["Musculação", "forca", 60], ["Corrida na esteira", "folego", 60]]
# Price to own the place, and what it earns per minute of play.
const BUSINESSES := {"lanchonete": {"price": 6000, "rate": 40}, "academia": {"price": 8000, "rate": 55}}
const BUSINESS_CAP := 10 # Minutes of takings that pile up.
const GARAGE_LIMIT := 6
const CARS := [["street_hatchback_bombom", "Bombom", 2500], ["street_hatchback_cocada", "Cocada", 3000],
	["street_hatchback_jujuba", "Jujuba", 3000], ["street_wagon_rapadura", "Rapadura", 3500],
	["street_coupe_dengo", "Dengo", 4000], ["street_minivan_pudim", "Pudim", 4500],
	["rally_pickup_cuscuz", "Cuscuz", 8000], ["rally_sedan_quindim", "Quindim", 9000],
	["rally_suv_pamonha", "Pamonha", 11000], ["rally_coupe_brasa", "Brasa", 14000]]

var main: Node
var inside := ""
var doors := {} # id -> spot on the pavement
var room: Node3D
var panel: ShopPanel
var exit_spot := Vector3.ZERO
var counter_spot := Vector3.ZERO
var _fronts := {} # id -> direction away from the facade
var _person: Node3D
var _clip := ""
var _solids: StaticBody3D
var _materials := {}
var _trying := "" # Outfit or haircut on the body but not paid for.
var _style := ""
var _tint := ""
var _confirm := false
var _home := {} # The house last walked into, shaped like a PLACES entry.


func _ready() -> void:
	var built := Hero.build("")
	_person = built.node
	_clip = built.clips.idle
	panel = ShopPanel.new()
	panel.main = main
	add_child(panel)
	# Each place takes over the nearest shop front and puts its own name on the sign.
	var taken: Array = []
	for id in PLACES:
		var best := {}
		for shop: Dictionary in main.city.shops:
			if not shop in taken and (best.is_empty() or shop.at.distance_to(PLACES[id].near) < best.at.distance_to(PLACES[id].near)):
				best = shop
		taken.append(best)
		best.name = PLACES[id].name
		best.sign.text = PLACES[id].name
		best.place = id
		doors[id] = best.door
		_fronts[id] = best.out


func _exit_tree() -> void:
	_person.free()


func info(id: String) -> Dictionary:
	return _home if id == "casa" else PLACES[id]


func enter_home(home: Dictionary, door: Vector3, out: Vector3) -> void:
	if inside != "":
		return
	_home = home.merged({"button": "CASA", "size": Vector2(10, 9)})
	doors.casa = door
	_fronts.casa = out
	enter("casa")


## The action button on offer at a door or a counter, as {label, action}, or empty.
func offer() -> Dictionary:
	var player: CharacterBody3D = main.player
	if inside != "":
		if player.position.distance_to(exit_spot) < 1.8:
			return {"label": "SAIR", "action": leave}
		if player.position.distance_to(counter_spot) < 2.2:
			return {"label": info(inside).button, "action": open_counter}
		return {}
	# Houses have their own panel at the gate, so only shop doors count here.
	for id in PLACES:
		var door: Vector3 = doors[id]
		if Vector2(player.position.x - door.x, player.position.z - door.z).length() < DOOR_REACH \
				and absf(player.position.y - door.y) < 4.0:
			return {"label": "ENTRAR", "action": enter.bind(id)}
	return {}


func enter(id: String) -> void:
	if inside != "":
		return
	if main.police.stars() > 0:
		main.missions._announce("As portas se fecham para quem está sendo procurado.")
		return
	if main.missions.task().get("do") in ["tail", "ram", "race", "fight", "sneak", "escort", "lose"]:
		main.missions._announce("Agora não. Termine o que está fazendo.")
		return
	inside = id
	room = _build(id)
	add_child(room)
	main.gangs.reset()
	_freeze(true)
	_place(exit_spot + Vector3(0, 0.1, -1.0), 0.0, Vector3.FORWARD)


func leave() -> void:
	if inside == "":
		return
	var door: Vector3 = doors[inside]
	var out: Vector3 = _fronts[inside]
	var at: Vector3 = main.missions.ground(Vector2(door.x, door.z)) + Vector3(0, 0.15, 0)
	reset()
	# The camera stays on the street side, looking back at the shop.
	_place(at, atan2(out.x, out.z), out)
	main.menu.save()


## Out of any room without moving the player: new game, loaded save or knock-out.
func reset() -> void:
	panel.close()
	if inside == "":
		return
	inside = ""
	room.queue_free()
	room = null
	_freeze(false)


## Where to save the player while indoors: on the pavement outside.
func outside() -> Vector3:
	return doors[inside] + Vector3(0, 0.2, 0)


## Nothing on the streets runs while the player is indoors.
func _freeze(frozen: bool) -> void:
	var mode := Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT
	main.life.process_mode = mode
	main.police.process_mode = mode
	main.camera_rig.indoors = frozen


func _place(at: Vector3, yaw: float, facing: Vector3) -> void:
	var player: CharacterBody3D = main.player
	player.position = at
	player.velocity = Vector3.ZERO
	player.model.rotation.y = atan2(facing.x, facing.z) + (PI if player._turned else 0.0)
	main._last_position = at
	main.camera_rig.yaw = yaw
	main.camera_rig.pitch = -0.2
	main.camera_rig.position = at + Vector3.UP * 1.55
	var fade: ColorRect = main.menu._fade
	fade.modulate.a = 1.0
	create_tween().tween_property(fade, "modulate:a", 0.0, 0.5)


# --- The counter -----------------------------------------------------------------------------

func open_counter() -> void:
	var data: Dictionary = main.menu.data
	_trying = data.outfit
	_style = data.hair
	_tint = data.tint if data.tint != "" else "preto"
	_confirm = false
	if inside in ["roupas", "barbeiro", "casa"]:
		main.camera_rig.fitting = true
		main.player.model.rotation.y = (PI if main.player._turned else 0.0)
	panel.show_panel(info(inside).name, _rows, _close_counter)


func _close_counter() -> void:
	# Whatever was only tried on comes off.
	var data: Dictionary = main.menu.data
	main.player.dress(data.outfit, data.hair, data.tint)
	main.camera_rig.fitting = false


func _rows() -> Array:
	match inside:
		"roupas":
			return _clothes_rows()
		"barbeiro":
			return _barber_rows()
		"lanchonete":
			return _food_rows() + _business_rows()
		"academia":
			return _gym_rows() + _business_rows()
		"carros":
			return car_rows(doors.carros + _fronts.carros * 5.0, _fronts.carros)
		"casa":
			return _house_rows()
	return []


## Bed and wardrobe of the player's own house.
func _house_rows() -> Array:
	var data: Dictionary = main.menu.data
	var rows := [["Descansar e salvar", sleep]]
	for item in CLOTHES:
		if item[0] == "" or item[0] in data.outfits:
			rows.append([item[1] + ("  (vestindo)" if data.outfit == item[0] else ""), try_on.bind(item[0])])
	return rows


func sleep() -> void:
	panel.close()
	main.properties.rest(_home.id)


func _price(base: int) -> int:
	return Stats.price(main.menu.data, base)


func _pay(amount: int) -> bool:
	if Economy.spend(main.menu.data, amount):
		return true
	panel.say("Saldo insuficiente.")
	return false


func _clothes_rows() -> Array:
	var data: Dictionary = main.menu.data
	var rows := []
	for item in CLOTHES:
		var owned: bool = item[0] == "" or item[0] in data.outfits
		var tag := "  (vestindo)" if data.outfit == item[0] else ("" if owned else "  R$ %d" % _price(item[2]))
		rows.append([item[1] + tag, try_on.bind(item[0])])
		if _trying == item[0] and not owned:
			rows.append(["COMPRAR (R$ %d)" % _price(item[2]), buy_outfit])
	return rows


func try_on(id: String) -> void:
	var data: Dictionary = main.menu.data
	_trying = id
	if id == "" or id in data.outfits:
		data.outfit = id
		main.menu.save()
	else:
		panel.say("Experimentando. Toque em COMPRAR para levar.")
	main.player.dress(id, data.hair, data.tint)
	if main.player.model_id != "":
		panel.say("Seu personagem importado usa a própria roupa.")


func buy_outfit() -> void:
	var data: Dictionary = main.menu.data
	for item in CLOTHES:
		if item[0] == _trying and not _trying in data.outfits and _pay(_price(item[2])):
			data.outfits.append(_trying)
			data.outfit = _trying
			panel.say("Comprado.")
			main.menu.save()


func haircut_cost() -> int:
	var data: Dictionary = main.menu.data
	var total := 0
	if _style != data.hair:
		for item in STYLES:
			if item[0] == _style:
				total += _price(item[2])
	if _tint != data.tint and _style != "":
		total += _price(DYE)
	return total


func _barber_rows() -> Array:
	var data: Dictionary = main.menu.data
	var rows := []
	for item in STYLES:
		var tag := "  (atual)" if data.hair == item[0] else "  R$ %d" % _price(item[2])
		rows.append([item[1] + tag, try_style.bind(item[0])])
	rows.append(["Cor: %s  (R$ %d)" % [_tint, _price(DYE)], next_tint])
	if haircut_cost() > 0:
		rows.append(["PAGAR (R$ %d)" % haircut_cost(), pay_haircut])
	return rows


func try_style(style: String) -> void:
	_style = style
	main.player.dress(main.menu.data.outfit, _style, _tint)


func next_tint() -> void:
	var names := Look.TINTS.keys()
	_tint = names[(names.find(_tint) + 1) % names.size()]
	try_style(_style)


func pay_haircut() -> void:
	if haircut_cost() == 0 or not _pay(haircut_cost()):
		return
	var data: Dictionary = main.menu.data
	data.hair = _style
	data.tint = _tint
	panel.say("Ficou na régua.")
	main.menu.save()


func _food_rows() -> Array:
	return FOOD.map(func(item): return ["%s  R$ %d  (+%d de vida)" % [item[0], _price(item[1]), item[2]], eat.bind(item)])


func eat(item: Array) -> void:
	if main.player.health >= 100.0:
		panel.say("Você está sem fome.")
	elif _pay(_price(item[1])):
		main.player.health = minf(main.player.health + item[2], 100.0)
		panel.say("Vida: %d%%" % int(main.player.health))
		main.menu.save()


func _gym_rows() -> Array:
	var data: Dictionary = main.menu.data
	return TRAINING.map(func(item): return ["%s  R$ %d  (%s %d/100)" % [item[0], _price(item[2]), Stats.NAMES[item[1]], int(Stats.level(data, item[1]))], train.bind(item)])


func train(item: Array) -> void:
	var data: Dictionary = main.menu.data
	if Stats.level(data, item[1]) >= 100.0:
		panel.say("Já está no máximo.")
	elif _pay(_price(item[2])):
		Stats.train(data, item[1], 5.0)
		panel.say("%s: %d/100" % [Stats.NAMES[item[1]], int(Stats.level(data, item[1]))])
		main.menu.save()


## Money waiting at a business the player owns.
func takings(id: String) -> int:
	var data: Dictionary = main.menu.data
	if not data.business.has(id):
		return 0
	return clampi(int((data.play_time - data.business[id]) / 60.0), 0, BUSINESS_CAP) * BUSINESSES[id].rate


func _business_rows() -> Array:
	var info: Dictionary = BUSINESSES[inside]
	if main.menu.data.business.has(inside):
		return [["RECOLHER O CAIXA (R$ %d)" % takings(inside), collect]]
	return [["%s (R$ %d)" % ["CONFIRMAR COMPRA" if _confirm else "COMPRAR O NEGÓCIO", info.price], buy_business]]


## The first press asks, the second one pays.
func buy_business() -> void:
	var info: Dictionary = BUSINESSES[inside]
	var data: Dictionary = main.menu.data
	if data.business.has(inside):
		return
	if not _confirm:
		_confirm = true
		panel.say("Rende até R$ %d por minuto de jogo." % info.rate)
	elif _pay(info.price):
		data.business[inside] = data.play_time
		_confirm = false
		panel.say("O negócio é seu. Volte para recolher o caixa.")
		main.menu.save()


func collect() -> void:
	var amount := takings(inside)
	if amount == 0:
		panel.say("Ainda não há dinheiro no caixa.")
		return
	Economy.earn(main.menu.data, amount)
	main.menu.data.business[inside] = main.menu.data.play_time
	panel.say("+R$ %d" % amount)
	main.menu.save()


## Cars for sale and cars owned. `kerb` is where a chosen one is delivered.
func car_rows(kerb: Vector3, out: Vector3) -> Array:
	var data: Dictionary = main.menu.data
	var rows := []
	for i in data.garage.size():
		rows.append(["Retirar %s" % car_name(data.garage[i].model), take_out.bind(i, kerb, out)])
	for item in CARS:
		rows.append(["Comprar %s  R$ %d" % [item[1], _price(item[2])], buy_car.bind(item)])
	return rows


static func car_name(model: String) -> String:
	for item in CARS:
		if item[0] == model:
			return item[1]
	return "carro"


func buy_car(item: Array) -> void:
	var data: Dictionary = main.menu.data
	if data.garage.size() >= GARAGE_LIMIT:
		panel.say("Sua garagem está cheia (%d carros)." % GARAGE_LIMIT)
	elif _pay(_price(item[2])):
		data.garage.append({"model": item[0], "tune": {}})
		panel.say("%s é seu. Toque em Retirar para levar." % item[1])
		main.menu.save()


func take_out(index: int, kerb: Vector3, out: Vector3) -> void:
	# The street runs across the shop front.
	var along := out.cross(Vector3.UP).normalized()
	if main.drive.deliver(main.menu.data.garage[index], kerb, along):
		panel.say("Seu carro está na rua, em frente.")
	else:
		panel.say("Não há espaço na rua agora.")


# --- Rooms -----------------------------------------------------------------------------------

func _build(id: String) -> Node3D:
	var place := info(id)
	var w: float = place.size.x
	var d: float = place.size.y
	var built := Node3D.new()
	built.position = ROOM
	_solids = StaticBody3D.new()
	built.add_child(_solids)
	exit_spot = ROOM + Vector3(0, 0, d / 2.0 - 0.6)
	counter_spot = ROOM + Vector3(0, 0, -d / 2.0 + 3.0)

	_box(built, Vector3(0, -0.1, 0), Vector3(w, 0.2, d), place.floor, true, "sidewalk")
	_box(built, Vector3(0, 3.7, 0), Vector3(w, 0.2, d), Color("cfc8bc"), true)
	for side in [-1.0, 1.0]:
		_box(built, Vector3(side * w / 2.0, 1.8, 0), Vector3(0.3, 3.6, d), place.wall, true, "stucco")
		_box(built, Vector3(0, 1.8, side * d / 2.0), Vector3(w, 3.6, 0.3), place.wall, true, "stucco")
		_box(built, Vector3(side * (w / 2.0 - 0.17), 0.12, 0), Vector3(0.05, 0.24, d - 0.4), Color("3a2c22"))
		var light := OmniLight3D.new()
		light.position = Vector3(side * w / 4.0, 3.1, 0)
		light.omni_range = maxf(w, d) * 0.8
		light.light_energy = 0.9
		light.light_color = Color(1.0, 0.94, 0.84)
		built.add_child(light)
		_box(built, Vector3(side * w / 4.0, 3.55, 0), Vector3(1.2, 0.08, 0.3), Color.WHITE, false, "", true)
	# The way out, and the sign on the back wall.
	_box(built, Vector3(0, 1.2, d / 2.0 - 0.17), Vector3(1.5, 2.4, 0.06), Color("4a3426"))
	_text(built, "SAÍDA", Vector3(0, 2.7, d / 2.0 - 0.2), PI, 0.006)
	_text(built, place.name, Vector3(0, 2.9, -d / 2.0 + 0.17), 0.0, 0.008)
	if id != "casa":
		_box(built, Vector3(0, 0.55, -d / 2.0 + 1.9), Vector3(3.4, 1.1, 0.7), Color("6b4a32"), true)
		_box(built, Vector3(0, 1.13, -d / 2.0 + 1.9), Vector3(3.6, 0.06, 0.85), Color("2c2a28"))
		_human(built, place.clerk, Vector3(0, 0, -d / 2.0 + 1.0), 0.0)

	match id:
		"roupas":
			_furnish_clothes(built, w, d)
		"barbeiro":
			_furnish_barber(built, w, d)
		"lanchonete":
			_furnish_diner(built, w, d)
		"academia":
			_furnish_gym(built, w, d)
		"carros":
			_furnish_dealer(built, w, d)
		"casa":
			counter_spot = ROOM + Vector3(-w / 2.0 + 3.2, 0, -d / 2.0 + 2.0)
			_furnish_home(built, w, d)
	return built


func _furnish_home(at: Node3D, w: float, d: float) -> void:
	var wood := Color("7a5636")
	# Bed with pillow and blanket, and its bedside lamp.
	var bed := Vector3(-w / 2.0 + 1.4, 0, -d / 2.0 + 1.6)
	_box(at, bed + Vector3(0, 0.25, 0), Vector3(1.9, 0.5, 2.5), wood, true)
	_box(at, bed + Vector3(0, 0.56, 0.25), Vector3(1.8, 0.14, 1.9), Color("3f6a9c"))
	_box(at, bed + Vector3(0, 0.6, -0.9), Vector3(1.3, 0.2, 0.45), Color("e8e4da"))
	_box(at, bed + Vector3(0, 0.75, -1.3), Vector3(2.0, 1.1, 0.12), wood)
	_box(at, bed + Vector3(1.35, 0.3, -0.9), Vector3(0.5, 0.6, 0.5), wood, true)
	_box(at, bed + Vector3(1.35, 0.8, -0.9), Vector3(0.28, 0.32, 0.28), Color("ffe2a0"), false, "", true)
	# Wardrobe against the back wall.
	_box(at, Vector3(w / 2.0 - 1.3, 1.2, -d / 2.0 + 0.55), Vector3(2.0, 2.4, 0.7), wood, true)
	for x in [-0.12, 0.12]:
		_box(at, Vector3(w / 2.0 - 1.3 + x, 1.2, -d / 2.0 + 0.92), Vector3(0.05, 0.3, 0.05), Color("d9b23c"))
	# Sofa, rug and television, clear of the walk from the door to the bed.
	_box(at, Vector3(2.3, 0.02, 1.0), Vector3(3.2, 0.03, 2.4), Color("9c4a3a"))
	_box(at, Vector3(1.5, 0.3, 1.0), Vector3(0.9, 0.6, 2.2), Color("3f7d53"), true)
	_box(at, Vector3(1.1, 0.8, 1.0), Vector3(0.25, 0.7, 2.2), Color("3f7d53"))
	_box(at, Vector3(w / 2.0 - 0.6, 0.35, 1.0), Vector3(0.6, 0.7, 1.8), wood, true)
	_box(at, Vector3(w / 2.0 - 0.55, 1.15, 1.0), Vector3(0.1, 0.85, 1.4), Color("14161a"))
	# Small table by the kitchen corner, and two windows.
	_cylinder(at, Vector3(-w / 2.0 + 1.6, 0.38, 2.2), 0.08, 0.76, Color("3a3a40"))
	_cylinder(at, Vector3(-w / 2.0 + 1.6, 0.79, 2.2), 0.65, 0.07, Color("d8d4c8"), true)
	for x in [-w / 2.0 + 0.17, w / 2.0 - 0.17]:
		_box(at, Vector3(x, 1.9, -1.2), Vector3(0.04, 1.1, 1.6), Color("bfe0ee"), false, "", true)


func _furnish_clothes(at: Node3D, w: float, d: float) -> void:
	var colors := [Color("c4432e"), Color("2f6a9c"), Color("e0b23c"), Color("3f7d53"), Color("e8e4da"), Color("2c2c34")]
	for side in [-1.0, 1.0]:
		var x: float = side * (w / 2.0 - 0.9)
		_box(at, Vector3(x, 1.75, 0.4), Vector3(0.06, 0.06, 3.6), Color("b9bcc2"))
		for z in [-1.35, 2.15]:
			_box(at, Vector3(x, 0.9, z), Vector3(0.08, 1.8, 0.08), Color("b9bcc2"), true)
		for i in 9:
			_box(at, Vector3(x, 1.33, -1.1 + i * 0.37), Vector3(0.55, 0.75, 0.07), colors[(i + int(side)) % colors.size()])
	# Mirror, fitting curtain and a table of folded shirts.
	_box(at, Vector3(-w / 2.0 + 0.17, 1.4, -d / 2.0 + 1.2), Vector3(0.04, 2.2, 1.1), Color("bfe0ee"))
	_box(at, Vector3(w / 2.0 - 0.9, 1.25, -d / 2.0 + 0.9), Vector3(1.4, 2.5, 0.1), Color("8c2f3c"), true)
	_box(at, Vector3(-2.2, 0.4, 1.2), Vector3(1.6, 0.8, 0.8), Color("8a6a4a"), true)
	for i in 4:
		_box(at, Vector3(-2.75 + i * 0.37, 0.88, 1.2), Vector3(0.3, 0.16, 0.4), colors[i])


func _furnish_barber(at: Node3D, w: float, d: float) -> void:
	for z in [-0.8, 1.6]:
		var x := -w / 2.0 + 1.3
		_cylinder(at, Vector3(x, 0.25, z), 0.14, 0.5, Color("b9bcc2"))
		_box(at, Vector3(x, 0.55, z), Vector3(0.7, 0.16, 0.7), Color("9c2a2a"), true)
		_box(at, Vector3(x + 0.33, 1.0, z), Vector3(0.14, 0.9, 0.66), Color("9c2a2a"))
		for arm in [-0.4, 0.4]:
			_box(at, Vector3(x, 0.82, z + arm), Vector3(0.55, 0.08, 0.1), Color("2c2a28"))
		_box(at, Vector3(-w / 2.0 + 0.17, 1.7, z), Vector3(0.04, 1.2, 1.1), Color("bfe0ee"))
		_box(at, Vector3(-w / 2.0 + 0.35, 1.0, z), Vector3(0.4, 0.06, 1.3), Color("6b4a32"))
		for i in 4:
			_cylinder(at, Vector3(-w / 2.0 + 0.33, 1.14, z - 0.4 + i * 0.25), 0.05, 0.22, Color.from_hsv(i * 0.23, 0.6, 0.8))
	# Waiting bench and the striped pole.
	_box(at, Vector3(w / 2.0 - 0.6, 0.45, 0.8), Vector3(0.7, 0.12, 2.6), Color("6b4a32"), true)
	_box(at, Vector3(w / 2.0 - 0.3, 0.9, 0.8), Vector3(0.1, 0.8, 2.6), Color("6b4a32"))
	for i in 8:
		_cylinder(at, Vector3(w / 2.0 - 0.4, 1.0 + i * 0.14, d / 2.0 - 0.5), 0.12, 0.14, Color("c4202a") if i % 2 == 0 else Color.WHITE)
	_human(at, "praia", Vector3(w / 2.0 - 1.3, 0, -0.2), -PI / 2.0)


func _furnish_diner(at: Node3D, w: float, d: float) -> void:
	for x in [-1.2, 0.0, 1.2]:
		_cylinder(at, Vector3(x, 0.35, -d / 2.0 + 2.65), 0.07, 0.7, Color("b9bcc2"))
		_cylinder(at, Vector3(x, 0.74, -d / 2.0 + 2.65), 0.24, 0.1, Color("c4432e"))
	for spot in [Vector3(-w / 2.0 + 2.0, 0, 0.2), Vector3(w / 2.0 - 2.0, 0, 0.2), Vector3(-w / 2.0 + 2.0, 0, 3.0)]:
		_cylinder(at, spot + Vector3(0, 0.38, 0), 0.08, 0.76, Color("3a3a40"))
		_cylinder(at, spot + Vector3(0, 0.79, 0), 0.6, 0.07, Color("d8d4c8"), true)
		for side in [-0.95, 0.95]:
			_box(at, spot + Vector3(side, 0.45, 0), Vector3(0.45, 0.08, 0.45), Color("8c4a2a"), true)
			_box(at, spot + Vector3(side * 1.22, 0.8, 0), Vector3(0.06, 0.7, 0.45), Color("8c4a2a"))
	# Fridge, menu board and a customer at a table.
	_box(at, Vector3(w / 2.0 - 0.8, 1.1, -d / 2.0 + 0.7), Vector3(1.1, 2.2, 0.8), Color("e8e8e4"), true)
	_box(at, Vector3(w / 2.0 - 0.8, 1.2, -d / 2.0 + 1.12), Vector3(0.85, 1.6, 0.04), Color("7fb8d0"))
	_box(at, Vector3(-w / 2.0 + 2.0, 1.75, -d / 2.0 + 0.18), Vector3(2.6, 1.3, 0.04), Color("23201e"))
	var menu := ""
	for item in FOOD:
		menu += "%s  %d\n" % [item[0], item[1]]
	_text(at, menu, Vector3(-w / 2.0 + 2.0, 1.75, -d / 2.0 + 0.22), 0.0, 0.0038)
	_human(at, "noite", Vector3(w / 2.0 - 2.0, 0, 1.2), PI)


func _furnish_gym(at: Node3D, w: float, d: float) -> void:
	var metal := Color("9aa0a8")
	for z in [-0.6, 1.6]:
		var x := -w / 2.0 + 1.5
		_box(at, Vector3(x, 0.12, z), Vector3(1.9, 0.24, 0.8), Color("23201e"), true)
		_box(at, Vector3(x - 0.9, 0.8, z), Vector3(0.1, 1.2, 0.7), metal)
		_box(at, Vector3(x - 0.9, 1.45, z), Vector3(0.18, 0.3, 0.8), Color("2a6fb0"))
	# Bench press with its bar and plates.
	var bench := Vector3(w / 2.0 - 2.2, 0, -0.2)
	_box(at, bench + Vector3(0, 0.45, 0), Vector3(0.5, 0.14, 1.6), Color("9c2a2a"), true)
	for x in [-0.55, 0.55]:
		_box(at, bench + Vector3(x, 0.7, -0.6), Vector3(0.1, 1.4, 0.1), metal, true)
	var bar := _cylinder(at, bench + Vector3(0, 1.3, -0.6), 0.03, 2.1, metal)
	bar.rotation.z = PI / 2.0
	for x in [-0.95, -0.82, 0.82, 0.95]:
		var plate := _cylinder(at, bench + Vector3(x, 1.3, -0.6), 0.27, 0.09, Color("23201e"))
		plate.rotation.z = PI / 2.0
	# Punching bag, dumbbell rack and mats.
	_cylinder(at, Vector3(w / 2.0 - 1.6, 3.05, 2.6), 0.015, 1.1, metal)
	_cylinder(at, Vector3(w / 2.0 - 1.6, 1.8, 2.6), 0.32, 1.4, Color("7a2a22"), true)
	_box(at, Vector3(-2.6, 0.55, d / 2.0 - 1.2), Vector3(2.4, 0.1, 0.5), metal, true)
	for i in 6:
		var weight := _cylinder(at, Vector3(-3.55 + i * 0.38, 0.72, d / 2.0 - 1.2), 0.09 + i * 0.01, 0.3, Color("23201e"))
		weight.rotation.x = PI / 2.0
	_box(at, Vector3(-1.6, 0.02, 0.4), Vector3(1.6, 0.04, 2.2), Color("2a6fb0"))
	_box(at, Vector3(1.0, 0.02, 0.4), Vector3(1.6, 0.04, 2.2), Color("2a6fb0"))
	_human(at, "praia", Vector3(w / 2.0 - 2.4, 0, 2.6), PI / 2.0)


func _furnish_dealer(at: Node3D, w: float, d: float) -> void:
	var shown := [["rally_coupe_brasa", Vector3(-w / 2.0 + 3.6, 0, -0.6), 0.6],
		["street_coupe_dengo", Vector3(w / 2.0 - 3.6, 0, -0.6), -0.6]]
	for entry in shown:
		var spot: Vector3 = entry[1]
		_cylinder(at, spot + Vector3(0, 0.06, 0), 2.7, 0.12, Color("3c3f46"))
		var car := CarModel.build(entry[0], {})
		car.position = spot + Vector3(0, 0.12, 0)
		car.rotation.y = entry[2]
		at.add_child(car)
		var collider := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 2.3
		shape.height = 1.6
		collider.shape = shape
		collider.position = spot + Vector3(0, 0.8, 0)
		_solids.add_child(collider)
	# Plants by the entrance.
	for side in [-1.0, 1.0]:
		var spot := Vector3(side * (w / 2.0 - 1.0), 0, d / 2.0 - 1.0)
		_cylinder(at, spot + Vector3(0, 0.3, 0), 0.3, 0.6, Color("a8603c"), true)
		var leaves := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 8
		ball.rings = 4
		ball.material = _material(Color("3f7d46"), "leaves")
		leaves.mesh = ball
		leaves.position = spot + Vector3(0, 1.0, 0)
		at.add_child(leaves)


func _human(at: Node3D, clothes: String, spot: Vector3, yaw: float) -> void:
	var model: Node3D = _person.duplicate()
	model.position = spot
	model.rotation.y = yaw
	at.add_child(model)
	Look.apply(model, clothes, "curto", "preto")
	var animation: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	animation.play(_clip)
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.8
	collider.shape = shape
	collider.position = spot + Vector3(0, 0.9, 0)
	_solids.add_child(collider)


func _material(color: Color, texture := "", glow := false) -> StandardMaterial3D:
	var key := "%s %s %s" % [color, texture, glow]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.9
		if texture != "":
			material.albedo_texture = load("res://assets/textures/%s.png" % texture)
			material.uv1_triplanar = true
			material.uv1_scale = Vector3.ONE * 0.5
		if glow:
			material.emission_enabled = true
			material.emission = color
		_materials[key] = material
	return _materials[key]


func _box(at: Node3D, spot: Vector3, size: Vector3, color: Color, solid := false, texture := "", glow := false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = _material(color, texture, glow)
	mesh.mesh = box
	mesh.position = spot
	at.add_child(mesh)
	if solid:
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		collider.position = spot
		_solids.add_child(collider)
	return mesh


func _cylinder(at: Node3D, spot: Vector3, radius: float, height: float, color: Color, solid := false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 14
	cylinder.rings = 1
	cylinder.material = _material(color)
	mesh.mesh = cylinder
	mesh.position = spot
	at.add_child(mesh)
	if solid:
		var collider := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		collider.shape = shape
		collider.position = spot
		_solids.add_child(collider)
	return mesh


func _text(at: Node3D, text: String, spot: Vector3, yaw: float, pixel: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = Art.body_font()
	label.font_size = 72
	label.outline_size = 16
	label.pixel_size = pixel
	label.modulate = Color(1.0, 0.93, 0.75)
	label.double_sided = false
	label.position = spot
	label.rotation.y = yaw
	at.add_child(label)
