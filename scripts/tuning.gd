extends CanvasLayer
## The garage menu: every button changes the car in front of the camera.

const Settings := preload("res://scripts/game_settings.gd")
const CarModel := preload("res://scripts/car_model.gd")
const Art := preload("res://scripts/theme.gd")
const City := preload("res://scripts/city.gd")
const Hero := preload("res://scripts/hero_model.gd")
const Economy := preload("res://scripts/economy.gd")
# Per option; engine and handling multiply by the level.
const PRICES := {"paint": 100, "rims": 80, "wheels": 150, "height": 120, "neon": 200, "tint": 60,
	"bumper": 150, "spoiler": 180, "engine": 300, "handling": 200}

var main: Node
var open := false
var _panel := VBoxContainer.new()
var _buttons: Array[Button] = []
var before := {} # The paid-for parts when the garage was opened.
var _pay: Button
var _repair: Button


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
	_repair = _button("CONSERTAR", repair)
	_pay = _button("SAIR DA OFICINA", close)
	_button("DESCARTAR E SAIR", cancel)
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
		var price := price_of(option[0], CarModel.value(tune, option[0]))
		_buttons[i].text = "%s: %s%s" % [Settings.t(option[1]), Settings.t(option[2][CarModel.value(tune, option[0])]),
			"  (R$ %d)" % price if price > 0 and CarModel.value(tune, option[0]) != CarModel.value(before, option[0]) else ""]
	var total := cost()
	var short := total > int(main.menu.data.money)
	var fix := repair_price()
	_repair.visible = fix > 0
	_repair.disabled = fix > int(main.menu.data.money)
	_repair.text = "%s (R$ %d)" % [Settings.t("CONSERTAR"), fix]
	_pay.disabled = short
	if short:
		_pay.text = "%s (R$ %d)" % [Settings.t("SALDO INSUFICIENTE"), total]
	elif total > 0:
		_pay.text = "%s (R$ %d)" % [Settings.t("PAGAR E SAIR"), total]
	else:
		_pay.text = Settings.t("SAIR DA OFICINA")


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
	before = main.drive.car.get_meta("tune").duplicate()
	_refresh()
	_buttons[0].grab_focus()


static func price_of(key: String, level: int) -> int:
	if level == 0:
		return 0
	return PRICES[key] * (level if key in ["engine", "handling"] else 1)


## What the parts changed since the garage was opened cost together.
func cost() -> int:
	var tune: Dictionary = main.drive.car.get_meta("tune")
	var total := 0
	for option in CarModel.OPTIONS:
		var level := CarModel.value(tune, option[0])
		if level != CarModel.value(before, option[0]):
			total += price_of(option[0], level)
	return total


func change(key: String) -> void:
	var tune: Dictionary = main.drive.car.get_meta("tune")
	for option in CarModel.OPTIONS:
		if option[0] == key:
			tune[key] = (CarModel.value(tune, key) + 1) % option[2].size()
	CarModel.apply(main.drive.car.get_child(0), tune)
	_refresh()


func repair_price() -> int:
	return ceili(float(main.drive.car.get_meta("damage", 0.0))) * 5


## Paid on the spot, apart from the parts being tried.
func repair() -> void:
	if not Economy.spend(main.menu.data, repair_price()):
		return
	main.drive.hurt(main.drive.car, 0.0)
	_refresh()


## Pays for the changes and leaves. Does nothing when the money is short.
func close() -> void:
	if not open:
		return
	var total := cost()
	if not Economy.spend(main.menu.data, total):
		return
	_leave()
	if total > 0:
		if main.police.heat > 0:
			main.police.reset()
			main.missions._announce("Carro de cara nova: a polícia perdeu você.")
		main.missions.tuned()
	main.menu.save()


## Leaves with the car as it was.
func cancel() -> void:
	if not open:
		return
	var tune: Dictionary = main.drive.car.get_meta("tune")
	tune.clear()
	tune.merge(before)
	CarModel.apply(main.drive.car.get_child(0), tune)
	_leave()
	main.menu.save()


func _leave() -> void:
	open = false
	visible = false
	main.camera_rig.showcase = false
	main.drive.active = true
	main.controls.set_active(true)
	main.hud.visible = true
	main.menu.show_buttons(main.menu.is_playing)


func _unhandled_input(event: InputEvent) -> void:
	if open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		cancel()
