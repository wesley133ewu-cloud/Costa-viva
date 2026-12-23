extends Control
## Main menu, pause overlay and save/options screens for Costa Viva.

const Settings := preload("res://scripts/game_settings.gd")
const Hero := preload("res://scripts/hero_model.gd")
const Save := preload("res://scripts/save_game.gd")
const GREEN := Color("7ed957")
const WHITE := Color("f2f2ec")
const GREY := Color("9a9d98")

var main: Node
var screen := "home"
var is_playing := false
var has_session := false
var slot := 0
var data := Save.new_data()

var _layer := Control.new()
var _title := Label.new()
var _heading := Label.new()
var _notice := Label.new()
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _fade := ColorRect.new()
var _pause_button: Button
var _font := FontVariation.new()
var _waiting_key := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font.base_font = ThemeDB.fallback_font
	_font.variation_embolden = 0.9
	# Narrow, slanted lettering.
	_font.variation_transform = Transform2D(Vector2(0.86, 0), Vector2(0.16, 1), Vector2.ZERO)

	_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_layer)
	# Dark left band over the live city.
	var band := TextureRect.new()
	var fill := GradientTexture2D.new()
	fill.gradient = Gradient.new()
	fill.gradient.set_color(0, Color(0, 0, 0, 0.94))
	fill.gradient.add_point(0.45, Color(0, 0, 0, 0.8))
	fill.gradient.set_color(2, Color(0, 0, 0, 0.05))
	band.texture = fill
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(band)

	var column := VBoxContainer.new()
	column.anchor_bottom = 1.0
	column.offset_left = 80
	column.offset_top = 28
	column.offset_right = 700
	column.offset_bottom = -24
	column.add_theme_constant_override("separation", 6)
	_layer.add_child(column)
	_style_label(_title, 76, WHITE)
	_title.text = "COSTA VIVA"
	_title.add_theme_color_override("font_outline_color", Color("1d5c2e"))
	_title.add_theme_constant_override("outline_size", 14)
	column.add_child(_title)
	_style_label(_heading, 24, GREEN)
	column.add_child(_heading)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	_scroll.add_child(_list)
	_style_label(_notice, 18, Color("ffb454"))
	column.add_child(_notice)

	_pause_button = _button("PAUSAR", pause)
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_button.add_theme_color_override("font_color", WHITE)
	_pause_button.anchor_left = 1.0
	_pause_button.anchor_right = 1.0
	_pause_button.offset_left = -170
	_pause_button.offset_right = -24
	_pause_button.offset_top = 22
	_pause_button.offset_bottom = 76
	add_child(_pause_button)

	_fade.color = Color.BLACK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.modulate.a = 0.0
	add_child(_fade)

	_set_playing(false)
	show_screen("home")


func show_screen(next: String) -> void:
	screen = next
	_waiting_key = ""
	_notice.text = ""
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_heading.text = ""
	_scroll.scroll_vertical = 0
	_pause_button.text = Settings.t("PAUSAR")
	match next:
		"home": _build_home()
		"load", "new": _build_slots()
		"options": _build_options()
		"character": _build_character()
		"stats": _build_stats()
		"credits": _build_credits()
	if next != "home":
		_item("VOLTAR", back)
	_focus_first()


func back() -> void:
	main.audio.play("back")
	if screen == "home":
		if has_session:
			resume()
		return
	show_screen({"confirm": "new", "character": "options"}.get(screen, "home"))


## Continues the current session, or the latest save, or starts a new game.
func start() -> void:
	if has_session:
		resume()
	elif Save.latest() >= 0:
		load_slot(Save.latest())
	else:
		new_game(_first_free_slot())


func new_game(target_slot: int) -> void:
	slot = target_slot
	_begin(Save.new_data())
	save()


func load_slot(target_slot: int) -> void:
	var loaded := Save.read(target_slot)
	if loaded.is_empty():
		return
	slot = target_slot
	_begin(loaded)


func resume() -> void:
	_set_playing(true)


func pause() -> void:
	_set_playing(false)
	var saved := save()
	show_screen("home")
	if not saved:
		_notice.text = Settings.t("Não foi possível salvar.")


func save() -> bool:
	if not has_session:
		return true
	main.capture(data)
	return Save.write(slot, data)


func _begin(new_data: Dictionary) -> void:
	data = new_data
	has_session = true
	main.restore(data)
	_set_playing(true)
	_fade.modulate.a = 1.0
	create_tween().tween_property(_fade, "modulate:a", 0.0, 0.8)
	main.camera_rig.play_intro(data.yaw)


func _set_playing(playing: bool) -> void:
	is_playing = playing
	_layer.visible = not playing
	_pause_button.visible = playing
	main.set_playing(playing)


func _build_home() -> void:
	_item("CONTINUAR" if has_session else "INICIAR JOGO", start)
	_item("CARREGAR JOGO", show_screen.bind("load"))
	_item("NOVO JOGO", show_screen.bind("new"))
	_item("OPÇÕES", show_screen.bind("options"))
	_item("ESTATÍSTICAS", show_screen.bind("stats"))
	_item("CRÉDITOS", show_screen.bind("credits"))
	# iOS and browsers do not allow an app to close itself.
	if not OS.has_feature("ios") and not OS.has_feature("web"):
		_item("SAIR", quit)


