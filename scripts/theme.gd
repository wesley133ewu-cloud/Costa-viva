extends RefCounted
## Coastline lettering and colours, shared by the menu, intro and loading screen.

const CREAM := Color("f4e7cd")
const ORANGE := Color("ee8a2e")
const RED := Color("d0342c")
const INK := Color("140a10")
const GREY := Color("b6a99a")
const TITLE_FILE := preload("res://assets/fonts/CostaTitle.ttf")


static func title_font() -> Font:
	var font := FontVariation.new()
	font.base_font = TITLE_FILE
	font.fallbacks = [ThemeDB.fallback_font]
	return font


static func body_font() -> Font:
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.8
	font.variation_transform = Transform2D(Vector2(0.9, 0), Vector2(0, 1), Vector2.ZERO)
	return font


## The COASTLINE wordmark with shadow, outline and underline, centred on `at`.
static func logo(canvas: CanvasItem, at: Vector2, font_size: int, alpha := 1.0) -> void:
	var font := title_font()
	var text := "Coastline"
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var from := at - Vector2(width / 2.0, -font_size * 0.3)
	var shadow := from + Vector2.ONE * font_size * 0.07
	canvas.draw_string_outline(font, shadow, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, font_size / 5, Color(0, 0, 0, 0.55 * alpha))
	canvas.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, font_size / 5, Color(INK, alpha))
	canvas.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, font_size / 14, Color(ORANGE, alpha))
	canvas.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(CREAM, alpha))
	var y := from.y + font_size * 0.3
	var swoosh := PackedVector2Array([Vector2(from.x - width * 0.02, y + font_size * 0.1),
		Vector2(from.x + width * 1.04, y - font_size * 0.07), Vector2(from.x + width * 0.2, y + font_size * 0.11)])
	canvas.draw_colored_polygon(swoosh, Color(CREAM, alpha))
