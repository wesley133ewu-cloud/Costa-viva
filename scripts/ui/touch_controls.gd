extends Control
## Multitouch: floating joystick (left half), camera drag (right half), run and jump buttons,
## settings button. Keyboard (WASD, Shift, Space) also works for testing on a computer.

signal menu_requested
signal action_pressed

const STICK_RADIUS := 105.0
const DEADZONE := 0.12
const BUTTON_RADIUS := 68.0

var enabled := true
var margin := 0.0  # extra side inset for notches
var driving := false:
	set(value):
		driving = value
		queue_redraw()
## Context button text, empty hides it.
var action := "":
	set(value):
		if value != action:
			action = value
			queue_redraw()
var _stick_finger := -1
var _look_finger := -1
var _jump_finger := -1
var _stick_origin := Vector2.ZERO
var _stick := Vector2.ZERO
var _look := Vector2.ZERO
var _run := false
var _jump := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	var safe := DisplayServer.get_display_safe_area()
	var window := DisplayServer.window_get_size()
	if OS.has_feature("mobile") and window.x > 0:
		margin = maxf(safe.position.x, window.x - safe.end.x) * get_viewport_rect().size.x / window.x


func get_move() -> Vector2:
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	# Dead zone, then rescale so small pushes give slow, precise walking.
	var amount := clampf((_stick.length() - DEADZONE) / (1.0 - DEADZONE), 0.0, 1.0)
	return (_stick.normalized() * amount + keys).limit_length(1.0)


func is_running() -> bool:
	return _run or Input.is_physical_key_pressed(KEY_SHIFT)


func consume_jump() -> bool:
	var jump := _jump or Input.is_physical_key_pressed(KEY_SPACE)
	_jump = false
	return jump


func is_braking() -> bool:
	return driving and _jump_finger != -1


func consume_look() -> Vector2:
	var look := _look
	_look = Vector2.ZERO
	return look


func release_all() -> void:
	_stick_finger = -1
	_look_finger = -1
	_jump_finger = -1
	_stick = Vector2.ZERO
	_look = Vector2.ZERO
	_jump = false
	queue_redraw()


func _jump_center() -> Vector2:
	return size - Vector2(160 + margin, 170)


func _run_center() -> Vector2:
	return size - Vector2(330 + margin, 110)


func _action_center() -> Vector2:
	return size - Vector2(170 + margin, 340)


func _menu_center() -> Vector2:
	return Vector2(size.x - 70 - margin, 64)


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E and action:
		action_pressed.emit()
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		if event.index == _stick_finger:
			var offset: Vector2 = event.position - _stick_origin
			# The base follows the thumb, so reversing direction is immediate.
			if offset.length() > STICK_RADIUS * 1.4:
				_stick_origin += offset - offset.limit_length(STICK_RADIUS * 1.4)
			_stick = (offset / STICK_RADIUS).limit_length(1.0)
			queue_redraw()
		elif event.index == _look_finger:
			_look += event.relative


func _press(finger: int, at: Vector2) -> void:
	if at.distance_to(_menu_center()) <= 48.0:
		release_all()
		menu_requested.emit()
	elif action and at.distance_to(_action_center()) <= BUTTON_RADIUS * 1.15:
		action_pressed.emit()
	elif at.distance_to(_jump_center()) <= BUTTON_RADIUS * 1.15:
		_jump = true
		_jump_finger = finger
	elif at.distance_to(_run_center()) <= BUTTON_RADIUS * 1.15:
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
	elif finger == _jump_finger:
		_jump_finger = -1
	queue_redraw()


func _notification(what: int) -> void:
	# A call or app switch can swallow the finger release.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_all()


func _draw() -> void:
	var origin := _stick_origin if _stick_finger != -1 else Vector2(210 + margin, size.y - 200)
	draw_circle(origin, STICK_RADIUS, Color(0, 0, 0, 0.22))
	draw_arc(origin, STICK_RADIUS, 0, TAU, 64, Color(1, 1, 1, 0.55), 2.5, true)
	draw_circle(origin + _stick * STICK_RADIUS, 44, Color(1, 1, 1, 0.7))
	_draw_button(_jump_center(), "FREIO" if driving else "PULAR", _jump_finger != -1)
	if not driving:
		_draw_button(_run_center(), "CORRER", _run)
	if action:
		_draw_button(_action_center(), action, false)
	draw_circle(_menu_center(), 34, Color(0, 0, 0, 0.4))
	for i in 3:
		var y := _menu_center().y - 10 + i * 10
		draw_line(Vector2(_menu_center().x - 15, y), Vector2(_menu_center().x + 15, y), Color.WHITE, 3.0)


func _draw_button(center: Vector2, label: String, active: bool) -> void:
	var radius := BUTTON_RADIUS * (0.92 if active else 1.0)
	draw_circle(center, radius, Color(1.0, 0.55, 0.2, 0.8) if active else Color(0, 0, 0, 0.35))
	draw_arc(center, radius, 0, TAU, 48, Color(1, 1, 1, 0.65), 2.5, true)
	draw_string(ThemeDB.fallback_font, center + Vector2(-radius, 7), label,
		HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 21, Color.WHITE)
