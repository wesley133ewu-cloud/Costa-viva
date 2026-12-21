extends Node
## Own loading screen: shows the splash art while the game and the city are built.

const GAME := "res://scenes/main.tscn"

var game: Node
var _layer := CanvasLayer.new()
var _bar := ProgressBar.new()


func _ready() -> void:
	_layer.layer = 10
	add_child(_layer)
	var art := TextureRect.new()
	art.texture = load("res://assets/textures/splash.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_layer.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.6, 0.3)
	fill.set_corner_radius_all(6)
	var back := fill.duplicate()
	back.bg_color = Color(0, 0, 0, 0.5)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", back)
	_bar.show_percentage = false
	art.add_child(_bar)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.offset_left = -260
	_bar.offset_right = 260
	_bar.offset_top = -70
	_bar.offset_bottom = -56
	_load(art)


func _load(art: Control) -> void:
	# Let the art reach the screen before any heavy work.
	await get_tree().process_frame
	await get_tree().process_frame
	ResourceLoader.load_threaded_request(GAME)
	var progress := []
	while ResourceLoader.load_threaded_get_status(GAME, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_bar.value = progress[0] * 30.0
		await get_tree().process_frame
	var scene: PackedScene = ResourceLoader.load_threaded_get(GAME)
	_bar.value = 40.0
	await get_tree().process_frame
	game = scene.instantiate()
	add_child(game)
	game.controls.enabled = false
	while not game.city.is_loaded:
		_bar.value = move_toward(_bar.value, 95.0, 2.0)
		await get_tree().process_frame
	_bar.value = 100.0
	await get_tree().create_timer(0.3).timeout
	var tween := create_tween()
	tween.tween_property(art, "modulate:a", 0.0, 0.5)
	await tween.finished
	game.controls.enabled = true
	_layer.queue_free()
