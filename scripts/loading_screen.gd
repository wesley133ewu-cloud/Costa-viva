extends CanvasLayer
## Loading screen over the sunset poster, with real progress.

const Settings := preload("res://scripts/game_settings.gd")
const Art := preload("res://scripts/theme.gd")
const Backdrop := preload("res://scripts/backdrop.gd")

const TIPS: Array[String] = [
	"Entre em qualquer carro parado ou do trânsito.",
	"O radar mostra carros, gangues e o norte.",
	"Se o jogo engasgar, diminua a distância de visão nas opções.",
]

var _progress := 0.0
var _panel: Control
var _font: Font
var _title: Font


func _ready() -> void:
	layer = 100
	_font = Art.body_font()
	_title = Art.title_font()
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	_panel.add_child(Backdrop.new())
	var front := Control.new()
	front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	front.draw.connect(_draw_front.bind(front))
	_panel.add_child(front)


func set_progress(value: float) -> void:
	_progress = value
	_panel.get_child(1).queue_redraw()


func dismiss() -> void:
	set_progress(1.0)
	await get_tree().create_timer(0.3, true, false, true).timeout
	var tween := create_tween()
	tween.tween_property(_panel, "modulate:a", 0.0, 0.65)
	await tween.finished
	queue_free()


func _draw_front(front: Control) -> void:
	var size := front.size
	Art.logo(front, Vector2(size.x * 0.5, size.y * 0.2), int(size.y * 0.2))
	var big := int(size.y * 0.085)
	var at := Vector2(size.x * 0.08, size.y * 0.75)
	front.draw_string_outline(_title, at, Settings.t("Carregando..."), HORIZONTAL_ALIGNMENT_LEFT, -1, big, big / 5, Art.INK)
	front.draw_string(_title, at, Settings.t("Carregando..."), HORIZONTAL_ALIGNMENT_LEFT, -1, big, Art.CREAM)
	var bar := Rect2(size.x * 0.08, size.y * 0.8, size.x * 0.84, size.y * 0.032)
	front.draw_rect(bar.grow(5), Art.INK)
	front.draw_rect(Rect2(bar.position, Vector2(bar.size.x * _progress, bar.size.y)), Art.CREAM)
	var small := int(size.y * 0.033)
	var tip := "%s %s" % [Settings.t("Dica:"), Settings.t(TIPS[mini(int(_progress * TIPS.size()), TIPS.size() - 1)])]
	front.draw_string_outline(_font, Vector2(bar.position.x, size.y * 0.9), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, small, 6, Art.INK)
	front.draw_string(_font, Vector2(bar.position.x, size.y * 0.9), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Art.CREAM)