func quit() -> void:
	save()
	get_tree().quit()


func _build_slots() -> void:
	var creating := screen == "new"
	_heading.text = Settings.t("ESCOLHA ONDE SALVAR" if creating else "CARREGAR JOGO")
	for i in Save.SLOTS:
		var saved := Save.read(i)
		var caption := "%d.  " % (i + 1)
		if not saved.is_empty():
			var bias: int = Time.get_time_zone_from_system().bias * 60
			var date := Time.get_datetime_dict_from_unix_time(int(saved.saved_at) + bias)
			caption += "%s %d   %s   %02d/%02d/%d %02d:%02d" % [Settings.t("Partida"), i + 1,
				_duration(saved.play_time), date.day, date.month, date.year, date.hour, date.minute]
		else:
			caption += Settings.t("Arquivo danificado" if Save.exists(i) else "Vazio")
		var action := load_slot.bind(i)
		if creating:
			action = _confirm_overwrite.bind(i) if Save.exists(i) else new_game.bind(i)
		var button := _item(caption, action, 26)
		button.disabled = not creating and saved.is_empty()


func _confirm_overwrite(target_slot: int) -> void:
	show_screen("confirm")
	_heading.text = Settings.t("APAGAR E COMEÇAR DE NOVO?") + "  (%d)" % (target_slot + 1)
	_item("SIM, APAGAR", new_game.bind(target_slot))
	_list.move_child(_list.get_child(-1), 0)
	# Focus stays on "back", so a double press cannot erase a save.
	(_list.get_child(-1) as Button).grab_focus()


func _build_options() -> void:
	_heading.text = Settings.t("OPÇÕES")
	var levels := ["Baixo", "Médio", "Alto"]
	_option(Settings.t("PERSONAGEM"), show_screen.bind("character"))
	_choice("Gráficos", "quality", levels)
	_choice("Resolução", "resolution", ["60%", "75%", "100%"])
	_choice("Texturas", "textures", levels)
	_choice("Distância de visão", "distance", levels)
	_step("Volume dos efeitos", "sfx", 0.0, 1.0, 0.2)
	_step("Volume da música", "music", 0.0, 1.0, 0.25)
	_step("Sensibilidade da câmera", "sensitivity", 0.5, 2.0, 0.25)
	_option("%s: %s" % [Settings.t("Idioma"), "English" if Settings.values.language == "en" else "Português"],
		func(): _change("language", "pt" if Settings.values.language == "en" else "en"))
	var label := Label.new()
	_style_label(label, 22, GREEN)
	label.text = Settings.t("CONTROLES")
	_list.add_child(label)
	for action in Settings.ACTIONS:
		_option("%s: %s" % [Settings.t(Settings.ACTIONS[action][1]),
			OS.get_keycode_string(Settings.keys[action])], _wait_for_key.bind(action))
	var help := Label.new()
	_style_label(help, 16, GREY)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.text = Settings.t("Controle: analógicos movem e olham, A pula, B soca, X ou RB correm, Start pausa.")
	_list.add_child(help)


func _choice(caption: String, key: String, names: Array) -> void:
	var current: int = Settings.values[key]
	_option("%s: %s" % [Settings.t(caption), Settings.t(names[current])],
		func(): _change(key, (current + 1) % names.size()))


## Each press raises the value and wraps to the minimum.
func _step(caption: String, key: String, low: float, high: float, step: float) -> void:
	var current: float = Settings.values[key]
	_option("%s: %d%%" % [Settings.t(caption), roundi(current * 100.0)], func():
		_change(key, low if current >= high - 0.001 else minf(current + step, high)))


func _option(caption: String, action: Callable) -> void:
	_item(caption, action, 24)


func _change(key: String, value: Variant) -> void:
	var index := _focused_index()
	Settings.values[key] = value
	Settings.save_settings()
	main.apply_settings()
	show_screen("options")
	_focus_index(index)


func _wait_for_key(action: String) -> void:
	_waiting_key = action
	_notice.text = Settings.t("Pressione uma tecla") + " (Esc)"


func _build_character() -> void:
	_heading.text = Settings.t("PERSONAGEM")
	var id: String = Settings.values.character
	var caption: String = Settings.t("Padrão") if id == "" else (Settings.t("Clássico") if id == "classic" else id)
	_option("%s: %s" % [Settings.t("Modelo"), caption], _next_character)
	_option("%s: %s" % [Settings.t("Virar de costas"),
		Settings.t("Sim" if Settings.values.character_turned else "Não")],
		func(): _set_character(id, not Settings.values.character_turned))
	_option("IMPORTAR GLB / GLTF", _pick_model)


func _next_character() -> void:
	var list := Hero.choices()
	_set_character(list[(list.find(Settings.values.character) + 1) % list.size()], false)


