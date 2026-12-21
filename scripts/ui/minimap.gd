extends Control
## North-up radar: streets, traffic, delivery target and the player.

const City := preload("res://scripts/world/city.gd")
const SIDE := 190.0
const RANGE := 80.0

var player
var camera_rig
var traffic
var missions
var margin := 0.0
var _timer := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -SIDE - 130.0 - margin
	offset_right = -130.0 - margin
	offset_top = 20.0
	offset_bottom = 20.0 + SIDE


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.1
		queue_redraw()


func _point(world: Vector3) -> Vector2:
	var offset: Vector3 = world - player.position
	return size / 2 + Vector2(offset.x, offset.z) * SIDE / (RANGE * 2)


func _draw() -> void:
	var k := SIDE / (RANGE * 2)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.11, 0.14, 0.72))
	for n in City.BLOCKS + 1:
		var road := (n - City.BLOCKS / 2.0) * City.PITCH
		var x := _point(Vector3(road, 0, 0)).x
		var y := _point(Vector3(0, 0, road)).y
		var width := City.ROAD * k
		draw_rect(Rect2(x - width / 2, _point(Vector3(0, 0, -City.HALF)).y, width, City.HALF * 2 * k), Color(0.45, 0.48, 0.53))
		draw_rect(Rect2(_point(Vector3(-City.HALF, 0, 0)).x, y - width / 2, City.HALF * 2 * k, width), Color(0.45, 0.48, 0.53))
	draw_rect(Rect2(_point(Vector3(-City.HALF, 0, 134)), Vector2(City.HALF * 2, 28) * k), Color(0.8, 0.68, 0.45, 0.8))
	for car in traffic.cars:
		draw_circle(_point(car.position), 3.0, Color(0.4, 0.75, 1.0))
	var target := _point(missions.target).clamp(Vector2(8, 8), size - Vector2(8, 8))
	draw_circle(target, 7.0, Color(1.0, 0.75, 0.1))
	var heading: float = player.vehicle.rotation.y if player.vehicle else player.model.rotation.y
	var tip := Vector2(0, -10).rotated(-heading)
	var side := Vector2(6, 6).rotated(-heading)
	var other := Vector2(-6, 6).rotated(-heading)
	draw_colored_polygon(PackedVector2Array([size / 2 + tip, size / 2 + side, size / 2 + other]), Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.5), false, 2.0)
