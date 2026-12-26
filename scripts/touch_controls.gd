extends Control
## Multitouch: floating joystick (left half), camera drag (right half), run and jump buttons.
## Keyboard (WASD, Shift, Space) also works for testing on a computer.

const Settings := preload("res://scripts/game_settings.gd")
const STICK_RADIUS := 100.0
const BUTTON_RADIUS := 62.0

var _stick_finger := -1
var _look_finger := -1
var _stick_origin := Vector2.ZERO
var _stick := Vector2.ZERO
var _look := Vector2.ZERO
var _run := false
var _jump := false
var _punch := false
var driving := false
var _use := false
var _shop := false
var _can_shop := false
var _can_use := false
var _holds := {} # finger -> driving button held by it
var _action := false
var _horn := false
var _action_label := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func get_move() -> Vector2:
	var pressed := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return (_stick + pressed).limit_length(1.0)


func is_running() -> bool:
	return _run or Input.is_action_pressed("run")


func consume_jump() -> bool:
	var jump := _jump or Input.is_action_pressed("jump")
	_jump = false
	return jump


func consume_punch() -> bool:
	var punch := _punch or Input.is_action_just_pressed("punch")
	_punch = false
	return punch


## x steers (right is positive), y is the throttle (negative brakes and reverses).
func get_drive() -> Vector2:
	var pressed := get_move()
	var held := _holds.values()
	var steer := float("right" in held) - float("left" in held)
	var throttle := float("gas" in held) - float("brake" in held)
	return Vector2(clampf(steer + pressed.x, -1.0, 1.0), clampf(throttle - pressed.y, -1.0, 1.0))


func consume_use() -> bool:
	var use := _use or Input.is_action_just_pressed("interact")
	_use = false
	return use


## Shows the enter/leave button while there is a car to use.
func show_use(shown: bool) -> void:
	if shown != _can_use:
		_can_use = shown
		queue_redraw()


func consume_shop() -> bool:
	var shop := _shop or (_can_shop and Input.is_action_just_pressed("punch"))
	_shop = false
	return shop


func show_shop(shown: bool) -> void:
	if shown != _can_shop:
		_can_shop = shown
		queue_redraw()


## The context button: talk, pick up, start a mission, buy.
func show_action(label: String) -> void:
	if label != _action_label:
		_action_label = label
		_action = false
		queue_redraw()


func consume_action() -> bool:
	var action := _action or Input.is_action_just_pressed("talk")
	_action = false
	return action


func consume_horn() -> bool:
	var horn := _horn or Input.is_action_just_pressed("horn")
	_horn = false
	return horn


## Held down to guard; jumping while guarding rolls away.
func is_blocking() -> bool:
	return "block" in _holds.values() or Input.is_action_pressed("block")


## On foot it is the guard button, at the wheel the horn.
func _horn_center() -> Vector2:
	return Vector2(size.x - 310, size.y - 280)


func _action_center() -> Vector2:
	return Vector2(size.x - 250, size.y * 0.4)


func _shop_center() -> Vector2:
	return Vector2(size.x - 90, size.y * 0.4 + 140)


func set_driving(value: bool) -> void:
	driving = value
	_holds.clear()
	_release(_stick_finger)
	_run = false
	queue_redraw()


func _use_center() -> Vector2:
	return Vector2(size.x - 90, size.y * 0.4)


func _drive_buttons() -> Dictionary:
	return {"left": Vector2(130, size.y - 140), "right": Vector2(310, size.y - 140),
		"gas": Vector2(size.x - 130, size.y - 170), "brake": Vector2(size.x - 310, size.y - 110)}


func set_active(active: bool) -> void:
	visible = active
	_holds.clear()
	_use = false
	_action = false
	_horn = false
	_release(_stick_finger)
	_release(_look_finger)
	_jump = false
	_punch = false


func consume_look() -> Vector2:
	var look := _look
	_look = Vector2.ZERO
	return look


func _jump_center() -> Vector2:
	return size - Vector2(150, 150)


func _run_center() -> Vector2:
	return size - Vector2(310, 100)


