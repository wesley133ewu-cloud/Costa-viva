extends CanvasLayer
## The garage menu: every button changes the car in front of the camera.

const Settings := preload("res://scripts/game_settings.gd")
const CarModel := preload("res://scripts/car_model.gd")
const Art := preload("res://scripts/theme.gd")
const City := preload("res://scripts/city.gd")
const Hero := preload("res://scripts/hero_model.gd")

var main: Node
var open := false
var _panel := VBoxContainer.new()
var _buttons: Array[Button] = []


func _ready() -> void:
	layer = 5
	var scroll := ScrollContainer.new()
	scroll.anchor_left = 1.0
	scroll.anchor_right = 1.0
	scroll.anchor_bottom = 1.0
	scroll.offset_left = -440
	scroll.offset_right = -20
	scroll.offset_top = 16
	scroll.offset_bottom = -16
	add_child(scroll)
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_panel)
	var title := Label.new()
	title.text = "Oficina"
	title.add_theme_font_override("font", Art.title_font())
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", Art.CREAM)
	title.add_theme_color_override("font_outline_color", Art.INK)
	title.add_theme_constant_override("outline_size", 12)
	_panel.add_child(title)
	for option in CarModel.OPTIONS:
		_buttons.append(_button("", change.bind(option[0])))
	_button("SAIR DA OFICINA", close)
	visible = false
	_add_mechanics()
	# The roof shades the workshop; two lamps without shadows light it.
	for z in [-8.0, 8.0]:
		var lamp := OmniLight3D.new()
		lamp.position = City.GARAGE_CENTER + Vector3(4, 5.8, z)
		lamp.omni_range = 16.0
		lamp.light_energy = 1.6
		lamp.light_color = Color(1.0, 0.95, 0.85)
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 60.0
		add_child(lamp)


func _add_mechanics() -> void:
	var built := Hero.build("")
	var spots := [Vector3(8, 0, -8), Vector3(12, 0, 9)]
	for i in spots.size():
		var person: Node3D = built.node if i == 0 else built.node.duplicate()
		person.position = City.GARAGE_CENTER + spots[i] + Vector3(0, City.CURB, 0)
		person.rotation.y = -PI / 2.0
		add_child(person)
		var animation: AnimationPlayer = person.find_children("*", "AnimationPlayer", true, false)[0]
		animation.play(built.clips.idle)


func _button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = Settings.t(caption)
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_override("font", Art.body_font())
	button.add_theme_font_size_override("font_size", 24)
	button.pressed.connect(func():
		main.audio.play("confirm")
		action.call())
	_panel.add_child(button)
	return button


func _refresh() -> void:
	var tune: Dictionary = main.drive.car.get_meta("tune")
	for i in CarModel.OPTIONS.size():
		var option: Array = CarModel.OPTIONS[i]
		_buttons[i].text = "%s: %s" % [Settings.t(option[1]), Settings.t(option[2][CarModel.value(tune, option[0])])]


func open_shop() -> void:
	if main.drive.car == null:
		return
	open = true
	visible = true
	main.drive.speed = 0.0
	main.drive.active = false
	main.controls.set_active(false)
	main.hud.visible = false
	main.menu.show_buttons(false)
	main.camera_rig.showcase = true
	_refresh()
	_buttons[0].grab_focus()


func change(key: String) -> void:
	var tune: Dictionary = main.drive.car.get_meta("tune")
	for option in CarModel.OPTIONS:
		if option[0] == key:
			tune[key] = (CarModel.value(tune, key) + 1) % option[2].size()
	CarModel.apply(main.drive.car.get_child(0), tune)
	_refresh()


func close() -> void:
	if not open:
		return
	open = false
	visible = false
	main.camera_rig.showcase = false
	main.drive.active = true
	main.controls.set_active(true)
	main.hud.visible = true
	main.menu.show_buttons(true)
	main.menu.save()


func _unhandled_input(event: InputEvent) -> void:
	if open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		close()
