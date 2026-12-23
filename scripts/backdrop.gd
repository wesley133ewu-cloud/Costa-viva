extends Control
## Sunset poster behind the menus: sky, sun, sea, city, pier wheel and palms, all drawn in code.

var shade := 0.0 # Darkens the whole picture.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var horizon := h * 0.72
	var sky := [Color("6e2f55"), Color("c04a4a"), Color("ee7b36"), Color("ffb257")]
	for i in 3:
		var top := horizon * i / 3.0
		var bottom := horizon * (i + 1) / 3.0
		draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(w, top), Vector2(w, bottom), Vector2(0, bottom)]),
			PackedColorArray([sky[i], sky[i], sky[i + 1], sky[i + 1]]))
	var sun := Vector2(w * 0.62, horizon - h * 0.08)
	draw_circle(sun, h * 0.13, Color(1, 0.75, 0.4, 0.35))
	draw_circle(sun, h * 0.09, Color("ffdc8a"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for layer in 2:
		var color := Color("8a3b45") if layer == 0 else Color("3a1c2b")
		var x := w * (0.34 if layer == 0 else 0.45)
		while x < w:
			var width := rng.randf_range(0.022, 0.05) * w
			var centre := 1.0 - absf(x / w - 0.76) * 2.6
			var height := h * (0.05 + maxf(centre, 0.0) * rng.randf_range(0.12, 0.34)) * (1.0 if layer else 1.2)
			draw_rect(Rect2(x, horizon - height, width, height), color)
			if layer == 1:
				for n in 14:
					draw_rect(Rect2(x + rng.randf() * (width - 4), horizon - rng.randf() * height, 3, 3), Color("ffc46a"))
			x += width + rng.randf_range(0.0, 0.012) * w
	draw_rect(Rect2(0, horizon, w, h - horizon), Color("4a2233"))
	for n in 70:
		var y := rng.randf_range(horizon + 4, h * 0.95)
		var spread := (y - horizon) * 0.7 + 20.0
		draw_rect(Rect2(sun.x + rng.randf_range(-spread, spread), y, rng.randf_range(12, 60), 3), Color(1, 0.66, 0.34, 0.7))
	var dark := Color("170b14")
	var hub := Vector2(w * 0.91, horizon - h * 0.19)
	var radius := h * 0.16
	draw_arc(hub, radius, 0, TAU, 48, dark, 5.0, true)
	for n in 12:
		var rim := hub + Vector2.from_angle(n * TAU / 12.0) * radius
		draw_line(hub, rim, dark, 2.0, true)
		draw_circle(rim, h * 0.012, dark)
	draw_line(hub, Vector2(hub.x - radius * 0.5, horizon), dark, 6.0)
	draw_line(hub, Vector2(hub.x + radius * 0.5, horizon), dark, 6.0)
	draw_rect(Rect2(w * 0.72, horizon - 6, w * 0.28, 8), dark)
	var shore := PackedVector2Array([Vector2(0, h * 0.84), Vector2(w * 0.2, h * 0.9), Vector2(w * 0.55, h), Vector2(0, h)])
	draw_colored_polygon(shore, dark)
	_palm(Vector2(w * 0.07, h * 0.9), h * 0.66, 0.08, dark)
	_palm(Vector2(w * 0.17, h * 0.93), h * 0.48, -0.1, dark)
	_palm(Vector2(w * 0.97, h), h * 0.6, -0.12, dark)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.02, 0.05, shade))


func _palm(base: Vector2, height: float, lean: float, color: Color) -> void:
	var top := base + Vector2(height * lean, -height)
	var trunk := PackedVector2Array()
	for n in 9:
		var t := n / 8.0
		trunk.append(base.lerp(top, t) + Vector2(sin(t * PI) * height * lean * 0.3, 0))
	draw_polyline(trunk, color, height * 0.028, true)
	for n in 9:
		var angle := -PI * 1.15 + n * PI * 1.3 / 8.0
		var reach := Vector2.from_angle(angle) * height * 0.3
		var mid := top + reach * 0.55 + Vector2(0, -height * 0.04)
		var tip := top + reach + Vector2(0, height * 0.09)
		draw_colored_polygon(PackedVector2Array([top, mid + Vector2(0, -height * 0.025), tip, mid + Vector2(0, height * 0.035)]), color)
