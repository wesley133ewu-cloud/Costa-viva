extends Node
## A new game starts here: the camera flies to the airport, the plane lands and the protagonist walks in.

signal finished

const City := preload("res://scripts/city.gd")
const Art := preload("res://scripts/theme.gd")
const Settings := preload("res://scripts/game_settings.gd")

## Tests turn it off.
static var enabled := true

const GROUND := -City.EDGE / 2.0
# Seconds where each part ends.
const AERIAL := 7.0
const APPROACH := 14.0
const ROLL := 20.0
const TAXI := 26.0
const TERMINAL := 31.0
const WALK := 41.0
const END := 44.0
# Where the player takes over: inside the hall, facing the street door.
const START := City.TERMINAL + Vector3(6, 0.2, 0)

var main: Node
var time := 0.0
var _camera := Camera3D.new()
var _screen := Control.new()
var _engine := AudioStreamPlayer.new()
var _room := AudioStreamPlayer.new()
var _bag: MeshInstance3D
var _done := false


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.draw.connect(_draw_screen)
	layer.add_child(_screen)
	var skip := Button.new()
	skip.text = Settings.t("PULAR CENA")
	skip.flat = true
	skip.focus_mode = Control.FOCUS_NONE
	skip.add_theme_font_override("font", Art.body_font())
	skip.add_theme_font_size_override("font_size", 24)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	skip.offset_right = -24
	skip.offset_bottom = -10
	skip.pressed.connect(finish)
	_screen.add_child(skip)
	_camera.far = 1400.0
	add_child(_camera)
	_camera.current = true
	_engine.bus = "SFX"
	_engine.stream = main.audio.jet()
	_room.bus = "SFX"
	_room.stream = main.audio.terminal_loop()
	add_child(_engine)
	add_child(_room)
	_engine.volume_db = -40.0
	_engine.play()
	_bag = main.airport._box(main.player, Vector3(0.22, 0.46, 0.62), Vector3(0.38, 0.62, 0), Color("7a3b22"))
	main.player.position = City.TERMINAL + Vector3(29, 0.05, 0)
	main.player.model.visible = false
	_bag.visible = false
	_update()


func _process(delta: float) -> void:
	time += minf(delta, 0.1)
	_update()
	if time >= END:
		finish()


static func _ease(from: float, to: float) -> Callable:
	return func(t: float) -> float: return smoothstep(from, to, t)


func _update() -> void:
	_plane()
	_cameras()
	_walk()
	var indoors := time >= TAXI
	if indoors and not _room.playing:
		_room.play()
	_engine.volume_db = lerpf(-28.0, -6.0, smoothstep(AERIAL - 3.0, APPROACH, time)) - 30.0 * smoothstep(ROLL + 2.0, TERMINAL, time)
	_screen.queue_redraw()


## Comes down the glide path, rolls out on the runway and taxis to the gate.
func _plane() -> void:
	var plane: Node3D = main.airport.plane
	var touch := Vector3(City.RUNWAY_X, 0, GROUND + 150)
	var stop := Vector3(City.RUNWAY_X, 0, City.TERMINAL.z + 4)
	var gate := City.TERMINAL + Vector3(48, 0, 4)
	if time < APPROACH:
		var t := clampf((time - AERIAL + 2.0) / (APPROACH - AERIAL + 2.0), 0.0, 1.0)
		var left := 1.0 - t
		plane.position = touch + Vector3(0, 95.0 * pow(left, 1.4), 520.0 * left)
		plane.rotation = Vector3(lerpf(0.02, -0.09, smoothstep(0.75, 1.0, t)), PI, 0)
	elif time < ROLL:
		var t := (time - APPROACH) / (ROLL - APPROACH)
		# Fast at touchdown, slowing to a stop.
		plane.position = touch.lerp(stop, 1.0 - pow(1.0 - t, 2.0))
		plane.rotation = Vector3(-0.09 * maxf(0.0, 1.0 - t * 5.0), PI, 0)
	else:
		var t := smoothstep(ROLL, TAXI, time)
		plane.position = stop.lerp(gate, t)
		plane.rotation = Vector3(0, lerp_angle(PI, -PI / 2.0, clampf(t * 4.0, 0.0, 1.0)), 0)


func _look(from: Vector3, at: Vector3, fov := 62.0) -> void:
	_camera.position = from
	_camera.look_at(at)
	_camera.fov = fov


