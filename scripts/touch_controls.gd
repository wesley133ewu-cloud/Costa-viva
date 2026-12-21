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


func set_active(active: bool) -> void:
	visible = active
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
	if at.distance_to(_jump_center()) <= BUTTON_RADIUS:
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


func _draw() -> void:
	var origin := _stick_origin if _stick_finger != -1 else Vector2(180, size.y - 180)
	draw_circle(origin, STICK_RADIUS, Color(0, 0, 0, 0.25))
	draw_arc(origin, STICK_RADIUS, 0, TAU, 64, Color(1, 1, 1, 0.5), 2.0, true)
	draw_circle(origin + _stick * STICK_RADIUS, 40, Color(1, 1, 1, 0.65))
	_draw_button(_jump_center(), Settings.t("PULAR"), false)
	_draw_button(_punch_center(), Settings.t("SOCO"), false)
	_draw_button(_run_center(), Settings.t("CORRER"), _run)


func _draw_button(center: Vector2, label: String, active: bool) -> void:
	draw_circle(center, BUTTON_RADIUS, Color(1.0, 0.55, 0.2, 0.75) if active else Color(0, 0, 0, 0.35))
	draw_arc(center, BUTTON_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.6), 2.0, true)
	draw_string(ThemeDB.fallback_font, center + Vector2(-BUTTON_RADIUS, 7), label,
		HORIZONTAL_ALIGNMENT_CENTER, BUTTON_RADIUS * 2.0, 20, Color.WHITE)
