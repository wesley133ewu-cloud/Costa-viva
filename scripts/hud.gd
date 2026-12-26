extends Control
## Open-world style HUD with an original look: radar, clock, health and district name.

const Settings := preload("res://scripts/game_settings.gd")
const City := preload("res://scripts/city.gd")
const Countryside := preload("res://scripts/countryside.gd")
const Roads := preload("res://scripts/roads.gd")
const Art := preload("res://scripts/theme.gd")

const RADIUS := 92.0
const SCALE := 0.9 # Radar pixels per meter.

var main: Node
var player: CharacterBody3D
var gangs: Node
var life: Node
var _font := FontVariation.new()
var _district := ""
var _district_time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font.base_font = ThemeDB.fallback_font
	_font.variation_embolden = 1.1
	_font.variation_transform = Transform2D(Vector2(0.9, 0), Vector2(0.18, 1), Vector2.ZERO)


## In-game time of day: the sun is highest at 12:00.
static func clock(day_phase: float) -> String:
	var minutes := int(fposmod(day_phase / TAU * 1440.0 + 360.0, 1440.0))
	return "%02d:%02d" % [minutes / 60, minutes % 60]


## The radar itself is the map shortcut; no separate MAPA button is needed.
func _input(event: InputEvent) -> void:
	if not visible or main == null or main.menu == null or not main.menu.is_playing:
		return
	var pressed := false
	var at := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		pressed = true
		at = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pressed = true
		at = event.position
	if not pressed:
		return
	var local_at := get_global_transform_with_canvas().affine_inverse() * at
	if local_at.distance_to(Vector2(RADIUS + 26, RADIUS + 26)) <= RADIUS + 10.0:
		get_viewport().set_input_as_handled()
		main.menu.open_map()


func _process(delta: float) -> void:
	var district := City.district_name(player.position.z)
	var turf: String = gangs.turf_at(player.position)
	if not turf.is_empty():
		var mine: bool = main.menu != null and turf in main.menu.data.turf
		district = "%s %s%s" % [Settings.t("TERRITÓRIO"), turf.to_upper(), " (SEU)" if mine else ""]
	var street := Roads.street_name(player.position)
	if turf.is_empty() and not street.is_empty():
		district = "%s - %s" % [street, district]
	if player.position.x < -City.EDGE - City.SIDE:
		district = "Interior"
	if main.interiors and main.interiors.inside != "":
		district = main.interiors.PLACES[main.interiors.inside].name
	if district != _district:
		_district = district
		_district_time = 5.0
	_district_time = maxf(_district_time - delta, 0.0)
	if visible:
		queue_redraw()


var _story_font: Font = Art.body_font()
var banner := 0.0 # Seconds left of the welcome title.


func welcome() -> void:
	banner = 9.0


## The welcome title first, then the current objective and mission news.
func _draw_story(delta: float) -> void:
	banner = maxf(banner - delta, 0.0)
	var middle := Vector2(size.x / 2.0, size.y * 0.3)
	if banner > 4.0:
		var alpha := minf(minf((9.0 - banner) * 2.0, (banner - 4.0) * 2.0), 1.0)
		Art.logo(self, middle, int(size.y * 0.14), alpha)
		var at := Vector2(0, middle.y + size.y * 0.16)
		draw_string_outline(_story_font, at, Settings.t("Bem-vindo à cidade."), HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, 8, Color(0, 0, 0, alpha))
		draw_string(_story_font, at, Settings.t("Bem-vindo à cidade."), HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, Color(Art.CREAM, alpha))
		return
	var missions: Node = main.missions
	if missions == null:
		return
	if missions.notice_time > 0.0:
		_line(size.y * 0.36, missions.notice, 34, Art.CREAM)
	var note: String = missions.objective()
	if not note.is_empty():
		if missions.left > 0.0:
			note += "  %d s" % ceili(missions.left)
		_line(size.y * 0.26, "%s %s" % [Settings.t("Objetivo:"), Settings.t(note)], 24, Color("ffd66b"))
		var bonus: Dictionary = missions.current.get("bonus", {})
		if not bonus.is_empty():
			_line(size.y * 0.26 + 26, "Opcional: %s (+R$ %d)" % [bonus.text, bonus.reward], 17, Color("cfc8b4"))


func _line(y: float, text: String, font_size: int, color: Color) -> void:
	draw_string_outline(_story_font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, 7, Color.BLACK)
	draw_string(_story_font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, color)


