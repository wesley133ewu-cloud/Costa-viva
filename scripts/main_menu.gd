extends Control
## Main menu and pause overlay for Costa Viva.

var player: CharacterBody3D
var controls: Control
var hud: Control
var camera_rig: Node3D
var _menu_layer: Control
var _root: VBoxContainer
var _home: VBoxContainer
var _settings: VBoxContainer
var _pause_button: Button
var _is_active := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_interface()
	_set_game_active(false)


func _build_interface() -> void:
	_menu_layer = Control.new()
	_menu_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_menu_layer)

	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.04, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu_layer.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.065, 0.085, 0.98)
	panel_style.border_color = Color(0.18, 0.66, 0.7, 0.95)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(18)
	panel_style.set_content_margin_all(30)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", 16)
	panel.add_child(_root)

	var title := Label.new()
	title.text = "COSTA VIVA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(0.42, 0.86, 0.87))
	_root.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "SUA CIDADE. SUA HISTÓRIA."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color(0.72, 0.79, 0.82))
	_root.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 12
	_root.add_child(spacer)

	_home = VBoxContainer.new()
	_home.add_theme_constant_override("separation", 11)
	_root.add_child(_home)
	_add_button(_home, "JOGAR", _start_game, true)
	_add_button(_home, "CONFIGURAÇÕES", _open_settings)
	_add_button(_home, "SAIR", _exit_game)

	_settings = VBoxContainer.new()
	_settings.add_theme_constant_override("separation", 12)
	_settings.visible = false
	_root.add_child(_settings)

	var settings_title := Label.new()
	settings_title.text = "CONFIGURAÇÕES"
	settings_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_title.add_theme_font_size_override("font_size", 22)
	settings_title.add_theme_color_override("font_color", Color(0.42, 0.86, 0.87))
	_settings.add_child(settings_title)

	var info := Label.new()
	info.text = "MOVIMENTAÇÃO\nAnalógico esquerdo: andar\nArraste o lado direito: câmera\nBotões: correr e pular"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 15)
	info.add_theme_color_override("font_color", Color(0.86, 0.9, 0.91))
	_settings.add_child(info)
	_add_button(_settings, "VOLTAR", _close_settings)

	_pause_button = _make_button("PAUSAR", _pause_game)
	_pause_button.anchor_left = 1.0
	_pause_button.anchor_right = 1.0
	_pause_button.offset_left = -150
	_pause_button.offset_right = -24
	_pause_button.offset_top = 22
	_pause_button.offset_bottom = 76
	_pause_button.visible = false
	add_child(_pause_button)


func _make_button(caption: String, action: Callable, highlighted := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 58)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 17)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.19, 0.22, 1.0) if highlighted else Color(0.07, 0.105, 0.13, 1.0)
	normal.border_color = Color(0.25, 0.78, 0.78, 1.0) if highlighted else Color(0.22, 0.36, 0.4, 1.0)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(10)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.12, 0.29, 0.32, 1.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_color_override("font_color", Color(0.94, 0.98, 0.98))
	button.pressed.connect(action)
	return button


func _add_button(parent: Container, caption: String, action: Callable, highlighted := false) -> void:
	parent.add_child(_make_button(caption, action, highlighted))


func _start_game() -> void:
	_set_game_active(true)
	if is_instance_valid(camera_rig) and camera_rig.has_method("play_intro"):
		camera_rig.play_intro()


func _pause_game() -> void:
	_set_game_active(false)


func _set_game_active(active: bool) -> void:
	_is_active = active
	visible = true
	_menu_layer.visible = not active
	_pause_button.visible = active
	if is_instance_valid(player):
		player.set_physics_process(active)
	if is_instance_valid(controls):
		controls.visible = active
	if is_instance_valid(hud):
		hud.visible = active


func _open_settings() -> void:
	_home.visible = false
	_settings.visible = true


func _close_settings() -> void:
	_settings.visible = false
	_home.visible = true


func _exit_game() -> void:
	get_tree().quit()
