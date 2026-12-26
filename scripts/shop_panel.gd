extends CanvasLayer
## A side panel with one button per thing on offer, rebuilt after every press.

const Settings := preload("res://scripts/game_settings.gd")
const Art := preload("res://scripts/theme.gd")

var main: Node
var open := false
var rows: Array = [] # [caption, action] pairs on screen.
var _source: Callable
var _closed: Callable
var _title := Label.new()
var _note := Label.new()
var _list := VBoxContainer.new()
var _name := ""


func _ready() -> void:
	layer = 5
	var scroll := ScrollContainer.new()
	scroll.anchor_left = 1.0
	scroll.anchor_right = 1.0
	scroll.anchor_bottom = 1.0
	scroll.offset_left = -470
	scroll.offset_right = -20
	scroll.offset_top = 16
	scroll.offset_bottom = -16
	scroll.follow_focus = true
	add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_style(_title, Art.body_font(), 30, Art.CREAM)
	_style(_note, Art.body_font(), 22, Color("ffb454"))
	visible = false


func _style(label: Label, font: Font, font_size: int, color: Color) -> void:
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Art.INK)
	label.add_theme_constant_override("outline_size", 10)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(label)


## `source` returns the [caption, action] pairs; `closed` runs when the panel goes away.
func show_panel(title: String, source: Callable, closed := Callable()) -> void:
	open = true
	visible = true
	_name = title
	_source = source
	_closed = closed
	_note.text = ""
	main.controls.set_active(false)
	main.hud.visible = false
	main.menu.show_buttons(false)
	refresh()


func say(text: String) -> void:
	_note.text = text


func refresh() -> void:
	_title.text = "%s\nR$ %d" % [_name, int(main.menu.data.money)]
	for child in _list.get_children():
		if child is Button:
			_list.remove_child(child)
			child.queue_free()
	rows = _source.call()
	# Leaving comes first, so a long list never pushes it off a small screen.
	var first: Button
	for row in [["SAIR", close]] + rows:
		var button := Button.new()
		button.text = Settings.t(row[0])
		button.add_theme_font_override("font", Art.body_font())
		button.add_theme_font_size_override("font_size", 24)
		button.pressed.connect(press.bind(row[1]))
		_list.add_child(button)
		if first == null and row[1] != close:
			first = button
	if first:
		first.grab_focus()


func press(action: Callable) -> void:
	main.audio.play("confirm")
	action.call()
	if open:
		refresh()


func close() -> void:
	if not open:
		return
	open = false
	visible = false
	if _closed.is_valid():
		_closed.call()
	main.controls.set_active(true)
	main.hud.visible = true
	# Closing because the game paused must not put the buttons over the menu.
	main.menu.show_buttons(main.menu.is_playing)


func _unhandled_input(event: InputEvent) -> void:
	if open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		close()
