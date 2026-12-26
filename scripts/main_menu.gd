extends Control
## Main menu, pause overlay and save/options screens for Costa Viva.

const Settings := preload("res://scripts/game_settings.gd")
const Hero := preload("res://scripts/hero_model.gd")
const Save := preload("res://scripts/save_game.gd")
const Stats := preload("res://scripts/stats.gd")
const Art := preload("res://scripts/theme.gd")
const Backdrop := preload("res://scripts/backdrop.gd")
const MapView := preload("res://scripts/map_view.gd")
const GREEN := Art.ORANGE
const WHITE := Art.CREAM
const GREY := Art.GREY
# Screens reached from another screen than home.
const PARENTS := {"confirm": "new", "character": "options"}
# Settings tabs.
const TABS: Array[String] = ["Vídeo", "Áudio", "Controles"]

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
var _map_button: Button
var _font: Font
var _backdrop := Backdrop.new()
var _logo := Control.new()
var _tab := 0
var _shade := ColorRect.new()
var _waiting_key := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = Art.body_font()

	_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_layer)
	# The sunset poster before a game starts; the dimmed city while paused.
	_layer.add_child(_backdrop)
	_shade.color = Color(0.06, 0.02, 0.05, 0.62)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_shade)
	var column := VBoxContainer.new()
	column.anchor_left = 0.5
	column.anchor_right = 0.5
	column.anchor_bottom = 1.0
	column.offset_left = -430
	column.offset_top = 14
	column.offset_right = 430
	column.offset_bottom = -14
	column.add_theme_constant_override("separation", 6)
	_layer.add_child(column)
	_logo.custom_minimum_size.y = 170
	_logo.draw.connect(func(): Art.logo(_logo, Vector2(_logo.size.x / 2.0, _logo.size.y * 0.45), 120))
	column.add_child(_logo)
	_style_label(_title, 76, WHITE)
	_title.add_theme_font_override("font", Art.title_font())
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_outline_color", Art.INK)
	_title.add_theme_constant_override("outline_size", 16)
	column.add_child(_title)
	_style_label(_heading, 24, GREEN)
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_heading)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	_scroll.add_child(_list)
	_style_label(_notice, 18, Color("ffb454"))
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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

	_map_button = _button("MAPA", open_map, 34)
	_map_button.focus_mode = Control.FOCUS_NONE
	_map_button.anchor_left = 1.0
	_map_button.anchor_right = 1.0
	_map_button.offset_left = -330
	_map_button.offset_right = -184
	_map_button.offset_top = 22
	_map_button.offset_bottom = 76
	add_child(_map_button)

	_set_playing(false)
	show_screen("home")


func show_buttons(shown: bool) -> void:
	_pause_button.visible = shown
	_map_button.visible = shown


func open_map() -> void:
	_set_playing(false)
	show_screen("map")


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
	var titles := {"load": "Carregar Jogo", "new": "Novo Jogo", "confirm": "Novo Jogo", "options": "Configurações",
		"character": "Personagem", "stats": "Estatísticas", "credits": "Créditos", "map": "Mapa",
		"quit": "Sair do Jogo", "died": "Você morreu!"}
	if next == "home" and has_session:
		titles.home = "Pausa"
	_logo.visible = not titles.has(next)
	# The map needs the whole height.
	_title.add_theme_font_size_override("font_size", 46 if next == "map" else 76)
	_title.visible = titles.has(next)
	_title.text = Settings.t(titles.get(next, ""))
	_title.add_theme_color_override("font_color", Art.RED if next == "died" else Art.CREAM)
	_backdrop.visible = not has_session
	_backdrop.shade = 0.2
	_backdrop.queue_redraw()
	_shade.visible = has_session
	match next:
		"home": _build_home()
		"load", "new": _build_slots()
		"options": _build_options()
		"character": _build_character()
		"stats": _build_stats()
		"credits": _build_credits()
		"map": _build_map()
		"quit": _build_quit()
		"died": _build_died()
	if not next in ["home", "quit", "died"]:
		_item("VOLTAR", back)
	_focus_first()


func back() -> void:
	main.audio.play("back")
	if screen == "died":
		return
	if screen == "home":
		if has_session:
			resume()
		return
	show_screen(PARENTS.get(screen, "home"))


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
	if main.has_method("start_story"):
		main.start_story()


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
	if _map_button:
		_map_button.visible = playing
	main.set_playing(playing)


