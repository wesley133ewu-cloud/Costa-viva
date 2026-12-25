extends Node
## Reusable in-world scene: letterbox, moving camera, two actors that talk, subtitles, music, skip.
## A shot is {who, line}, {pan: [from, to, look], line} or a chapter card {title, line}.
## Talking shots also take "close", "zoom", "walk" (the partner walks up) and "anim" (a gesture).

signal finished

const Art := preload("res://scripts/theme.gd")
const Settings := preload("res://scripts/game_settings.gd")
const HERO := "Rafa"

var main: Node
var shots: Array = []
var partner: Node3D
var partner_name := ""
var _index := -1
var _time := 0.0
var _length := 0.0
var _camera := Camera3D.new()
var _screen := Control.new()
var _done := false
var _mark := Vector3.ZERO # Where the partner ends up after walking in.


func _ready() -> void:
	main.set_playing(false)
	main.menu.visible = false
	main.menu.process_mode = Node.PROCESS_MODE_DISABLED
	main.camera_rig.orbiting = false
	main.player.model_animation_player.speed_scale = 1.0
	main.audio.scene_music(true)
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.draw.connect(_draw_screen)
	layer.add_child(_screen)
	_screen.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and _time > 0.3:
			_next())
	var skip := Button.new()
	skip.text = Settings.t("PULAR CENA")
	skip.flat = true
	skip.focus_mode = Control.FOCUS_NONE
	skip.add_theme_font_override("font", Art.body_font())
	skip.add_theme_font_size_override("font_size", 24)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skip.offset_right = -24
	skip.offset_top = 8
	skip.pressed.connect(finish)
	_screen.add_child(skip)
	_camera.far = 900.0
	add_child(_camera)
	_camera.current = true
	_stage()
	_next()


## The hero steps up to the other actor and both turn to face each other.
func _stage() -> void:
	if partner == null:
		return
	var hero: CharacterBody3D = main.player
	var away := hero.position - partner.position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.BACK
	hero.position = partner.position + away * 1.8 + Vector3(0, 0.05, 0)
	hero.model.rotation.y = atan2(-away.x, -away.z) + (PI if hero._turned else 0.0)
	partner.rotation.y = atan2(away.x, away.z)
	_mark = partner.position


func _talk(animation: AnimationPlayer, talking: bool) -> void:
	var clip := "Idle_Talking" if talking else "Idle"
	if animation.has_animation(clip):
		animation.play(clip, 0.2)


func _next() -> void:
	_index += 1
	if _index >= shots.size():
		finish()
		return
	_time = 0.0
	if partner:
		partner.position = _mark
	var shot: Dictionary = shots[_index]
	# Aerial shots need the far blocks drawn.
	if shot.has("pan"):
		main.city.stream_distance = maxf(main.city.stream_distance, 380.0)
		_camera.far = 900.0
	_length = maxf(3.0, String(shot.line).length() * 0.075)
	_talk(main.player.model_animation_player, shot.get("who") == HERO)
	if partner:
		_talk(_partner_animation(), shot.get("who") == partner_name)
	if shot.has("anim"):
		var actor: AnimationPlayer = _partner_animation() if partner and shot.get("who") == partner_name else main.player.model_animation_player
		if actor.has_animation(shot.anim):
			actor.play(shot.anim, 0.2)
	_frame()


func _partner_animation() -> AnimationPlayer:
	return partner.find_children("*", "AnimationPlayer", true, false)[0]


