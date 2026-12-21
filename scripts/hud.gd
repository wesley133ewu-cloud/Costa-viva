extends PanelContainer
## Current neighbourhood and frame rate.

const City := preload("res://scripts/city.gd")

var player: Node3D
var _label := Label.new()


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


func _process(_delta: float) -> void:
	_label.text = "%s\n%d FPS" % [City.district_name(player.position.z), Engine.get_frames_per_second()]