func _cameras() -> void:
	var plane: Vector3 = main.airport.plane.position
	var hall := City.TERMINAL
	if time < AERIAL:
		# From above the city towards the airport.
		var t := smoothstep(0.0, AERIAL, time)
		_look(Vector3(60, 190, 120).lerp(Vector3(City.EDGE - 30, 75, GROUND + 30), t),
			Vector3(150, 0, -40).lerp(Vector3(City.EDGE + 150, 5, GROUND - 60), t))
	elif time < APPROACH:
		_look(Vector3(City.RUNWAY_X - 55, 9, GROUND + 90), plane + Vector3(0, 3, 0), lerpf(30.0, 55.0, smoothstep(AERIAL, APPROACH, time)))
	elif time < ROLL:
		_look(plane + Vector3(-22, 4.5, -16), plane + Vector3(0, 2, 0))
	elif time < TAXI:
		_look(hall + Vector3(78, 22, 42), plane + Vector3(0, 3, 0))
	elif time < TERMINAL:
		var t := smoothstep(TAXI, TERMINAL, time)
		_look(hall + Vector3(-24, 4.6, 12).lerp(Vector3(4, 2.6, 6), t), hall + Vector3(10, 2.0, -6).lerp(Vector3(29, 1.8, 0), t))
	elif time < WALK:
		var here: Vector3 = main.player.position
		var t := smoothstep(TERMINAL, WALK, time)
		# Starts on the face, then swings round to show the whole figure.
		var offset := Vector3(-3.0, 1.55, 0.6).lerp(Vector3(-3.6, 1.5, 3.4), t)
		_look(here + offset, here + Vector3(0, lerpf(1.45, 1.05, t), 0), lerpf(38.0, 58.0, t))
	else:
		# Glide into the gameplay camera behind the player.
		var t := smoothstep(WALK, END, time)
		var rig: Node3D = main.camera_rig
		rig.yaw = PI / 2.0
		rig.pitch = -0.2
		var goal: Transform3D = main.camera_rig.camera.global_transform
		var here: Vector3 = main.player.position
		var from := Transform3D(Basis(), here + Vector3(-3.6, 1.5, 3.4)).looking_at(here + Vector3(0, 1.05, 0))
		_camera.global_transform = from.interpolate_with(goal, t)
		_camera.fov = lerpf(58.0, main.camera_rig.camera.fov, t)


func _walk() -> void:
	var player: CharacterBody3D = main.player
	if time < TERMINAL:
		return
	player.model.visible = true
	_bag.visible = true
	var door := City.TERMINAL + Vector3(29, 0.05, 0)
	var t := clampf((time - TERMINAL) / (WALK - TERMINAL - 3.0), 0.0, 1.0)
	player.position = door.lerp(Vector3(START.x, 0.05, START.z), t)
	var moving := t < 1.0
	player._play_character_animation("walk" if moving else "idle")
	# Stops and looks around before going on.
	var looking := 0.0 if moving else sin((time - (WALK - 3.0)) * 2.1) * 1.1
	player.model.rotation.y = -PI / 2.0 + looking + (PI if player._turned else 0.0)


func _draw_screen() -> void:
	var size := _screen.size
	# A short dip to black at each cut.
	var dark := 1.0 - clampf(time / 1.0, 0.0, 1.0)
	for cut in [AERIAL, ROLL, TAXI, TERMINAL]:
		dark = maxf(dark, 1.0 - clampf(absf(time - cut) / 0.4, 0.0, 1.0))
	_screen.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, dark))
	var bar := size.y * 0.09 * (1.0 - smoothstep(WALK + 1.0, END, time))
	_screen.draw_rect(Rect2(0, 0, size.x, bar), Color.BLACK)
	_screen.draw_rect(Rect2(0, size.y - bar, size.x, bar), Color.BLACK)
	var caption := ""
	if time > AERIAL + 1.0 and time < APPROACH:
		caption = "Torre Coastline: voo 207, pista livre para pouso."
	elif time > ROLL + 1.0 and time < TAXI:
		caption = "Torre Coastline: siga para o portão 2. Bem-vindos."
	if not caption.is_empty():
		var font := Art.body_font()
		var at := Vector2(0, size.y * 0.86)
		_screen.draw_string_outline(font, at, Settings.t(caption), HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, 7, Color.BLACK)
		_screen.draw_string(font, at, Settings.t(caption), HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Art.CREAM)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finish()


func finish() -> void:
	if _done:
		return
	_done = true
	set_process(false)
	set_process_input(false)
	_bag.queue_free()
	main.airport.park_plane()
	main.player.position = START
	main.player.velocity = Vector3.ZERO
	main.player.model.visible = true
	main.camera_rig.yaw = PI / 2.0
	main.camera_rig.pitch = -0.2
	finished.emit()
	queue_free()