func _input(event: InputEvent) -> void:
	# Hidden behind the menu: taps there must not move the player.
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		if event.index == _stick_finger:
			_stick = ((event.position - _stick_origin) / STICK_RADIUS).limit_length(1.0)
			queue_redraw()
		elif event.index == _look_finger:
			_look += event.relative


func _punch_center() -> Vector2:
	return size - Vector2(150, 310)


func _press(finger: int, at: Vector2) -> void:
	if _action_label != "" and at.distance_to(_action_center()) <= BUTTON_RADIUS:
		_action = true
	elif _can_use and at.distance_to(_use_center()) <= BUTTON_RADIUS:
		_use = true
	elif _can_shop and at.distance_to(_shop_center()) <= BUTTON_RADIUS:
		_shop = true
	elif driving and at.distance_to(_horn_center()) <= BUTTON_RADIUS:
		_horn = true
	elif driving:
		var buttons := _drive_buttons()
		for name in buttons:
			if at.distance_to(buttons[name]) <= BUTTON_RADIUS * 1.35:
				_holds[finger] = name
		if not _holds.has(finger) and _look_finger == -1:
			_look_finger = finger
	elif at.distance_to(_horn_center()) <= BUTTON_RADIUS:
		_holds[finger] = "block"
	elif at.distance_to(_jump_center()) <= BUTTON_RADIUS:
		_jump = true
	elif at.distance_to(_punch_center()) <= BUTTON_RADIUS:
		_punch = true
	elif at.distance_to(_run_center()) <= BUTTON_RADIUS:
		_run = not _run
	elif at.x < size.x * 0.5 and _stick_finger == -1:
		_stick_finger = finger
		_stick_origin = at
	elif _look_finger == -1:
		_look_finger = finger
	queue_redraw()


func _release(finger: int) -> void:
	_holds.erase(finger)
	if finger == _stick_finger:
		_stick_finger = -1
		_stick = Vector2.ZERO
	elif finger == _look_finger:
		_look_finger = -1
	queue_redraw()


func _notification(what: int) -> void:
	# A call or app switch can swallow the finger release.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release(_stick_finger)
		_release(_look_finger)
		_holds.clear()


func _draw() -> void:
	if _action_label != "":
		_draw_button(_action_center(), Settings.t(_action_label), true)
	if _can_use:
		_draw_button(_use_center(), Settings.t("SAIR" if driving else "ENTRAR"), true)
	if _can_shop:
		_draw_button(_shop_center(), "TUNING", true)
	if driving:
		_draw_button(_horn_center(), Settings.t("BUZINA"), false)
		var labels := {"left": "<", "right": ">", "gas": "ACELERAR", "brake": "FREIO/RÉ"}
		var buttons := _drive_buttons()
		for name in buttons:
			_draw_button(buttons[name], Settings.t(labels[name]), name in _holds.values())
		return
	var origin := _stick_origin if _stick_finger != -1 else Vector2(180, size.y - 180)
	draw_circle(origin, STICK_RADIUS, Color(0, 0, 0, 0.25))
	draw_arc(origin, STICK_RADIUS, 0, TAU, 64, Color(1, 1, 1, 0.5), 2.0, true)
	draw_circle(origin + _stick * STICK_RADIUS, 40, Color(1, 1, 1, 0.65))
	_draw_button(_jump_center(), Settings.t("PULAR"), false)
	_draw_button(_punch_center(), Settings.t("SOCO"), false)
	_draw_button(_run_center(), Settings.t("CORRER"), _run)
	_draw_button(_horn_center(), Settings.t("DEFESA"), "block" in _holds.values())


func _draw_button(center: Vector2, label: String, active: bool) -> void:
	draw_circle(center, BUTTON_RADIUS, Color(1.0, 0.55, 0.2, 0.75) if active else Color(0, 0, 0, 0.35))
	draw_arc(center, BUTTON_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.6), 2.0, true)
	draw_string(ThemeDB.fallback_font, center + Vector2(-BUTTON_RADIUS, 7), label,
		HORIZONTAL_ALIGNMENT_CENTER, BUTTON_RADIUS * 2.0, 20, Color.WHITE)
