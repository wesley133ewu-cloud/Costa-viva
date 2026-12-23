extends Control
## Open-world style HUD with an original look: radar, clock, health and district name.

const Settings := preload("res://scripts/game_settings.gd")
const City := preload("res://scripts/city.gd")
const Roads := preload("res://scripts/roads.gd")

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


func _process(delta: float) -> void:
	var district := City.district_name(player.position.z)
	var turf: String = gangs.turf_at(player.position)
	if not turf.is_empty():
		district = "%s %s" % [Settings.t("TERRITÓRIO"), turf.to_upper()]
	var street := Roads.street_name(player.position)
	if turf.is_empty() and not street.is_empty():
		district = "%s - %s" % [street, district]
	if district != _district:
		_district = district
		_district_time = 5.0
	_district_time = maxf(_district_time - delta, 0.0)
	if visible:
		queue_redraw()


func _draw() -> void:
	_draw_radar(Vector2(RADIUS + 26, RADIUS + 26))
	var right := size.x - 30.0
	_text(Vector2(right, 128), clock(main._day_phase), 46, Color("f1eee2"), true)
	# Health bar.
	var bar := Rect2(right - 190, 144, 190, 18)
	draw_rect(bar.grow(4), Color.BLACK)
	draw_rect(bar, Color("4a1414"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(player.health / 100.0, 0.0, 1.0), bar.size.y)), Color("c4302b"))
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
	if main.drive.car:
		_text(Vector2(right, 210), "%d km/h" % int(absf(main.drive.speed) * 3.6), 40, Color("f4e7cd"), true)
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


## Turns with the camera: streets, people from gangs, traffic and north.
func _draw_radar(centre: Vector2) -> void:
	var yaw: float = main.camera_rig.yaw
	var here := Vector2(player.position.x, player.position.z)
	var reach := RADIUS / SCALE
	draw_circle(centre, RADIUS, Color("55664a"))
	for k in City.BLOCKS + 1:
		var road := -City.HALF + k * City.PITCH
		for axis in 2:
			var away := road - here[axis]
			if absf(away) >= reach:
				continue
			var half := sqrt(reach * reach - away * away)
			var from := maxf(-half, -City.HALF - here[1 - axis])
			var to := minf(half, City.HALF - here[1 - axis])
			if from >= to:
				continue
			var a := Vector2(away, from) if axis == 0 else Vector2(from, away)
			var b := Vector2(away, to) if axis == 0 else Vector2(to, away)
			draw_line(centre + a.rotated(yaw) * SCALE, centre + b.rotated(yaw) * SCALE, Color("b9b6a8"), City.ROAD * SCALE * 0.55)
	var path: PackedVector2Array = main.gps.route
	for i in range(1, path.size()):
		var a := ((path[i - 1] - here) * SCALE).rotated(yaw)
		var b := ((path[i] - here) * SCALE).rotated(yaw)
		var inside := Geometry2D.segment_intersects_circle(a, b, Vector2.ZERO, RADIUS - 4)
		if a.length() > RADIUS - 4:
			if inside < 0.0:
				continue
			a = a.lerp(b, inside)
		if b.length() > RADIUS - 4:
			b = b.lerp(a, maxf(Geometry2D.segment_intersects_circle(b, a, Vector2.ZERO, RADIUS - 4), 0.0))
		draw_line(centre + a, centre + b, main.gps.COLOR, 4.0)
	if main.gps.active:
		var goal: Vector2 = ((main.gps.target - here) * SCALE).rotated(yaw).limit_length(RADIUS - 8)
		draw_circle(centre + goal, 7, Color.BLACK)
		draw_circle(centre + goal, 5, main.gps.COLOR)
	for car in life.cars:
		_dot(centre, here, yaw, car.node.position, Color("e8e4d8"), 3.0)
	for member in gangs.members:
		_dot(centre, here, yaw, member.body.position, Color("d63a32") if member.hostile else Color("e8c23a"), 4.0)
	draw_arc(centre, RADIUS + 4, 0, TAU, 72, Color.BLACK, 10.0, true)
	# The player arrow points where the camera looks.
	var arrow := PackedVector2Array([centre + Vector2(0, -11), centre + Vector2(8, 9), centre + Vector2(0, 4), centre + Vector2(-8, 9)])
	draw_colored_polygon(arrow, Color.WHITE)
	var north := centre + Vector2(0, -RADIUS - 2).rotated(yaw)
	draw_circle(north, 13, Color.BLACK)
	_text(north + Vector2(0, 7), "N", 20, Color.WHITE, false, true)


func _dot(centre: Vector2, here: Vector2, yaw: float, at: Vector3, color: Color, radius: float) -> void:
	var offset := (Vector2(at.x, at.z) - here) * SCALE
	if offset.length() < RADIUS - 6:
		draw_circle(centre + offset.rotated(yaw), radius + 1.5, Color.BLACK)
		draw_circle(centre + offset.rotated(yaw), radius, color)
