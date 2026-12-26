extends Control
## Full map drawn from the city's own layout. Tap anywhere or on a place to set the destination.

const Settings := preload("res://scripts/game_settings.gd")
const City := preload("res://scripts/city.gd")
const Roads := preload("res://scripts/roads.gd")
const Art := preload("res://scripts/theme.gd")
const Countryside := preload("res://scripts/countryside.gd")

var main: Node


func _ready() -> void:
	custom_minimum_size = Vector2(860, 430)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


static func world() -> Rect2:
	return Rect2(Countryside.WEST, -City.HILL_END, City.EDGE + City.SIDE - Countryside.WEST, City.HILL_END + City.EDGE + 140.0)


## Everything worth a marker, as {name, at, color}.
func places() -> Array:
	var cell := func(c: Vector2i) -> Vector2:
		return (Vector2(c) + Vector2.ONE * 0.5) * City.PITCH - Vector2.ONE * City.HALF
	var list := [
		{"name": "Oficina", "at": Vector2(City.GARAGE_CENTER.x, City.GARAGE_CENTER.z), "color": Art.ORANGE},
		{"name": "Posto", "at": cell.call(City.GAS), "color": Color("e0352b")},
		{"name": "Delegacia", "at": cell.call(City.POLICE), "color": Color("2f6fff")},
		{"name": "Hospital", "at": cell.call(City.HOSPITAL), "color": Color("ffffff")},
		{"name": "Estacionamento", "at": cell.call(City.PARKING), "color": Color("3a7fe0")},
		{"name": "Praça", "at": cell.call(City.PARK), "color": Color("3cb04a")},
		{"name": "Estádio", "at": Vector2(City.STADIUM.x, City.STADIUM.z), "color": Color("d8d0bc")},
		{"name": "Pico do Sol", "at": Vector2(City.PEAK.x, -City.HALF - City.PEAK.y), "color": Color("cbb48c")},
		{"name": "Mirante", "at": Vector2(0, -City.HALF - 110), "color": Color("cbb48c")},
		{"name": "Aeroporto", "at": Vector2(520, -200), "color": Color("9aa4b0")},
		{"name": "Porto", "at": Vector2(520, 200), "color": Color("9aa4b0")},
		{"name": "Píer", "at": Vector2(City.PIER_X, City.EDGE + 90), "color": Color("f2c21a")},
		{"name": "Parque", "at": Vector2(-450, -100), "color": Color("3cb04a")},
	]
	for i in Countryside.FARMS.size():
		var farm: Vector3 = Countryside.FARMS[i]
		list.insert(list.size(), {"name": Countryside.FARM_NAMES[i], "at": Vector2(farm.x, farm.y), "color": Color("e8b23c")})
	list.append({"name": "Cachoeira", "at": Vector2(Countryside.river_x(Countryside.CLIFF_Z) + 34.0, Countryside.CLIFF_Z - 18.0), "color": Color("7fd0e8")})
	list.append({"name": "Lagoa Funda", "at": Countryside.LAKE, "color": Color("3a7fe0")})
	for mission in main.missions.available():
		list.append({"name": mission.name, "at": main.missions.spot(mission.start), "color": Color("f2c21a")})
	var goal: Variant = main.missions.target()
	if goal != null:
		list.append({"name": "Objetivo", "at": goal, "color": Color("ffdf40")})
	for gang in main.gangs.GANGS:
		var mine: bool = gang[0] in main.menu.data.turf
		list.append({"name": "%s %s" % ["Seu território" if mine else "Gangue", gang[0]], "at": Vector2(gang[1].x, gang[1].z),
			"color": Color("7ae06a") if mine else Color("e0463c")})
	for home in main.properties.HOMES:
		var gate: Vector3 = main.properties.gates[home.id]
		list.append({"name": home.name, "at": Vector2(gate.x, gate.z), "color": Color("7ae06a")})
	for shop in main.city.shops:
		# Shops that can be entered are named on the map.
		if shop.has("place"):
			list.append({"name": shop.name, "at": Vector2(shop.door.x, shop.door.z), "color": Color("e05ad0")})
		else:
			list.append({"name": shop.name, "at": shop.at, "color": Color("f4e7cd"), "shop": true})
	return list


func _zoom() -> float:
	return minf(size.x / world().size.x, size.y / world().size.y) * 1.15


## Screen position of a world point, keeping the city centred.
func to_map(at: Vector2) -> Vector2:
	return size / 2.0 + (at - _middle()) * _zoom()


func _middle() -> Vector2:
	return Vector2(world().get_center().x, -60)