func _frame() -> void:
	var shot: Dictionary = shots[_index]
	_camera.fov = 75.0
	if shot.has("title"):
		return
	if shot.has("pan"):
		var pan: Array = shot.pan
		_camera.position = (pan[0] as Vector3).lerp(pan[1], smoothstep(0.0, _length, _time))
		_camera.look_at(pan[2])
		return
	var hero: Vector3 = main.player.position
	var other: Vector3 = partner.position if partner else hero + Vector3(0, 0, -1.8)
	var way := Vector3(other.x - hero.x, 0, other.z - hero.z).normalized()
	# Alone, the hero is filmed from the front.
	if partner == null:
		var yaw: float = main.player.model.rotation.y - (PI if main.player._turned else 0.0)
		way = Vector3(sin(yaw), 0, cos(yaw))
	if partner and shot.get("walk", false):
		var gone := clampf(_time / 2.0, 0.0, 1.0)
		partner.position = _mark + way * 3.5 * (1.0 - gone)
		var animation := _partner_animation()
		var clip := "Walk" if gone < 1.0 else "Idle"
		if animation.has_animation(clip) and animation.current_animation != clip and animation.current_animation != "Idle_Talking":
			animation.play(clip, 0.2)
		other = partner.position
	var side := way.cross(Vector3.UP)
	var look: Vector3
	var from: Vector3
	if partner and shot.get("who") == partner_name:
		look = other + Vector3(0, 1.5, 0)
		from = hero - way * 0.9 + side * 0.9 + Vector3(0, 1.75, 0)
	elif shot.get("who") == HERO:
		look = hero + Vector3(0, 1.5, 0)
		from = hero + way * (2.7 if partner else 2.2) + side * 0.9 + Vector3(0, 1.75, 0)
	else:
		look = (hero + other) / 2.0 + Vector3(0, 1.2, 0)
		from = look + side.rotated(Vector3.UP, _time * 0.08) * 4.5 + Vector3(0, 0.8, 0)
	# Every third line is a close-up, so long talks do not sit on one framing.
	if shot.has("who") and shot.get("close", _index % 3 == 2) and (shot.who == HERO or (partner and shot.who == partner_name)):
		var face := hero if shot.who == HERO else other
		look = face + Vector3(0, 1.62, 0)
		from = face + way * (1.5 if shot.who == HERO else -1.5) + side * 0.6 + Vector3(0, 1.68, 0)
		_camera.fov = 48.0
	if shot.get("zoom", false):
		_camera.fov = lerpf(75.0, 42.0, smoothstep(0.0, _length, _time))
	# A slow push in keeps the shot alive.
	from = from.lerp(look, 0.08 * smoothstep(0.0, _length, _time))
	var ray := PhysicsRayQueryParameters3D.create(look, from, 1)
	var hit: Dictionary = main.player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		from = (hit.position as Vector3).lerp(look, 0.12)
	_camera.position = from
	_camera.look_at(look)


func _process(delta: float) -> void:
	_time += minf(delta, 0.1)
	if _time >= _length:
		_next()
	if not _done:
		_frame()
		_screen.queue_redraw()


func _draw_screen() -> void:
	if _done or _index < 0 or _index >= shots.size():
		return
	var size := _screen.size
	var bar := size.y * 0.11
	_screen.draw_rect(Rect2(0, 0, size.x, bar), Color.BLACK)
	_screen.draw_rect(Rect2(0, size.y - bar * 1.7, size.x, bar * 1.7), Color.BLACK)
	var shot: Dictionary = shots[_index]
	var font := Art.body_font()
	if shot.has("title"):
		_screen.draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
		var fade := clampf(_time / 0.8, 0.0, 1.0)
		_screen.draw_string(font, Vector2(0, size.y * 0.46), shot.title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 54, Color(Art.ORANGE, fade))
		_screen.draw_string(font, Vector2(0, size.y * 0.58), shot.line, HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, Color(Art.CREAM, fade))
		return
	# Fade in at the start and on every change of place.
	if _index == 0 or shot.has("pan") or shots[_index - 1].has("title"):
		_screen.draw_rect(Rect2(0, bar, size.x, size.y - bar * 2.7), Color(0, 0, 0, 1.0 - clampf(_time / 0.5, 0.0, 1.0)))
	var at := Vector2(size.x * 0.08, size.y - bar * 1.7 + 30)
	if shot.has("who"):
		_screen.draw_string(font, at, String(shot.who).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x * 0.84, 22, Art.ORANGE)
	_screen.draw_multiline_string(font, at + Vector2(0, 30), shot.line, HORIZONTAL_ALIGNMENT_CENTER, size.x * 0.84, 24, 3, Art.CREAM)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finish()
	elif event.is_action_pressed("talk") or event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		_next()


func finish() -> void:
	if _done:
		return
	_done = true
	set_process(false)
	set_process_input(false)
	_talk(main.player.model_animation_player, false)
	if partner:
		partner.position = _mark
		_talk(_partner_animation(), false)
	main.audio.scene_music(false)
	main.apply_settings()
	main.menu.process_mode = Node.PROCESS_MODE_INHERIT
	main.menu.visible = true
	main.camera_rig.camera.current = true
	main.menu.resume()
	finished.emit()
	queue_free()
