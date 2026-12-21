extends PanelContainer
## Compact exploration HUD: district, movement state and performance.

const Settings := preload("res://scripts/game_settings.gd")
const City := preload("res://scripts/city.gd")

var player: CharacterBody3D
var gangs: Node
var _title := Label.new()
var _district := Label.new()
var _status := Label.new()


func _ready() -> void:
	position = Vector2(28, 24)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(230, 112)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.045, 0.065, 0.82)
	style.border_color = Color(0.35, 0.68, 0.72, 0.75)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(14)
	add_theme_stylebox_override("panel", style)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 5)
	add_child(stack)

	_title.text = "COSTA VIVA"
	_title.add_theme_font_size_override("font_size", 13)
	_title.add_theme_color_override("font_color", Color(0.48, 0.82, 0.84))
	stack.add_child(_title)

	_district.add_theme_font_size_override("font_size", 20)
	_district.add_theme_color_override("font_color", Color(0.96, 0.96, 0.91))
	stack.add_child(_district)

	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", Color(0.72, 0.79, 0.82))
	stack.add_child(_status)


func _process(_delta: float) -> void:
	var turf: String = gangs.turf_at(player.position)
	_district.text = City.district_name(player.position.z)
	_title.text = "COSTA VIVA" if turf.is_empty() else "%s %s" % [Settings.t("TERRITÓRIO"), turf.to_upper()]
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.2
	var player_controls = player.get("controls")
	var running: bool = moving and player_controls.is_running()
	var movement_text := Settings.t("CORRENDO" if running else ("CAMINHANDO" if moving else "PARADO"))
	_status.text = "%s %d   •   %s   •   %d FPS" % [Settings.t("VIDA"), ceili(player.health), movement_text, Engine.get_frames_per_second()]