func _draw() -> void:
	_draw_story(get_process_delta_time())
	_draw_radar(Vector2(RADIUS + 26, RADIUS + 26))
	var right := size.x - 30.0
	_text(Vector2(right, 128), clock(main._day_phase), 46, Color("f1eee2"), true)
	# Health bar.
	var bar := Rect2(right - 190, 144, 190, 18)
	draw_rect(bar.grow(4), Color.BLACK)
	draw_rect(bar, Color("4a1414"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(player.health / 100.0, 0.0, 1.0), bar.size.y)), Color("c4302b"))
	_text(Vector2(right, 202), "R$ %08d" % int(main.menu.data.money if main.menu else 0.0), 32, Color("6fc25a"), true)
	# Fists: the only weapon so far.
	var box := Rect2(right - 288, 84, 80, 80)
	draw_rect(box.grow(4), Color.BLACK)
	draw_rect(box, Color("8a8f7a"))
	for i in 4:
		draw_circle(box.position + Vector2(21 + i * 13, 32), 7.5, Color("e2b48c"))
	draw_rect(Rect2(box.position + Vector2(14, 33), Vector2(52, 24)), Color("e2b48c"))
	draw_circle(box.position + Vector2(18, 50), 9, Color("c99a74"))
	if _district_time > 0.0:
		var alpha := minf(_district_time, 1.0)
		_text(Vector2(size.x / 2.0, size.y - 40), _district, 40, Color(0.93, 0.9, 0.78, alpha), false, true)
	if main.gps.active:
		_text(Vector2(26, RADIUS * 2 + 92), "%s  %d m" % [main.gps.label, int(main.gps.distance)], 24, main.gps.COLOR)
	var wanted: int = main.police.stars()
	# Blinks while the police are still looking.
	if wanted > 0 and (main.police.unseen == 0.0 or fmod(main.police.unseen, 0.8) < 0.5):
		for i in 5:
			_star(Vector2(right - 176 + i * 40, 232), 17.0, Color("f4c430") if i < wanted else Color(0, 0, 0, 0.45))
	if main.drive.car:
		# Left of the weapon box: further down is where the SAIR button sits.
		_text(Vector2(right - 310, 128), "%d km/h" % int(absf(main.drive.speed) * 3.6), 40, Color("f4e7cd"), true)
		var damage: float = main.drive.car.get_meta("damage", 0.0)
		if damage >= 1.0:
			_text(Vector2(right - 310, 164), "%s %d%%" % [Settings.t("CARRO"), int(100.0 - damage)], 26,
				Color("e0563c") if damage >= 50.0 else Color("f4e7cd"), true)
	_text(Vector2(26, RADIUS * 2 + 62), "%d FPS" % Engine.get_frames_per_second(), 16, Color("f1eee2"))


## Heavy text with a black outline. `at` is the left, right or middle of the baseline.
func _text(at: Vector2, text: String, font_size: int, color: Color, align_right := false, centred := false) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if align_right:
		at.x -= width
	elif centred:
		at.x -= width / 2.0
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, font_size / 4, Color(0, 0, 0, color.a))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _star(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for n in 10:
		points.append(at + Vector2.from_angle(n * PI / 5.0 - PI / 2.0) * (radius if n % 2 == 0 else radius * 0.45))
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, Color.BLACK, 3.0, true)


