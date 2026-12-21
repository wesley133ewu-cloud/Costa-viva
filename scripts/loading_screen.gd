extends CanvasLayer
## Cinematic original loading screen for Costa Viva.

const Settings := preload("res://scripts/game_settings.gd")

var _elapsed := 0.0
var _progress := 0.0
var _panel: Control
var _background: GradientTexture2D


func _ready() -> void:
	layer = 100
	var sky := Gradient.new()
	sky.set_color(0, Color("#f5a36e"))
	sky.add_point(0.42, Color("#d95d55"))
	sky.add_point(1.0, Color("#29243c"))
	_background = GradientTexture2D.new()
	_background.gradient = sky
	_background.fill_from = Vector2(0.5, 0.0)
	_background.fill_to = Vector2(0.5, 1.0)
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.draw.connect(_draw_screen)
	_panel.set_process(true)
	_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_panel)
	_panel.set_process(true)
	_panel.process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_elapsed += delta
	_progress = minf(_elapsed / 2.8, 1.0)
	if is_instance_valid(_panel):
		_panel.queue_redraw()


func dismiss() -> void:
	await get_tree().create_timer(2.8, true, false, true).timeout
	var tween := create_tween()
	tween.tween_property(_panel, "modulate:a", 0.0, 0.65)
	await tween.finished
	queue_free()


func _draw_screen() -> void:
	var size := get_viewport().get_visible_rect().size
	var w := size.x
	var h := size.y
	_panel.draw_texture_rect(_background, Rect2(Vector2.ZERO, size), false)
	_panel.draw_circle(Vector2(w * 0.77, h * 0.34), h * 0.105, Color("#ffd9a0"))
	_panel.draw_circle(Vector2(w * 0.77, h * 0.34), h * 0.13, Color(1.0, 0.72, 0.46, 0.13))
	# Distant coastal skyline.
	for i in range(18):
		var x := float(i) * w / 17.0
		var bw := w * (0.025 + float((i * 7) % 5) * 0.008)
		var bh := h * (0.12 + float((i * 11) % 7) * 0.035)
		_panel.draw_rect(Rect2(x, h * 0.59 - bh, bw, bh), Color("#514052"))
		for win in range(2, 6):
			var wy := h * 0.59 - bh + float(win) * h * 0.025
			if wy < h * 0.58:
				_panel.draw_rect(Rect2(x + bw * 0.25, wy, maxf(2.0, bw * 0.12), h * 0.008), Color(1.0, 0.72, 0.43, 0.55))
	# Dark foreground coast and palms.
	_panel.draw_colored_polygon(PackedVector2Array([Vector2(0,h*0.72),Vector2(w*0.2,h*0.68),Vector2(w*0.42,h*0.73),Vector2(w*0.66,h*0.69),Vector2(w,h*0.72),Vector2(w,h),Vector2(0,h)]), Color("#191c2c"))
	for px in [w * 0.12, w * 0.9]:
		_panel.draw_line(Vector2(px,h*0.78),Vector2(px-w*0.018,h*0.37),Color("#171b29"),maxf(4.0,w*0.006),true)
		for a in range(6):
			var angle := -PI * 0.92 + float(a) * PI * 0.19
			var tip := Vector2(px-w*0.018,h*0.37)+Vector2(cos(angle)*w*0.075,sin(angle)*h*0.095)
			_panel.draw_line(Vector2(px-w*0.018,h*0.37),tip,Color("#171b29"),maxf(3.0,w*0.004),true)
	var title_font := ThemeDB.fallback_font
	var title_size := int(clampf(w * 0.065, 28.0, 72.0))
	_panel.draw_string(title_font, Vector2(w*0.075,h*0.19), "COSTA VIVA", HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, Color("#fff0d7"))
	_panel.draw_string(title_font, Vector2(w*0.08,h*0.235), Settings.t("UMA NOVA COSTA, UMA NOVA HISTÓRIA"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(title_size*0.22), Color("#ffe0c4"))
	var bar_x := w * 0.08
	var bar_y := h * 0.88
	var bar_w := w * 0.36
	_panel.draw_rect(Rect2(bar_x,bar_y,bar_w,5),Color(1,1,1,0.3))
	_panel.draw_rect(Rect2(bar_x,bar_y,bar_w*_progress,5),Color("#ffd29b"))
	_panel.draw_string(title_font, Vector2(bar_x,bar_y+28), Settings.t("PREPARANDO SUA JORNADA"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(title_size*0.18), Color("#f6dfca"))
	_panel.draw_string(title_font, Vector2(bar_x+bar_w,bar_y+28), str(int(_progress*100.0))+"%", HORIZONTAL_ALIGNMENT_RIGHT, -1, int(title_size*0.18), Color("#f6dfca"))
