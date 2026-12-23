extends Control
## COASTLINE main menu and pause system, integrated with the existing Costa Viva world.

const City := preload("res://scripts/city.gd")
const CREAM := Color("#f4e5c8")
const ORANGE := Color("#e9783e")
const DARK := Color("#100d10")
const MUTED := Color("#c6b9a6")
const SAVE_PREFIX := "user://costa_viva_slot_"

var player: CharacterBody3D
var controls: Control
var hud: Control
var camera_rig: Node3D

var page := "main"
var _settings_return_page := "main"
var _menu_layer: Control
var _page_root: Control
var _fade: ColorRect
var _pause_button: Button
var _transitioning := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_frame()
	_render_page("main")
	_set_game_active(false)


func _build_frame() -> void:
	_menu_layer = Control.new()
	_menu_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_menu_layer)

	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.018, 0.025, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_layer.add_child(shade)

	var sunset := ColorRect.new()
	sunset.color = Color(0.55, 0.22, 0.15, 0.13)
	sunset.anchor_bottom = 0.48
	sunset.anchor_right = 1.0
	sunset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_layer.add_child(sunset)

	_page_root = Control.new()
	_page_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_menu_layer.add_child(_page_root)

	_pause_button = _make_button("PAUSAR  [ESC]", Callable(self, "_open_pause"), false)
	_pause_button.custom_minimum_size = Vector2(170, 48)
	_pause_button.anchor_left = 1.0
	_pause_button.anchor_right = 1.0
	_pause_button.offset_left = -194
	_pause_button.offset_right = -24
	_pause_button.offset_top = 22
	_pause_button.offset_bottom = 70
	_pause_button.visible = false
	add_child(_pause_button)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.z_index = 100
	add_child(_fade)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if page == "game":
			_open_pause()
		elif page == "pause":
			_show_page("game")
		elif page == "main":
			_show_page("exit")
		elif page == "settings" or page == "save" or page == "load":
			_show_page(_settings_return_page)
		else:
			_show_page("main")
		get_viewport().set_input_as_handled()


func _show_page(target: String, animate := true) -> void:
	if _transitioning:
		return
	if not animate:
		_render_page(target)
		return
	_transitioning = true
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 0.82, 0.16)
	tween.tween_callback(func() -> void: _render_page(target))
	tween.tween_property(_fade, "color:a", 0.0, 0.24)
	tween.finished.connect(func() -> void: _transitioning = false)


func _render_page(target: String) -> void:
	page = target
	if target == "game":
		_menu_layer.visible = false
		_pause_button.visible = true
		_set_game_active(true)
		return

	_menu_layer.visible = true
	_pause_button.visible = false
	_set_game_active(false)
	for child in _page_root.get_children():
		child.queue_free()

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.045, 0.035, 0.04, 0.93)
	panel_style.border_color = Color(0.85, 0.48, 0.29, 0.82)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(7)
	panel_style.content_margin_left = 38
	panel_style.content_margin_right = 38
	panel_style.content_margin_top = 28
	panel_style.content_margin_bottom = 28
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 11)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(box)

	match target:
		"main":
			_brand(box)
			box.add_child(_button("JOGAR", Callable(self, "_go_new"), true))
			box.add_child(_button("CONTINUAR", Callable(self, "_continue_latest")))
			box.add_child(_button("CARREGAR JOGO", Callable(self, "_go_load")))
			box.add_child(_button("CONFIGURAÇÕES", Callable(self, "_go_settings")))
			box.add_child(_button("CRÉDITOS", Callable(self, "_go_credits")))
			box.add_child(_button("SAIR", Callable(self, "_go_exit")))
			box.add_child(_label("COSTA VIVA  •  MUNDO ABERTO", 12, MUTED))
		"new":
			_confirm(box, "NOVO JOGO", "Começar uma nova jornada em Costa Viva?", "COMEÇAR", Callable(self, "_start_new_game"))
		"exit":
			_confirm(box, "SAIR DO JOGO", "Tem certeza de que deseja sair?", "SIM, SAIR", Callable(self, "_exit_game"))
		"settings":
			_settings(box)
		"credits":
			_credits(box)
		"load":
			_save_load(box, false)
		"save":
			_save_load(box, true)
		"pause":
			_pause(box)
		_:
			_brand(box)
			box.add_child(_button("VOLTAR", Callable(self, "_go_main")))