func pick(point: Vector2) -> void:
	var zoom := _zoom()
	for place in places():
		if to_map(place.at).distance_to(point) < 14.0:
			main.gps.set_target(place.at, place.name)
			queue_redraw()
			return
	main.gps.set_target((point - size / 2.0) / zoom + _middle(), Settings.t("Destino"))
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pick(event.position)
		accept_event()


func _draw() -> void:
	var area := func(rect: Rect2, color: Color):
		draw_rect(Rect2(to_map(rect.position), rect.size * _zoom()), color)
	draw_rect(Rect2(Vector2.ZERO, size), Color("4f7f9e"))
	area.call(Rect2(-City.HALF, -City.HILL_END, City.HALF * 2, City.HILL_END - City.EDGE), Color("6c7f45"))
	area.call(Rect2(-City.EDGE - City.SIDE, -City.EDGE, City.SIDE, City.EDGE * 2), Color("5f7d46"))
	area.call(Rect2(City.EDGE, -City.EDGE, City.SIDE, City.EDGE), Color("8a8d77"))
	area.call(Rect2(City.EDGE, 0, City.SIDE, City.EDGE), Color("77706a"))
	area.call(Rect2(-City.EDGE - City.SIDE, City.EDGE, world().size.x, 70), Color("d9bd82"))
	area.call(Rect2(-City.EDGE, -City.EDGE, City.EDGE * 2, City.EDGE * 2), Color("5d574f"))
	for y in Roads.SIZE:
		for x in Roads.SIZE:
			var node := Vector2i(x, y)
			for other in Roads.neighbours(node):
				var street := PackedVector2Array()
				for point in Roads.curve(node, other):
					street.append(to_map(point))
				draw_polyline(street, Color("d8d0bc"), 3.0)
	area.call(Rect2(Countryside.WEST, Countryside.NORTH, Countryside.EAST - Countryside.WEST, Countryside.SOUTH - Countryside.NORTH), Color("5a7a42"))
	var river := PackedVector2Array()
	for n in 50:
		var z := lerpf(Countryside.NORTH, Countryside.SOUTH, n / 49.0)
		river.append(to_map(Vector2(Countryside.river_x(z), z)))
	draw_polyline(river, Color("4f9fc4"), 5.0)
	var lake := PackedVector2Array()
	for n in 24:
		lake.append(to_map(Countryside.LAKE + Vector2.from_angle(n * TAU / 24.0) * Countryside.LAKE_SIZE))
	draw_colored_polygon(lake, Color("4f9fc4"))
	for road in Countryside.ROADS:
		var track := PackedVector2Array()
		for point in road:
			track.append(to_map(point))
		draw_polyline(track, Color("c8a46a"), 2.5)
	var font := Art.body_font()
	for i in range(0, Roads.SIZE, 3):
		_name(font, to_map(Vector2(-City.EDGE - 90, Roads.node_position(Vector2i(0, i)).y)), Roads.STREETS[i], 12)
		_name(font, to_map(Vector2(Roads.node_position(Vector2i(i, 0)).x, -City.EDGE - 14 - (i % 2) * 28)), Roads.AVENUES[i], 12)
	var route: PackedVector2Array = main.gps.route
	for i in range(1, route.size()):
		draw_line(to_map(route[i - 1]), to_map(route[i]), main.gps.COLOR, 5.0)
	var list := places()
	for i in list.size():
		var at := to_map(list[i].at)
		draw_circle(at, 7, Art.INK)
		draw_circle(at, 5, list[i].color)
		if not list[i].has("shop"):
			_name(font, at + Vector2(0, -12), list[i].name, 14)
	if main.gps.active:
		var goal := to_map(main.gps.target)
		draw_circle(goal, 10, Art.INK)
		draw_circle(goal, 7, main.gps.COLOR)
		_name(font, Vector2(size.x / 2.0, size.y - 8), "%s: %d m" % [main.gps.label, int(main.gps.distance)], 20)
	else:
		_name(font, Vector2(size.x / 2.0, size.y - 8), Settings.t("Toque no mapa para marcar o destino"), 18)
	var here := to_map(Vector2(main.player.position.x, main.player.position.z))
	draw_circle(here, 9, Art.INK)
	draw_circle(here, 6, Art.ORANGE)
	_name(font, here + Vector2(0, 20), Settings.t("Você"), 15)


func _name(font: Font, at: Vector2, text: String, font_size: int) -> void:
	var from := at - Vector2(130, 0)
	draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_CENTER, 260, font_size, 5, Art.INK)
	draw_string(font, from, text, HORIZONTAL_ALIGNMENT_CENTER, 260, font_size, Art.CREAM)