func _build_home() -> void:
	if has_session:
		_item("Continuar", resume)
		_item("Mapa", show_screen.bind("map"))
		_item("Configurações", show_screen.bind("options"))
		_item("Carregar Jogo", show_screen.bind("load"))
		_item("Estatísticas", show_screen.bind("stats"))
	else:
		_item("JOGAR", start)
		_item("CARREGAR JOGO", show_screen.bind("load"))
		_item("NOVO JOGO", show_screen.bind("new"))
		_item("CONFIGURAÇÕES", show_screen.bind("options"))
		_item("ESTATÍSTICAS", show_screen.bind("stats"))
		_item("CRÉDITOS", show_screen.bind("credits"))
	# iOS and browsers do not allow an app to close itself.
	if not OS.has_feature("ios") and not OS.has_feature("web"):
		_item("Sair do Jogo" if has_session else "SAIR", show_screen.bind("quit"))


func _build_quit() -> void:
	_heading.text = Settings.t("Tem certeza que deseja sair?")
	_item("SIM", quit)
	_item("NÃO", back)
	# A double press must not close the game.
	(_list.get_child(-1) as Button).grab_focus.call_deferred()


func _build_map() -> void:
	var view := MapView.new()
	view.main = main
	_list.add_child(view)
	_item("Cancelar destino", func():
		main.gps.cancel()
		view.queue_redraw())


func _build_died() -> void:
	_item("TENTAR NOVAMENTE", func():
		show_screen("home")
		resume())
	_item("MENU PRINCIPAL", func():
		save()
		has_session = false
		show_screen("home"))


## Shown by the game when the protagonist is knocked out.
func die() -> void:
	_set_playing(false)
	show_screen("died")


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
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in TABS.size():
		var tab := _button(Settings.t(TABS[i]), func():
			_tab = i
			show_screen("options"), 26)
		tab.custom_minimum_size.x = 190
		if i == _tab:
			tab.add_theme_color_override("font_color", Art.ORANGE)
		tabs.add_child(tab)
	_list.add_child(tabs)
	var levels := ["Baixo", "Médio", "Alto"]
	match _tab:
		0:
			_choice("Gráficos", "quality", levels)
			_choice("Resolução", "resolution", ["60%", "75%", "100%"])
			_choice("Texturas", "textures", levels)
			_choice("Distância de visão", "distance", levels)
			_option(Settings.t("PERSONAGEM"), show_screen.bind("character"))
			_option("%s: %s" % [Settings.t("Idioma"), "English" if Settings.values.language == "en" else "Português"],
				func(): _change("language", "pt" if Settings.values.language == "en" else "en"))
		1:
			_step("Volume dos efeitos", "sfx", 0.0, 1.0, 0.2)
			_step("Volume da música", "music", 0.0, 1.0, 0.25)
		2:
			_step("Sensibilidade da câmera", "sensitivity", 0.5, 2.0, 0.25)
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
	_text("%s: R$ %d" % [Settings.t("Dinheiro"), int(stats.money)])
	_text("%s: %d / %d" % [Settings.t("Missões concluídas"), stats.done.size(), main.missions.CAMPAIGN.size()])
	var jobs := 0
	for count in stats.jobs.values():
		jobs += int(count)
	_text("%s: %d" % [Settings.t("Trabalhos feitos"), jobs])
	for key in Stats.NAMES:
		_text("%s: %d / 100" % [Settings.t(Stats.NAMES[key]), int(Stats.level(stats, key))])


func _build_credits() -> void:
	_heading.text = Settings.t("CRÉDITOS")
	_text("%s: wesley133ewu-cloud" % Settings.t("Projeto"))
	_text("%s: Godot Engine (godotengine.org/license)" % Settings.t("Motor"))
	_text("%s: Quaternius (quaternius.com), CC0" % Settings.t("Modelo"))
	_text("%s: Quaternius; Kay Lousberg; Kayque Rotondo; Gravy Assets, CC0" % Settings.t("Cidade"))
	_text("CostaTitle: KaTeX Fraktur, SIL OFL 1.1")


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
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", font_size)
	var plain := StyleBoxFlat.new()
	plain.bg_color = Color(Art.INK, 0.78)
	plain.border_color = Color(Art.CREAM, 0.18)
	plain.set_border_width_all(2)
	plain.set_content_margin_all(5)
	plain.content_margin_left = 24
	plain.content_margin_right = 24
	var marked: StyleBoxFlat = plain.duplicate()
	marked.bg_color = Art.CREAM
	marked.border_color = Art.ORANGE
	for state in ["normal", "disabled"]:
		button.add_theme_stylebox_override(state, plain)
	for state in ["hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, marked)
	button.add_theme_color_override("font_color", WHITE)
	button.add_theme_color_override("font_disabled_color", Color("6d5f5c"))
	for state in ["font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Art.INK)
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
		elif event.is_action_pressed("map"):
			get_viewport().set_input_as_handled()
			open_map()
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