## Turns with the camera: streets, people from gangs, traffic and north.
func _draw_radar(centre: Vector2) -> void:
	var yaw: float = main.camera_rig.yaw
	var here := Vector2(player.position.x, player.position.z)
	# Indoors the radar keeps showing the street outside the door.
	if main.interiors and main.interiors.inside != "":
		var door: Vector3 = main.interiors.doors[main.interiors.inside]
		here = Vector2(door.x, door.z)
	var reach := RADIUS / SCALE
	draw_circle(centre, RADIUS, Color("55664a"))
	var near := Vector2i(((City.unbend(here) + Vector2.ONE * City.HALF) / City.PITCH).round())
	for y in range(near.y - 3, near.y + 4):
		for x in range(near.x - 3, near.x + 4):
			var node := Vector2i(x, y)
			if x < 0 or y < 0 or x >= Roads.SIZE or y >= Roads.SIZE:
				continue
			for other in [node + Vector2i.RIGHT, node + Vector2i.DOWN]:
				if Roads.is_open(node, other):
					var street := Roads.curve(node, other)
					for i in range(1, street.size()):
						_radar_line(centre, here, yaw, street[i - 1], street[i], Color("b9b6a8"), City.ROAD * SCALE * 0.55)
	if here.x < -City.EDGE + reach:
		var z := here.y - reach
		while z < here.y + reach:
			if z > Countryside.NORTH and z < Countryside.SOUTH:
				_radar_line(centre, here, yaw, Vector2(Countryside.river_x(z), z), Vector2(Countryside.river_x(z + 12.0), z + 12.0), Color("4f9fc4"), 24.0 * SCALE)
			z += 12.0
		for road in Countryside.ROADS:
			for i in range(1, road.size()):
				# Short pieces, so a long stretch still shows when both ends are off the radar.
				var steps := ceili(road[i - 1].distance_to(road[i]) / 20.0)
				for n in steps:
					_radar_line(centre, here, yaw, road[i - 1].lerp(road[i], float(n) / steps), road[i - 1].lerp(road[i], float(n + 1) / steps), Color("c8a46a"), 6.4 * SCALE)
	var path: PackedVector2Array = main.gps.route
	for i in range(1, path.size()):
		_radar_line(centre, here, yaw, path[i - 1], path[i], main.gps.COLOR, 4.0)
	if main.gps.active:
		var goal: Vector2 = ((main.gps.target - here) * SCALE).rotated(yaw).limit_length(RADIUS - 8)
		draw_circle(centre + goal, 7, Color.BLACK)
		draw_circle(centre + goal, 5, main.gps.COLOR)
	if main.missions:
		for mission in main.missions.available():
			_blip(centre, here, yaw, main.missions.spot(mission.start), Color("f2c21a"), "T" if mission.get("job", false) else "M")
		var goal_at: Variant = main.missions.target()
		if goal_at != null:
			_blip(centre, here, yaw, goal_at, Color("ffdf40"), "!")
	for car in life.cars:
		_dot(centre, here, yaw, car.node.position, Color("e8e4d8"), 3.0)
	for member in gangs.members:
		_dot(centre, here, yaw, member.body.position, Color("d63a32") if member.hostile else Color("e8c23a"), 4.0)
	for unit in main.police.cars:
		_dot(centre, here, yaw, unit.body.position, Color("2f6fff"), 4.5)
	for officer in main.police.officers:
		_dot(centre, here, yaw, officer.body.position, Color("8fb7ff"), 3.5)
	draw_arc(centre, RADIUS + 4, 0, TAU, 72, Color.BLACK, 10.0, true)
	# The player arrow points where the camera looks.
	var arrow := PackedVector2Array([centre + Vector2(0, -11), centre + Vector2(8, 9), centre + Vector2(0, 4), centre + Vector2(-8, 9)])
	draw_colored_polygon(arrow, Color.WHITE)
	var north := centre + Vector2(0, -RADIUS - 2).rotated(yaw)
	draw_circle(north, 13, Color.BLACK)
	_text(north + Vector2(0, 7), "N", 20, Color.WHITE, false, true)


## A lettered marker, kept on the rim when it is out of range.
func _blip(centre: Vector2, here: Vector2, yaw: float, at: Vector2, color: Color, letter: String) -> void:
	var offset: Vector2 = ((at - here) * SCALE).rotated(yaw).limit_length(RADIUS - 6)
	draw_circle(centre + offset, 10, Color.BLACK)
	draw_circle(centre + offset, 8, color)
	draw_string(_font, centre + offset + Vector2(-8, 6), letter, HORIZONTAL_ALIGNMENT_CENTER, 16, 15, Color.BLACK)


## One piece of street or route, clipped to the radar circle.
func _radar_line(centre: Vector2, here: Vector2, yaw: float, from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var a := ((from - here) * SCALE).rotated(yaw)
	var b := ((to - here) * SCALE).rotated(yaw)
	var limit := RADIUS - 4.0
	if a.length() > limit and b.length() > limit:
		return
	if a.length() > limit:
		a = a.lerp(b, maxf(Geometry2D.segment_intersects_circle(a, b, Vector2.ZERO, limit), 0.0))
	if b.length() > limit:
		b = b.lerp(a, maxf(Geometry2D.segment_intersects_circle(b, a, Vector2.ZERO, limit), 0.0))
	draw_line(centre + a, centre + b, color, width)


func _dot(centre: Vector2, here: Vector2, yaw: float, at: Vector3, color: Color, radius: float) -> void:
	var offset := (Vector2(at.x, at.z) - here) * SCALE
	if offset.length() < RADIUS - 6:
		draw_circle(centre + offset.rotated(yaw), radius + 1.5, Color.BLACK)
		draw_circle(centre + offset.rotated(yaw), radius, color)
