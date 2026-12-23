extends Node
## Opening sequence: camera flights over the real city, the Coastline logo, then the menu.

signal finished

const Settings := preload("res://scripts/game_settings.gd")
const Art := preload("res://scripts/theme.gd")

## Tests turn it off.
static var enabled := true

# [seconds, camera from, camera to, look at from, look at to]
const SHOTS := [
	# The beach, pier and skyline at sunset.
	[6.0, Vector3(-390, 40, 560), Vector3(-260, 24, 520), Vector3(-200, 16, 420), Vector3(-40, 30, 260)],
	# A busy avenue near where the game starts.
	[5.0, Vector3(3, 9, 235), Vector3(3, 6, 150), Vector3(0, 3, 160), Vector3(0, 3, 80)],
	# Between the towers.
	[5.0, Vector3(-70, 42, 60), Vector3(70, 34, -40), Vector3(20, 20, -40), Vector3(150, 24, -160)],
	# Residential streets.
	[5.0, Vector3(-200, 26, 260), Vector3(-90, 18, 230), Vector3(-90, 3, 190), Vector3(20, 3, 160)],
	# Pull back over the whole coast to the mountains.
	[6.0, Vector3(-60, 60, 400), Vector3(-60, 120, 500), Vector3(0, 20, 0), Vector3(0, 30, -200)],
]
const CARD_AT := 4.0 # Seconds into the last shot when the screen darkens for the logo.

var main: Node
var time := 0.0
var card := 0.0 # Seconds the title card has been up.
var _camera := Camera3D.new()
var _screen := Control.new()
var _ambience := AudioStreamPlayer.new()
var _music := AudioStreamPlayer.new()
var _hit := AudioStreamPlayer.new()
var _skip: Button
var _leaving := false


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.draw.connect(_draw_screen)
	layer.add_child(_screen)
	_skip = Button.new()
	_skip.text = Settings.t("PULAR INTRODUÇÃO")
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.flat = true
	_skip.add_theme_font_override("font", Art.body_font())
	_skip.add_theme_font_size_override("font_size", 22)
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip.offset_right = -24
	_skip.offset_bottom = -12
	_skip.pressed.connect(finish)
	_screen.add_child(_skip)
	_camera.far = 1500.0
	_camera.fov = 60.0
	add_child(_camera)
	_camera.current = true
	_ambience.bus = "SFX"
	_ambience.stream = main.audio.coast_loop()
	_music.bus = "Music"
	_music.stream = main.audio.theme()
	_hit.bus = "SFX"
	_hit.stream = main.audio.impact()
	for player in [_ambience, _music, _hit]:
		add_child(player)
	_ambience.play()
	_music.volume_db = -30.0
	_music.play()
	create_tween().tween_property(_music, "volume_db", 0.0, 5.0)
	_place_camera()


static func length() -> float:
	var total := 0.0
	for shot in SHOTS:
		total += shot[0]
	return total


func _place_camera() -> void:
	var left := time
	for i in SHOTS.size():
		var shot: Array = SHOTS[i]
		if left < shot[0] or i == SHOTS.size() - 1:
			var t := smoothstep(0.0, 1.0, clampf(left / shot[0], 0.0, 1.0))
			_camera.position = (shot[1] as Vector3).lerp(shot[2], t)
			_camera.look_at((shot[3] as Vector3).lerp(shot[4], t))
			return
		left -= shot[0]


func _process(delta: float) -> void:
	time += minf(delta, 0.1) # A slow first frame must not eat a whole shot.
	if card == 0.0:
		_place_camera()
	if time >= length() - SHOTS[-1][0] + CARD_AT:
		if card == 0.0:
			_hit.play()
			_skip.visible = false
		card += minf(delta, 0.1)
	_screen.queue_redraw()


## How black the picture is: fade from black, a short dip at each cut, then the title card.
func _darkness() -> float:
	if card > 0.0:
		return minf(card / 1.2, 0.82)
	var dark := 1.0 - clampf((time - 0.6) / 2.4, 0.0, 1.0)
	var edge := 0.0
	for i in SHOTS.size() - 1:
		edge += SHOTS[i][0]
		dark = maxf(dark, 1.0 - clampf(absf(time - edge) / 0.45, 0.0, 1.0))
	return dark


func _draw_screen() -> void:
	var size := _screen.size
	# Warm sunset grade over the whole flight.
	_screen.draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.42, 0.12, 0.17))
	_screen.draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.01, 0.03, _darkness()))
	# Cinema bars.
	for y in [0.0, size.y * 0.91]:
		_screen.draw_rect(Rect2(0, y, size.x, size.y * 0.09), Color.BLACK)
	if card > 0.4:
		var grow := 1.0 + 0.12 * maxf(0.0, 1.0 - (card - 0.4) * 3.0)
		Art.logo(_screen, Vector2(size.x / 2.0, size.y * 0.45), int(size.y * 0.25 * grow), clampf((card - 0.4) * 3.0, 0.0, 1.0))
	if card > 2.5:
		var font := Art.body_font()
		var text := Settings.t("PRESSIONE QUALQUER TECLA PARA CONTINUAR")
		var blink := 0.6 + 0.4 * sin(card * 4.0)
		_screen.draw_string(font, Vector2(0, size.y * 0.8), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, int(size.y * 0.035), Color(Art.CREAM, blink))


func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey or event is InputEventJoypadButton or event is InputEventScreenTouch
		or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo()
	if not pressed:
		return
	# During the flight only Esc and Start skip (touch has its own button); on the logo anything goes on.
	if card > 1.0 or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		finish()


func finish() -> void:
	if _leaving:
		return
	_leaving = true
	set_process(false)
	set_process_input(false)
	_skip.visible = false
	var tween := create_tween().set_parallel()
	for player in [_ambience, _music]:
		tween.tween_property(player, "volume_db", -40.0, 0.6)
	tween.tween_property(_screen, "modulate:a", 0.0, 0.6)
	finished.emit()
	tween.chain().tween_callback(queue_free)
