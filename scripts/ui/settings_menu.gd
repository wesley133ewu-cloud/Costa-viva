extends PanelContainer
## Graphics, camera, audio, time of day and character.

signal closed

var config
var _rows := VBoxContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.06, 0.1, 0.93)
	style.set_corner_radius_all(20)
	style.set_content_margin_all(28)
	add_theme_stylebox_override("panel", style)
	_rows.add_theme_constant_override("separation", 14)
	add_child(_rows)
	_choice("Gráficos", "quality", ["BAIXA", "MÉDIA", "ALTA"])
	_choice("Horário", "time_mode", ["Automático", "Dia", "Entardecer", "Noite"])
	_choice("Personagem", "character", ["1", "2", "3", "4", "5"])
	_slider("Sensibilidade", "sensitivity", 0.3, 2.5)
	_slider("Volume", "volume", 0.0, 1.0)
	_slider("Distância", "distance", 0.6, 1.5)
	var close := _button("CONTINUAR")
	close.pressed.connect(func() -> void:
		hide()
		closed.emit())
	_rows.add_child(close)


func _row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 190
	label.add_theme_font_size_override("font_size", 24)
	row.add_child(label)
	_rows.add_child(row)
	return row


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(70, 58)
	button.add_theme_font_size_override("font_size", 22)
	return button


func _choice(title: String, key: String, options: Array) -> void:
	var row := _row(title)
	var group := ButtonGroup.new()
	for i in options.size():
		var button := _button(options[i])
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = config.get(key) == i
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void: config.set_value(key, i))
		row.add_child(button)


func _slider(title: String, key: String, low: float, high: float) -> void:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = config.get(key)
	slider.custom_minimum_size = Vector2(460, 48)
	slider.drag_ended.connect(func(_changed: bool) -> void: config.set_value(key, slider.value))
	_row(title).add_child(slider)
