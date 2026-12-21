extends SceneTree
## godot --headless --path . -s test/smoke_test.gd

var _failures := 0


func _initialize() -> void:
	_run()


const Settings := preload("res://scripts/game_settings.gd")
const Save := preload("res://scripts/save_game.gd")


func _run() -> void:
	# Never touch a real player's files.
	Settings.path = "user://test_settings.cfg"
	Save.folder = "user://test_saves"
	DirAccess.remove_absolute(Settings.path)
	for slot in Save.SLOTS:
		DirAccess.remove_absolute(Save.slot_path(slot))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(2)
	if not is_instance_valid(main.get("menu")):
		push_error("Main menu was not initialized")
		quit(1)
		return
	main.menu.start()
	await _frames(60)
	_check(main.player.is_on_floor(), "player stands on the ground")

	# The spawn is on the east sidewalk; the building at (42.5, 42.5)
	# provides a stable collision target when moving east along z=40.
	main.controls._stick = Vector2(1, 0)
	await _frames(900)
	_check(main.player.position.x < 36.0 and main.player.position.x > 30.0,
		"building wall stops the player")

	# The sidewalk ends at x=10; moving west crosses the 12 cm curb.
	main.controls._stick = Vector2(-1, 0)
	await _frames(650)
	_check(main.player.position.x < 10.0 and main.player.is_on_floor(),
		"player steps off the curb onto the road")

	# Return east across the same curb and confirm the player reaches the sidewalk.
	main.controls._stick = Vector2(1, 0)
	await _frames(180)
	_check(main.player.position.x > 10.0 and main.player.is_on_floor(),
		"player climbs the curb")

	await _test_menu(main)
	print("FAILED: %d" % _failures if _failures else "ALL OK")
	quit(1 if _failures else 0)


func _test_menu(main: Node) -> void:
	var menu = main.menu
	_check(menu.data.distance > 20.0 and menu.data.play_time > 10.0, "statistics are counted")
	menu.pause()
	var saved := Save.read(0)
	_check(not saved.is_empty() and is_equal_approx(saved.x, main.player.position.x), "pause saves the position")
	for screen in ["load", "new", "options", "stats", "credits", "home"]:
		menu.show_screen(screen)
		_check(root.gui_get_focus_owner() != null, "screen %s has a focused button" % screen)
	await _layout()
	for pressed in [true, false]:
		var down := InputEventKey.new()
		down.keycode = KEY_DOWN
		down.physical_keycode = KEY_DOWN
		down.pressed = pressed
		root.push_input(down)
	await _layout()
	_check(menu._focused_index() == 1, "arrow down moves the selection")
	for pressed in [true, false]:
		var a := InputEventJoypadButton.new()
		a.button_index = JOY_BUTTON_A
		a.pressed = pressed
		root.push_input(a)
	await _layout()
	_check(menu.screen == "load", "gamepad A confirms")
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	b.pressed = true
	root.push_input(b)
	await _frames(2)
	_check(menu.screen == "home", "gamepad B goes back")
	menu.new_game(1)
	_check(main.player.position.is_equal_approx(Vector3(16.2, 0.2, 40.0)), "new game starts at the spawn")
	menu.pause()
	menu.load_slot(0)
	_check(is_equal_approx(main.player.position.x, saved.x), "load restores the position")
	FileAccess.open(Save.slot_path(2), FileAccess.WRITE).store_string("{broken")
	_check(Save.read(2).is_empty(), "damaged save is rejected")
	Settings.rebind("jump", KEY_W)
	_check(Settings.keys.move_forward == KEY_SPACE, "rebinding swaps keys")
	Settings.values.language = "en"
	Settings.save_settings()
	Settings.load_settings()
	_check(Settings.values.language == "en" and Settings.keys.jump == KEY_W, "options persist")
	Settings.values.distance = 0
	main.apply_settings()
	_check(main.city.stream_distance == 150.0, "view distance applies")


func _layout() -> void:
	for n in 3:
		await process_frame


func _frames(count: int) -> void:
	for n in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_failures += 1
