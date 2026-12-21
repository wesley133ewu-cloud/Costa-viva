extends PanelContainer
## Current neighbourhood, clock and frame rate.

const City := preload("res://scripts/world/city.gd")

var player: Node3D
var day_night
var missions
var _label := Label.new()
var _timer := 0.0


func _ready() -> void:
	position = Vector2(40, 24)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.05, 0.08, 0.6)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(16)
	add_theme_stylebox_override("panel", style)
	_label.add_theme_font_size_override("font_size", 22)
	add_child(_label)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.25
	var hour: float = day_night.hour
	_label.text = "%s\n%02d:%02d   %d FPS\nR$ %d\nEntrega: %d m" % [City.district_name(player.position.z), int(hour), int(fmod(hour, 1.0) * 60.0),
		Engine.get_frames_per_second(), missions.config.money, int(missions.distance())]
