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

	var start: Vector3 = main.player.position
	main.controls._stick = Vector2(0, -1)
	# Reach the building row; the expanded 80 m blocks moved the curb to x=40.
	await _frames(700)
	_check(main.player.position.z < start.z - 3.0, "stick up walks forward")

	main.controls._stick = Vector2(-1, 0)
	await _frames(240)
	_check(main.player.position.x > 14.0 and main.player.position.x < 16.0,
		"building wall stops the player")

	main.controls._stick = Vector2(1, 0)
	await _frames(600)
	_check(main.player.position.x > 40.5, "player steps off the curb onto the road")

	main.controls._stick = Vector2(-1, 0)
	await _frames(150)
	_check(main.player.position.x < 40.0 and main.player.position.y > 0.08,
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
