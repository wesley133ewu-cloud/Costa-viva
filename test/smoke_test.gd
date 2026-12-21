extends SceneTree
## godot --headless --path . -s test/smoke_test.gd

var _failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(2)
	if not is_instance_valid(main.get("menu")):
		push_error("Main menu was not initialized")
		quit(1)
		return
	main.menu._start_game()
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

	print("FAILED: %d" % _failures if _failures else "ALL OK")
	quit(1 if _failures else 0)


func _frames(count: int) -> void:
	for n in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_failures += 1
