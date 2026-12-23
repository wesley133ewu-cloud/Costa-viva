extends Control
## Full map drawn from the city's own layout constants.

const Settings := preload("res://scripts/game_settings.gd")
const City := preload("res://scripts/city.gd")
const Art := preload("res://scripts/theme.gd")

var main: Node


func _ready() -> void:
	custom_minimum_size = Vector2(820, 400)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var world := Rect2(-City.EDGE - City.SIDE, -City.HILL_END, (City.EDGE + City.SIDE) * 2.0, City.HILL_END + City.EDGE + 140.0)
	var zoom := minf(size.x / world.size.x, size.y / world.size.y)
	var origin := -world.position * zoom
	var area := func(rect: Rect2, color: Color):
		draw_rect(Rect2(origin + rect.position * zoom, rect.size * zoom), color)
	area.call(world, Color("4f7f9e"))
	area.call(Rect2(-City.HALF, -City.HILL_END, City.HALF * 2, City.HILL_END - City.EDGE), Color("6c7f45"))
	area.call(Rect2(-City.EDGE - City.SIDE, -City.EDGE, City.SIDE, City.EDGE * 2), Color("5f7d46"))
	area.call(Rect2(City.EDGE, -City.EDGE, City.SIDE, City.EDGE), Color("8a8d77"))
	area.call(Rect2(City.EDGE, 0, City.SIDE, City.EDGE), Color("77706a"))
	area.call(Rect2(-City.EDGE - City.SIDE, City.EDGE, world.size.x, 70), Color("d9bd82"))
	area.call(Rect2(-City.EDGE, -City.EDGE, City.EDGE * 2, City.EDGE * 2), Color("5d574f"))
	for k in City.BLOCKS + 1:
		var road := -City.HALF + k * City.PITCH
		area.call(Rect2(road - 4, -City.EDGE, 8, City.EDGE * 2), Color("d8d0bc"))
		area.call(Rect2(-City.EDGE, road - 4, City.EDGE * 2, 8), Color("d8d0bc"))
	var peak := origin + Vector2(City.PEAK.x, -City.HALF - City.PEAK.y) * zoom
	draw_colored_polygon(PackedVector2Array([peak + Vector2(0, -22), peak + Vector2(20, 14), peak + Vector2(-20, 14)]), Color("cbb48c"))
	var names := {"Morro do Mirante": Vector2(-200, -520), "Pico do Sol": Vector2(190, -690), "Vila da Ladeira": Vector2(-150, -240),
		"Centro": Vector2(0, 0), "Bairro Maré": Vector2(-150, 240), "Praia do Farol": Vector2(150, 430),
		"Parque": Vector2(-540, 0), "Aeroporto": Vector2(540, -200), "Porto": Vector2(540, 200)}
	var font := Art.body_font()
	for place in names:
		var at: Vector2 = origin + names[place] * zoom - Vector2(80, 0)
		draw_string_outline(font, at, place, HORIZONTAL_ALIGNMENT_CENTER, 160, 17, 5, Art.INK)
		draw_string(font, at, place, HORIZONTAL_ALIGNMENT_CENTER, 160, 17, Art.CREAM)
	for member in main.gangs.members:
		draw_circle(origin + Vector2(member.body.position.x, member.body.position.z) * zoom, 3, Art.RED)
	var here := origin + Vector2(main.player.position.x, main.player.position.z) * zoom
	draw_circle(here, 9, Art.INK)
	draw_circle(here, 6, Art.ORANGE)
	draw_string_outline(font, here + Vector2(11, 5), Settings.t("Você"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Art.INK)
	draw_string(font, here + Vector2(11, 5), Settings.t("Você"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