func _set_character(id: String, turned: bool) -> void:
	var index := _focused_index()
	main.player.set_model(id, turned)
	# A broken file falls back to the default hero; keep the next one reachable.
	Settings.values.character = id
	Settings.values.character_turned = turned
	Settings.save_settings()
	main.set_playing(is_playing)
	show_screen("character")
	_focus_index(index)


func _pick_model() -> void:
	var dialog := FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.use_native_dialog = true
	# Android's picker greys out .glb when filtered by extension; the content is checked anyway.
	if not OS.has_feature("android"):
		dialog.filters = PackedStringArray(["*.glb, *.gltf ; 3D"])
	dialog.file_selected.connect(func(path: String):
		import_model(path)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered_ratio(0.8)


func import_model(path: String) -> void:
	var id := Hero.import_file(path)
	if id != "":
		_set_character(id, false)
	_notice.text = Settings.t("Modelo importado." if id != "" else "Modelo não suportado.")


func _build_stats() -> void:
	_heading.text = Settings.t("ESTATÍSTICAS")
	var stats := data
	if has_session:
		main.capture(data)
	else:
		stats = Save.read(Save.latest()) if Save.latest() >= 0 else {}
	if stats.is_empty():
		_text(Settings.t("Nenhuma partida salva ainda."))
		return
	_text("%s: %s" % [Settings.t("Tempo de jogo"), _duration(stats.play_time)])
	_text("%s: %d m" % [Settings.t("Distância percorrida"), int(stats.distance)])
	_text("%s: %d" % [Settings.t("Pulos"), int(stats.jumps)])


func _build_credits() -> void:
	_heading.text = Settings.t("CRÉDITOS")
	_text("%s: wesley133ewu-cloud" % Settings.t("Projeto"))
	_text("%s: Godot Engine (godotengine.org/license)" % Settings.t("Motor"))
	_text("%s: Quaternius (quaternius.com), CC0" % Settings.t("Modelo"))
	_text("%s: Quaternius; Kay Lousberg; Kayque Rotondo; Gravy Assets, CC0" % Settings.t("Cidade"))


func _text(value: String) -> void:
	var label := Label.new()
	_style_label(label, 24, WHITE)
	label.text = value
	_list.add_child(label)


func _duration(seconds: float) -> String:
	var total := int(seconds)
	return "%dh %02dmin" % [total / 3600, total / 60 % 60]


func _first_free_slot() -> int:
	for i in Save.SLOTS:
		if not Save.exists(i):
			return i
	return 0


func _style_label(label: Label, font_size: int, color: Color) -> void:
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)


func _button(caption: String, action: Callable, font_size := 34) -> Button:
	var button := Button.new()
	button.text = caption
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", font_size)
	var plain := StyleBoxEmpty.new()
	plain.set_content_margin_all(4)
	plain.content_margin_left = 16
	var marked := StyleBoxFlat.new()
	marked.bg_color = Color(0.18, 0.55, 0.2, 0.35)
	marked.border_color = GREEN
	marked.border_width_left = 8
	marked.set_content_margin_all(4)
	marked.content_margin_left = 28
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, plain)
	button.add_theme_stylebox_override("focus", marked)
	button.add_theme_color_override("font_color", GREY)
	button.add_theme_color_override("font_disabled_color", Color("565955"))
	for state in ["font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, WHITE)
	button.pressed.connect(action)
	return button


func _item(caption: String, action: Callable, font_size := 34) -> Button:
	var button := _button(Settings.t(caption), func():
		if action != back:
			main.audio.play("confirm")
		action.call(), font_size)
	button.mouse_entered.connect(func():
		if not button.disabled:
			button.grab_focus())
	button.focus_entered.connect(func():
		# A touch or click already plays the confirm sound.
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and button.has_meta("armed"):
			main.audio.play("move"))
	_list.add_child(button)
	return button


func _buttons() -> Array:
	return _list.get_children().filter(func(c): return c is Button and not c.disabled)


func _focused_index() -> int:
	return _buttons().find(get_viewport().gui_get_focus_owner())


func _focus_index(index: int) -> void:
	var buttons := _buttons()
	if buttons.is_empty() or not _layer.visible:
		return
	for button in buttons:
		button.remove_meta("armed")
	buttons[clampi(index, 0, buttons.size() - 1)].grab_focus()
	for button in buttons:
		button.set_meta("armed", true)


func _focus_first() -> void:
	_focus_index(0)


func _input(event: InputEvent) -> void:
	if _waiting_key.is_empty() or not event is InputEventKey or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	var index := _focused_index()
	if event.physical_keycode != KEY_ESCAPE:
		Settings.rebind(_waiting_key, event.physical_keycode)
		main.audio.play("confirm")
	show_screen("options")
	_focus_index(index)


func _unhandled_input(event: InputEvent) -> void:
	if is_playing:
		if event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			pause()
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
	elif event.is_action_pressed("pause") and has_session:
		resume()


func _notification(what: int) -> void:
	if main == null or not is_node_ready():
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_playing:
			pause()
		elif screen == "home" and not has_session:
			quit()
		else:
			back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()
