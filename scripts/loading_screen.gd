extends CanvasLayer
## Loading screen: illustrated panels made from the game itself (tools/make_loading_art.py).

const Settings := preload("res://scripts/game_settings.gd")

const ART: Array[Texture2D] = [preload("res://assets/ui/load_1.jpg"), preload("res://assets/ui/load_2.jpg"),
	preload("res://assets/ui/load_3.jpg")]
# Panel placement as fractions of the screen.
const PANELS: Array[Rect2] = [Rect2(0.03, 0.05, 0.36, 0.9), Rect2(0.41, 0.05, 0.56, 0.42),
	Rect2(0.41, 0.49, 0.56, 0.34)]
const TIPS: Array[String] = [
	"Cada bairro tem sua gangue. Bata em um e o grupo todo reage.",
	"O radar mostra carros, gangues e o norte.",
	"Se o jogo engasgar, diminua a distância de visão nas opções.",
]

var _progress := 0.0
var _panel: Control
var _font := FontVariation.new()


func _ready() -> void:
	layer = 100
	_font.base_font = ThemeDB.fallback_font
	_font.variation_embolden = 1.2
	_font.variation_transform = Transform2D(Vector2(0.9, 0), Vector2(0.18, 1), Vector2.ZERO)
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.draw.connect(_draw_screen)
	add_child(_panel)


func set_progress(value: float) -> void:
	_progress = value
	_panel.queue_redraw()


func dismiss() -> void:
	set_progress(1.0)
	await get_tree().create_timer(0.3, true, false, true).timeout
	var tween := create_tween()
	tween.tween_property(_panel, "modulate:a", 0.0, 0.65)
	await tween.finished
	queue_free()


func _draw_screen() -> void:
	var size := _panel.size
	_panel.draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	for i in ART.size():
		var frame := Rect2(PANELS[i].position * size, PANELS[i].size * size)
		_panel.draw_rect(frame.grow(5), Color("e9e2cf"))
		_panel.draw_texture_rect_region(ART[i], frame, _cover(ART[i].get_size(), frame.size))
	var title := int(size.y * 0.15)
	_text(Vector2(size.x * 0.965, size.y * 0.8), "COSTA VIVA", title, Color("f4efe0"), true)
	var bar := Rect2(size.x * 0.41, size.y * 0.87, size.x * 0.56, size.y * 0.028)
	_panel.draw_rect(bar.grow(3), Color("e9e2cf"))
	_panel.draw_rect(bar, Color("26261f"))
	_panel.draw_rect(Rect2(bar.position, Vector2(bar.size.x * _progress, bar.size.y)), Color("e0a526"))
	var small := int(size.y * 0.03)
	_text(Vector2(bar.position.x, size.y * 0.945), Settings.t(TIPS[mini(int(_progress * TIPS.size()), TIPS.size() - 1)]),
		small, Color("cfc8b4"))
	_text(Vector2(bar.end.x, size.y * 0.985), "%d%%" % int(_progress * 100.0), small, Color("f4efe0"), true)


## The part of an image that fills `frame` without stretching.
static func _cover(image: Vector2, frame: Vector2) -> Rect2:
	var used := frame * minf(image.x / frame.x, image.y / frame.y)
	return Rect2((image - used) / 2.0, used)


func _text(at: Vector2, text: String, font_size: int, color: Color, align_right := false) -> void:
	if align_right:
		at.x -= _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_panel.draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(4, font_size / 4), Color.BLACK)
	_panel.draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