func _label(caption: String, font_size: int, color: Color = CREAM) -> Label:
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _brand(box: VBoxContainer) -> void:
	box.add_child(_label("COASTLINE", 58, CREAM))
	box.add_child(_label("SUNSET CITY  •  YOUR STORY BEGINS HERE", 12, Color("#f6b77f")))
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 8
	box.add_child(spacer)


func _make_button(caption: String, action: Callable, highlighted := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 54)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", DARK if highlighted else CREAM)
	button.add_theme_color_override("font_hover_color", DARK)
	button.add_theme_color_override("font_pressed_color", DARK)
	var normal := StyleBoxFlat.new()
	normal.bg_color = CREAM if highlighted else Color(0.035, 0.028, 0.03, 0.88)
	normal.border_color = ORANGE if highlighted else Color(0.55, 0.37, 0.28, 0.8)
	normal.set_border_width_all(2 if highlighted else 1)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	var hover := normal.duplicate()
	hover.bg_color = ORANGE if not highlighted else Color("#fff0d8")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.pressed.connect(action)
	return button


func _button(caption: String, action: Callable, highlighted := false) -> Button:
	return _make_button(caption, action, highlighted)


func _confirm(box: VBoxContainer, heading: String, question: String, yes_text: String, yes_action: Callable) -> void:
	box.add_child(_label("COASTLINE", 42))
	box.add_child(_label(heading, 27, ORANGE))
	box.add_child(_label(question, 17, CREAM))
	box.add_child(_button(yes_text, yes_action, true))
	box.add_child(_button("VOLTAR", Callable(self, "_go_main")))


func _settings(box: VBoxContainer) -> void:
	box.add_child(_label("CONFIGURAÇÕES", 34))
	box.add_child(_label("ÁUDIO", 18, ORANGE))
	_add_audio_slider(box, "Volume geral", "Master")
	var music_bus := AudioServer.get_bus_index("Music")
	if music_bus >= 0:
		_add_audio_slider(box, "Música", "Music")
	var sfx_bus := AudioServer.get_bus_index("SFX")
	if sfx_bus >= 0:
		_add_audio_slider(box, "Efeitos", "SFX")

	box.add_child(_label("VÍDEO", 18, ORANGE))
	var fullscreen := CheckButton.new()
	fullscreen.text = "Tela cheia"
	fullscreen.add_theme_color_override("font_color", CREAM)
	fullscreen.button_pressed = get_window().mode == Window.MODE_FULLSCREEN
	fullscreen.toggled.connect(func(enabled: bool) -> void:
		get_window().mode = Window.MODE_FULLSCREEN if enabled else Window.MODE_WINDOWED
	)
	box.add_child(fullscreen)

	var vsync := CheckButton.new()
	vsync.text = "Sincronização vertical"
	vsync.add_theme_color_override("font_color", CREAM)
	vsync.button_pressed = DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	vsync.toggled.connect(func(enabled: bool) -> void:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if enabled else DisplayServer.VSYNC_DISABLED)
	)
	box.add_child(vsync)
	box.add_child(_button("VOLTAR", Callable(self, "_close_settings")))


func _add_audio_slider(box: VBoxContainer, caption: String, bus_name: String) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 145
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", CREAM)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = AudioServer.get_bus_volume_linear(bus_index)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float) -> void:
		AudioServer.set_bus_volume_linear(bus_index, value)
	)
	row.add_child(slider)
	box.add_child(row)


func _credits(box: VBoxContainer) -> void:
	box.add_child(_label("CRÉDITOS", 36))
	box.add_child(_label("COAST VIVA", 32, ORANGE))
	box.add_child(_label("Um mundo aberto em construção.", 17))
	box.add_child(_label("Direção, arte e desenvolvimento", 15, MUTED))
	box.add_child(_button("VOLTAR", Callable(self, "_go_main")))


func _save_load(box: VBoxContainer, saving: bool) -> void:
	box.add_child(_label("SALVAR JOGO" if saving else "CARREGAR JOGO", 32))
	for slot in range(1, 4):
		var status := "SALVO" if FileAccess.file_exists(_slot_path(slot)) else "VAZIO"
		var caption := "SLOT %d  —  %s" % [slot, status]
		box.add_child(_button(caption, Callable(self, "_slot_pressed").bind(slot, saving)))
	box.add_child(_button("VOLTAR", Callable(self, "_return_from_slots")))


func _slot_path(slot: int) -> String:
	return SAVE_PREFIX + str(slot) + ".json"


func _slot_pressed(slot: int, saving: bool) -> void:
	if saving:
		_save_slot(slot)
		_show_page("save")
	else:
		_load_slot(slot)


func _save_slot(slot: int) -> void:
	if not is_instance_valid(player):
		return
	var data := {
		"version": 1,
		"position": [player.global_position.x, player.global_position.y, player.global_position.z],
		"rotation_y": player.rotation.y,
		"saved_at": Time.get_unix_time_from_system()
	}
	var file := FileAccess.open(_slot_path(slot), FileAccess.WRITE)
	if file == null:
		push_error("Costa Viva: não foi possível criar o arquivo de salvamento.")
		return
	file.store_string(JSON.stringify(data))


func _load_slot(slot: int) -> void:
	var path := _slot_path(slot)
	if not FileAccess.file_exists(path):
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or not parsed.has("position") or parsed["position"].size() != 3:
		push_warning("Costa Viva: slot de salvamento inválido.")
		return
	if is_instance_valid(player):
		var saved_position: Array = parsed["position"]
		player.global_position = Vector3(float(saved_position[0]), float(saved_position[1]), float(saved_position[2]))
		player.rotation.y = float(parsed.get("rotation_y", 0.0))
		player.velocity = Vector3.ZERO
	_show_page("game")


func _continue_latest() -> void:
	var newest_slot := 0
	var newest_time := -1
	for slot in range(1, 4):
		var path := _slot_path(slot)
		if FileAccess.file_exists(path):
			var modified := FileAccess.get_modified_time(path)
			if modified > newest_time:
				newest_time = modified
				newest_slot = slot
	if newest_slot == 0:
		_show_page("load")
	else:
		_load_slot(newest_slot)


func _start_game() -> void:
	# Backward-compatible entry point used by the existing smoke test.
	_start_new_game()


func _start_new_game() -> void:
	if is_instance_valid(player):
		player.global_position = City.SPAWN
		player.velocity = Vector3.ZERO
		player.rotation = Vector3.ZERO
	_show_page("game")


func _set_game_active(active: bool) -> void:
	get_tree().paused = not active
	if is_instance_valid(player):
		player.set_physics_process(active)
	if is_instance_valid(controls):
		controls.visible = active
	if is_instance_valid(hud):
		hud.visible = active


func _open_pause() -> void:
	_show_page("pause")


func _pause(box: VBoxContainer) -> void:
	box.add_child(_label("JOGO PAUSADO", 36))
	box.add_child(_button("CONTINUAR", Callable(self, "_resume_game"), true))
	box.add_child(_button("SALVAR JOGO", Callable(self, "_go_save")))
	box.add_child(_button("CONFIGURAÇÕES", Callable(self, "_go_settings")))
	box.add_child(_button("VOLTAR AO MENU", Callable(self, "_go_main")))


func _resume_game() -> void:
	_show_page("game")


func _go_main() -> void:
	_show_page("main")


func _go_new() -> void:
	_show_page("new")


func _go_exit() -> void:
	_show_page("exit")


func _go_settings() -> void:
	_settings_return_page = "pause" if page == "pause" else "main"
	_show_page("settings")


func _close_settings() -> void:
	_show_page(_settings_return_page)


func _go_credits() -> void:
	_show_page("credits")


func _go_load() -> void:
	_settings_return_page = "main"
	_show_page("load")


func _go_save() -> void:
	_settings_return_page = "pause"
	_show_page("save")


func _return_from_slots() -> void:
	_show_page(_settings_return_page)


func _exit_game() -> void:
	get_tree().quit()
