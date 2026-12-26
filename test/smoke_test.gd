extends SceneTree
## godot --headless --path . -s test/smoke_test.gd

var _failures := 0


func _initialize() -> void:
	_run()


const Settings := preload("res://scripts/game_settings.gd")
const Hero := preload("res://scripts/hero_model.gd")
const Save := preload("res://scripts/save_game.gd")
const Intro := preload("res://scripts/intro.gd")
const Drive := preload("res://scripts/drive.gd")
const Roads := preload("res://scripts/roads.gd")
const City := preload("res://scripts/city.gd")
const Countryside := preload("res://scripts/countryside.gd")
const Arrival := preload("res://scripts/arrival.gd")
const Economy := preload("res://scripts/economy.gd")
const Water := preload("res://scripts/water.gd")
const Police := preload("res://scripts/police.gd")
const Stats := preload("res://scripts/stats.gd")


func _run() -> void:
	Intro.enabled = false
	Arrival.enabled = false
	Police.enabled = false
	# Never touch a real player's files.
	Settings.path = "user://test_settings.cfg"
	Save.folder = "user://test_saves"
	DirAccess.remove_absolute(Settings.path)
	Hero.folder = "user://test_models"
	for old in Hero.choices().slice(2):
		DirAccess.remove_absolute(Hero.folder + "/" + old)
	for slot in Save.SLOTS:
		DirAccess.remove_absolute(Save.slot_path(slot))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	# The city builds after the loading screen is on display.
	for frame in 3000:
		if main.get("menu") != null:
			break
		await process_frame
	await _frames(2)
	if not is_instance_valid(main.get("menu")):
		push_error("Main menu was not initialized")
		quit(1)
		return
	main.menu.start()
	await _frames(60)
	_check(main.player.is_on_floor(), "player stands on the ground")

	# West of the spawn: a 12 cm curb, then the road.
	main.controls._stick = Vector2(-1, 0)
	await _frames(150)
	_check(main.player.position.x < 7.0 and main.player.is_on_floor(),
		"player steps off the curb onto the road")
	main.controls._stick = Vector2(1, 0)
	await _frames(220)
	_check(main.player.position.x > 7.0 and main.player.is_on_floor(), "player climbs the curb")

	# Walk into the back wall of a street house.
	var house: Dictionary = main.city.houses[0]
	var at: Transform3D = house.at
	var back: float = house.size.y / 2.0
	main.controls._stick = Vector2.ZERO
	main.camera_rig.yaw = 0.0
	main.player.position = at * Vector3(0, 0.4, -back - 1.5)
	main.controls._stick = Vector2(at.basis.z.x, at.basis.z.z)
	await _frames(150)
	_check((at.affine_inverse() * main.player.position).z < -back, "house wall stops the player")
	main.controls._stick = Vector2.ZERO
	main.player.position = Vector3(8.5, 0.2, 160)

	await _test_menu(main)
	await _test_character(main)
	await _test_hills_and_gangs(main)
	await _test_outskirts(main)
	await _test_lake(main)
	await _test_relief(main)
	await _test_centre(main)
	await _test_life(main)
	await _test_drive(main)
	await _test_intro(main)
	await _test_city_services(main)
	_test_winding()
	await _test_countryside(main)
	await _test_rural_drive(main)
	await _test_arrival(main)
	_test_economy(main)
	await _test_water(main)
	await _test_campaign(main)
	await _test_police(main)
	await _test_interiors(main)
	await _test_turf(main)
	await _test_damage(main)
	await _test_raid(main)
	var Hud := load("res://scripts/hud.gd")
	_check(Hud.clock(PI / 2.0) == "12:00" and Hud.clock(0.0) == "06:00", "HUD clock follows the sun")
	print("FAILED: %d" % _failures if _failures else "ALL OK")
	quit(1 if _failures else 0)


func _test_menu(main: Node) -> void:
	var menu = main.menu
	_check(menu.data.distance > 5.0 and menu.data.play_time > 8.0, "statistics are counted")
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
	_check(menu.screen == "map", "gamepad A confirms")
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	b.pressed = true
	root.push_input(b)
	await _frames(2)
	_check(menu.screen == "home", "gamepad B goes back")
	menu.new_game(1)
	_check(main.player.position.is_equal_approx(Vector3(8.5, 0.2, 160.0)), "new game starts at the spawn")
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


func _test_character(main: Node) -> void:
	var menu = main.menu
	var player = main.player
	for id in ["", "classic"]:
		var built := Hero.build(id)
		for kind in ["idle", "walk", "run", "jump", "punch"]:
			_check(built.get("clips", {}).has(kind), "model '%s' has %s" % [id, kind])
		built.node.free()
	menu.new_game(1)
	await _frames(60)
	main.controls._punch = true
	await _frames(5)
	_check(player.model_animation_player.current_animation == "Punch_Jab", "punch plays")
	await _frames(90)
	menu.pause()
	menu.import_model("res://assets/characters/player_gta.glb")
	_check(menu.main.player.model_id == "modelo_1.glb", "GLB is imported and used")
	menu.import_model("res://project.godot")
	_check(player.model_id == "modelo_1.glb" and Hero.choices().size() == 3, "invalid file is rejected")
	player.set_model("missing.glb", false)
	_check(player.model_id == "", "missing model falls back to the default")


func _test_hills_and_gangs(main: Node) -> void:
	var menu = main.menu
	var player = main.player
	var gangs = main.gangs
	menu.new_game(1)
	player.position = Vector3(40, 130, -650)
	await _frames(420)
	_check(player.is_on_floor() and player.position.y > 10.0, "player stands on the hill")
	for gang in 2:
		var member: Dictionary = gangs.members[gang * 4]
		player.position = member.body.position + Vector3(0, 0.3, -1.0)
		await _frames(60)
		_check(member.body.is_on_floor(), "gang %d stands on its turf" % gang)
		player.health = 100.0
		gangs.punch(member.body.position - Vector3(0, 0, 1), Vector3(0, 0, 1))
		_check(gangs.any_hostile(), "a punch angers gang %d" % gang)
		await _frames(150)
		_check(player.health < 100.0, "gang %d fights back" % gang)
		gangs.reset()
	var first: Dictionary = gangs.members[0]
	for i in 3:
		gangs.punch(first.body.position - Vector3(0, 0, 1), Vector3(0, 0, 1))
	_check(first.health == 0, "three punches knock a member out")
	menu.data.money = 250.0
	player.take_damage(200.0)
	_check(player.health == 100.0 and player.position.distance_to(City.HOSPITAL_DOOR) < 0.1
		and not gangs.any_hostile() and int(menu.data.money) == 150, "a knocked out player wakes at the hospital and pays")
	await _frames(2)
	_check(main.menu.screen == "died" and not main.menu.is_playing, "the knock-out screen shows")
	main.menu.show_screen("home")
	main.menu.resume()


func _test_outskirts(main: Node) -> void:
	main.menu.new_game(1)
	var player = main.player
	player.position = Vector3(190, 130, -599)
	player.velocity = Vector3.ZERO
	await _frames(300)
	_check(player.is_on_floor() and player.position.y > 60.0, "the peak is solid and tall")
	for place in [["park", Vector3(-450, 1, -200)], ["airport", Vector3(450, 1, -200)],
			["harbor", Vector3(420, 1, 20)], ["pier", Vector3(-150, 1, 480)]]:
		player.position = place[1]
		player.velocity = Vector3.ZERO
		await _frames(60)
		_check(player.is_on_floor() and player.position.y < 0.5, "player stands in the " + place[0])


func _test_lake(main: Node) -> void:
	var player = main.player
	main.menu.new_game(1)
	player.position = Vector3(-541, 0.5, 110)
	main.camera_rig.yaw = 0.0
	await _frames(60)
	main.controls._stick = Vector2(0, -1)
	await _frames(300)
	main.controls._stick = Vector2.ZERO
	_check(player.position.z > 82.0, "the lake shore stops the player")


func _test_relief(main: Node) -> void:
	main.menu.new_game(1)
	var player = main.player
	for center in main.city.CITY_HILLS:
		player.position = center + Vector3(12, 30, 0)
		player.velocity = Vector3.ZERO
		await _frames(150)
		_check(player.is_on_floor() and player.position.y > 18.0, "player stands on a city hill")
	player.position = Vector3(0, 16, main.city.highway_z(0.0))
	player.velocity = Vector3.ZERO
	await _frames(120)
	_check(player.is_on_floor() and player.position.y > 11.0, "player stands on the highway")
	# Walk up the west ramp from the ground.
	player.position = Vector3(-381, 1.0, main.city.highway_z(-381.0))
	player.velocity = Vector3.ZERO
	main.camera_rig.yaw = 0.0
	await _frames(40)
	var start: float = player.position.y
	main.controls._stick = Vector2(1, (main.city.highway_z(-350.0) - main.city.highway_z(-381.0)) / 31.0).normalized()
	await _frames(300)
	main.controls._stick = Vector2.ZERO
	_check(player.position.y > start + 1.0, "the ramp can be climbed")


func _test_centre(main: Node) -> void:
	var player = main.player
	var from: Vector2 = City.bend(Vector2(0, 90))
	player.position = Vector3(from.x, City.relief(0.0, 90.0) + 1.0, from.y)
	player.velocity = Vector3.ZERO
	main.camera_rig.yaw = 0.0
	await _frames(60)
	_check(player.is_on_floor(), "player stands on the central hill")
	var start: float = player.position.y
	main.controls._stick = Vector2(0, -1)
	# Follow the winding street: aim a few meters ahead along it.
	for i in 600:
		var here := Vector2(player.position.x, player.position.z)
		var ahead := City.bend(Vector2(0, City.unbend(here).y - 5.0)) - here
		main.camera_rig.yaw = atan2(-ahead.x, -ahead.y)
		await _frames(1)
	main.controls._stick = Vector2.ZERO
	await _frames(20)
	var under := City.unbend(Vector2(player.position.x, player.position.z))
	_check(player.position.y > start + 1.0 and absf(player.position.y - City.relief(under.x, under.y)) < 0.6, "the central street climbs the hill")


func _test_life(main: Node) -> void:
	var life = main.get_node("Life")
	main.player.position = Vector3(8.5, 0.2, 160)
	await _frames(120)
	var before: Array = life.cars.map(func(c): return c.node.position)
	var walker: Vector3 = life.people[0].node.position
	await _frames(60)
	var moving := 0
	for i in life.cars.size():
		moving += 1 if life.cars[i].node.position.distance_to(before[i]) > 2.0 else 0
	_check(moving >= life.cars.size() / 2, "traffic drives around the player")
	_check(life.people.any(func(p): return p.node.position != walker), "pedestrians walk")
	life.scare(life.people[0].node.position)
	_check(life.people[0].panic > 0.0, "pedestrians run from trouble")


func _test_drive(main: Node) -> void:
	_check(Drive.next_speed(0.0, 1.0, 28.0, 1.0) > 5.0 and Drive.next_speed(10.0, -1.0, 28.0, 0.1) < 10.0
		and Drive.next_speed(0.0, -1.0, 28.0, 5.0) == -Drive.REVERSE_SPEED, "throttle, brake and reverse")
	main.menu.resume()
	main.drive.reset()
	var spot: Dictionary = main.city.parked[0]
	main.player.position = (spot.at as Transform3D).origin + Vector3(0, 0.3, 0)
	main.controls._use = true
	await _frames(5)
	_check(main.drive.car != null and main.player.seated, "player gets into a parked car")
	_check(spot.solid.disabled, "the parked car leaves its spot")
	# Put it on an open street and drive.
	main.drive.car.position = Vector3(3.5, 0.1, 230)
	main.drive.car.rotation.y = PI
	await _frames(60)
	var from: Vector3 = main.drive.car.position
	main.controls._holds = {0: "gas"}
	await _frames(90)
	_check(from.z - main.drive.car.position.z > 4.0 and main.player.position == main.drive.car.position,
		"the car drives forward with the player")
	var wheels: Array = main.drive.car.get_child(0).get_meta("wheels")
	_check(absf(wheels[0].rotation.x) > 0.01, "the wheels roll")
	var heading: float = main.drive.car.rotation.y
	main.controls._holds = {0: "gas", 1: "right"}
	await _frames(20)
	_check(angle_difference(heading, main.drive.car.rotation.y) < -0.05, "steering right turns right")
	main.controls._holds = {}
	main.drive.speed = 0.0
	await _frames(5)
	main.controls._use = true
	await _frames(20)
	_check(main.drive.car == null and not main.player.seated and main.player.model.visible, "player gets out")
	main.controls._use = true
	await _frames(5)
	_check(main.drive.car != null, "the car left behind can be taken again")
	main.drive.reset()
	_check(not spot.solid.disabled and main.drive.car == null, "reset returns parked cars")


func _test_intro(main: Node) -> void:
	main._play_intro()
	await _frames(5)
	_check(main.intro.time > 0.0 and not main.menu.visible, "intro runs before the menu")
	main.intro.finish()
	await _frames(2)
	_check(main.menu.visible and main.camera_rig.camera.current, "skipping the intro opens the menu")


func _test_city_services(main: Node) -> void:
	var path := Roads.route(Vector2(8, 160), Vector2(-250, -250))
	var on_streets := true
	for i in range(2, path.size() - 2):
		var a := path[i]
		var b := path[i + 1]
		on_streets = on_streets and (is_equal_approx(a.x, b.x) or is_equal_approx(a.y, b.y))
	_check(path.size() > 4 and on_streets, "the route follows the streets")
	_check(Roads.light(0.0, 0) == "green" and Roads.light(0.0, 1) == "red" and Roads.light(10.0, 1) == "green",
		"crossing streets are never green together")
	main.menu.resume()
	main.player.position = Vector3(8.5, 0.3, 160)
	var positions: Array = main.get_node("Life").cars.map(func(c): return c.node.position)
	await _frames(400)
	var moved := 0
	for i in positions.size():
		var car: Dictionary = main.get_node("Life").cars[i]
		moved += int(car.node.position.distance_to(positions[i]) > 3.0)
	_check(moved >= 4, "traffic keeps moving")
	main.menu.open_map()
	await _frames(3)
	var view = main.menu._list.get_child(0)
	view.pick(view.to_map(Vector2(City.GARAGE_CENTER.x, City.GARAGE_CENTER.z)))
	_check(main.gps.active and main.gps.label == "Oficina" and main.gps.distance > 50.0, "tapping a place on the map plots a route")
	main.menu.resume()
	main.player.position = City.GARAGE_CENTER + Vector3(0, 0.3, 0)
	await _frames(40)
	_check(not main.gps.active, "the route ends on arrival")
	main.drive.restore({"model": City.CARS[0], "tune": {}, "x": City.GARAGE_CENTER.x - 2.0, "y": 0.2, "z": City.GARAGE_CENTER.z, "yaw": 0.0})
	await _frames(5)
	main.controls._use = true
	await _frames(20)
	_check(main.drive.car != null and City.in_garage(main.drive.car.position), "a car fits in the garage")
	main.menu.data.money = 2000.0
	main.tuning.open_shop()
	main.tuning.change("paint")
	main.tuning.change("spoiler")
	main.tuning.change("engine")
	await _frames(3)
	_check(main.tuning.open and main.drive.car.get_meta("tune").paint == 1, "the garage changes the car")
	main.tuning.close()
	main.menu.save()
	var saved := Save.read(main.menu.slot)
	_check(saved.car.tune.spoiler == 1.0, "tuning is saved")
	main.menu.load_slot(main.menu.slot)
	await _frames(5)
	_check(main.drive.snapshot().tune.paint == 1.0, "tuning is restored")
	main.drive.restore({"model": "nada", "tune": 3})
	_check(main.drive.snapshot().model == City.CARS[0], "a broken saved car is ignored")


func _test_winding() -> void:
	var worst := 0.0
	var swing := 0.0
	for x in range(-128, 105, 7):
		for z in range(-180, 129, 7):
			var at := Vector2(x, z)
			worst = maxf(worst, City.unbend(City.bend(at)).distance_to(at))
			swing = maxf(swing, City.bend(at).distance_to(at))
	_check(swing > 5.0 and worst < 0.1, "the central streets wind and can be mapped back")
	_check(City.bend(Vector2(8.5, 160)) == Vector2(8.5, 160) and City.bend(City.PEAK) == City.PEAK, "the rest stays put")


func _test_arrival(main: Node) -> void:
	Arrival.enabled = true
	main.menu.new_game(1)
	await _frames(3)
	_check(main.arrival != null and not main.menu.visible and not main.controls.visible, "a new game opens with the arrival")
	main.arrival.time = Arrival.APPROACH - 0.05
	await _frames(6)
	_check(main.airport.plane.position.y < 2.0, "the plane touches down")
	main.arrival.time = Arrival.END
	await _frames(5)
	_check(main.player.position.distance_to(City.TERMINAL) < 30.0, "the game starts inside the terminal")
	_check(main.missions.scene != null and Save.read(1).mission == "", "the first mission opens with a scene")
	main.missions.scene.finish()
	await _frames(3)
	_check(main.menu.visible and main.camera_rig.camera.current, "the player takes over after it")
	_check(main.menu.is_playing and main.missions.objective() != "" and Save.read(1).mission == "m1", "the first mission starts and is saved")
	main.controls._stick = Vector2(0, -1)
	await _frames(1100)
	main.controls._stick = Vector2.ZERO
	_check(main.player.position.x < City.TERMINAL.x - 31.0, "the player can walk out of the terminal")
	main.player.position = Vector3(City.EDGE - 10, 0.3, City.TERMINAL.z)
	await _frames(5)
	_check(main.missions.step == 1 and Save.read(1).step == 1.0, "leaving the airport meets the goal")
	Arrival.enabled = false


func _test_countryside(main: Node) -> void:
	var c := Countryside
	_check(c.height(c.river_x(150.0), 150.0) < c.water_level(150.0) and c.height(c.LAKE.x, c.LAKE.y) < -3.0, "river and lake have beds")
	_check(c.water_level(-260.0) - c.water_level(-200.0) > 20.0, "the river drops over the falls")
	_check(c.height(-600.0, 0.0) == 0.0 and absf(c.height(c.EAST - 0.1, 100.0)) < 0.2, "the countryside meets the park flush")
	main.menu.new_game(1)
	var player = main.player
	for spot in [Vector2(-850, 70), Vector2(-800, -340), Vector2(c.river_x(186.0), 186), Vector2(-1180, -40)]:
		player.position = Vector3(spot.x, c.height(spot.x, spot.y) + 6.0, spot.y)
		if absf(spot.y - 186.0) < 1.0:
			player.position.y = 4.0
		player.velocity = Vector3.ZERO
		await _frames(120)
		var ground: float = maxf(c.height(spot.x, spot.y), 0.25 if spot.y == 186.0 else -10.0)
		_check(player.is_on_floor() and absf(player.position.y - ground) < 3.5, "player stands in the country at %s" % spot)
	var path := Roads.route(Vector2(8, 160), Vector2(-1190, -30))
	_check(path.has(c.ROADS[0][0]) and Roads.length(path) > 1100.0, "the route leaves town by the dirt road")
	# Walk the dirt road from the city into the country.
	player.position = Vector3(-640, 1, -40)
	main.camera_rig.yaw = PI / 2.0
	main.controls._stick = Vector2(0, -1)
	await _frames(1800)
	main.controls._stick = Vector2.ZERO
	_check(player.position.x < -700.0 and player.position.y > -0.5, "the road into the country is open")


## Drives a car along each dirt road, over both bridges and up the ramp.
func _test_rural_drive(main: Node) -> void:
	var c := Countryside
	for index in c.ROADS.size():
		main.drive.reset()
		main.player.position = (main.city.parked[0].at as Transform3D).origin + Vector3(0, 0.3, 0)
		main.controls._use = true
		await _frames(5)
		var car: CharacterBody3D = main.drive.car
		var road: Array = c.ROADS[index]
		car.position = c.on_ground(road[0].x, road[0].y, 0.3)
		main.drive.speed = 0.0
		main.controls._holds = {0: "gas"}
		var next := 1
		var frames := 0
		while next < road.size() and frames < 12000:
			var to: Vector2 = road[next] - Vector2(car.position.x, car.position.z)
			if to.length() < 6.0:
				next += 1
				continue
			car.rotation.y = atan2(to.x, to.y)
			main.drive.speed = minf(main.drive.speed, 9.0)
			await physics_frame
			frames += 1
		main.controls._holds = {}
		_check(next == road.size() and car.position.y > -0.5, "a car drives dirt road %d (stopped at %s, point %d)" % [index, car.position, next])
	main.drive.reset()


func _test_economy(main: Node) -> void:
	var wallet := {"money": 100.0}
	_check(not Economy.spend(wallet, 101) and not Economy.spend(wallet, -5) and wallet.money == 100.0, "no overdraft or negative payment")
	Economy.earn(wallet, -50)
	_check(Economy.spend(wallet, 100) and wallet.money == 0.0, "the exact balance can be spent")
	# A save from before money and missions, then one with nonsense in the new fields.
	var old := Save.new_data()
	for key in ["money", "done", "mission", "step", "owned", "home", "jobs"]:
		old.erase(key)
	Save.write(2, old)
	_check(Save.read(2).money == 0.0 and Save.read(2).done == [], "old saves still load")
	old.merge({"money": -900.0, "done": "x", "mission": 4, "step": "a", "owned": [1, "mare"], "jobs": [2]}, true)
	Save.write(2, old)
	var read := Save.read(2)
	_check(read.money == 0.0 and read.done == [] and read.mission == "" and read.owned == ["mare"] and read.jobs == {}, "bad fields are cleaned")


func _test_water(main: Node) -> void:
	main.menu.new_game(2)
	await _frames(5)
	var player = main.player
	for spot in [Countryside.LAKE, Vector2(0, City.EDGE + 90.0), Vector2(Countryside.river_x(100.0), 100)]:
		var level := Water.surface(spot.x, spot.y)
		player.position = Vector3(spot.x, level + 1.0, spot.y)
		player.velocity = Vector3.ZERO
		await _frames(150)
		_check(player.swimming and absf(player.position.y - (level - 1.2)) < 0.3, "the player floats at %s (y %.2f)" % [spot, player.position.y])
	_check(player.model_animation_player.current_animation == "Swim_Idle", "treading water is animated")
	var line := Water.surface(player.position.x, player.position.z)
	var skeleton: Skeleton3D = player.model.find_children("*", "Skeleton3D", true, false)[0]
	var head: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
	_check(head.y > line + 0.2, "the head stays above the water (%.2f over %.2f)" % [head.y, line])
	# Swim north to the beach and walk out.
	player.position = Vector3(0, -1.2, City.EDGE + 70.0)
	main.camera_rig.yaw = 0.0
	main.controls._stick = Vector2(0, -1)
	await _frames(1100)
	main.controls._stick = Vector2.ZERO
	_check(not player.swimming and player.position.z < City.EDGE + 40.0 and player.position.y > -0.3, "one can walk out of the sea (%s)" % player.position)
	# A car driven into the lake drowns and the driver gets out.
	main.drive.restore({"model": City.CARS[0], "tune": {}, "x": Countryside.LAKE.x, "y": -0.5, "z": Countryside.LAKE.y, "yaw": 0.0})
	main.drive.enter({"own": main.drive._cars[-1]})
	await _frames(120)
	_check(main.drive.car == null and player.swimming, "a car in deep water is left behind")
	main.drive.reset()


func _interact(main: Node) -> void:
	await _frames(30)
	main.controls._action = true
	await _frames(3)
	if main.missions.scene != null:
		var playing: Node = main.missions.scene
		main.controls._action = true
		await _frames(3)
		_check(main.missions.scene == playing, "the action button does nothing during a scene")
		main.missions.scene.finish()
		await _frames(3)


## A car of the player's own right where they stand.
func _drive_here(main: Node) -> void:
	if main.drive.car:
		return
	var at: Vector3 = main.player.position
	main.drive.restore({"model": City.CARS[0], "tune": {}, "x": at.x, "y": at.y + 0.2, "z": at.z + 2.0, "yaw": 0.0})
	main.drive.enter({"own": main.drive._cars[-1]})


## Holds the player's car in place each frame until the step changes.
func _chase(main: Node, place: Callable, speed := 0.0, limit := 6000) -> void:
	var missions = main.missions
	var mission: Dictionary = missions.current
	var step: int = missions.step
	_drive_here(main)
	var frames := 0
	while missions.current == mission and missions.step == step and frames < limit:
		frames += 1
		var runner: Node3D = missions.actors.runner
		main.drive.car.position = place.call(runner)
		main.drive.car.rotation.y = runner.rotation.y
		main.drive.speed = speed
		main.player.position = main.drive.car.position
		await physics_frame


## The step types of the later chapters.
func _play_action(main: Node, now: Dictionary) -> void:
	var missions = main.missions
	var player = main.player
	var actors = missions.actors
	match now.do:
		"tail":
			await _chase(main, func(runner): return runner.position - runner.basis.z * 25.0 + Vector3(0, 0.3, 0))
		"ram":
			await _chase(main, func(runner): return runner.position - runner.basis.z * 4.0 + Vector3(0, 0.3, 0), 9.0)
			_check(actors.last_stop != Vector3.ZERO, "three hits stop the car")
		"race":
			var line_up := func(runner: Node3D) -> Vector3:
				if actors.started:
					return missions.ground(missions.spot(now.route[actors.gate])) + Vector3(0, 0.3, 0)
				return runner.position + Vector3(6, 0.3, 0)
			await _chase(main, line_up)
		"fight":
			if main.drive.car:
				main.drive.leave()
			player.position = missions.ground(missions.spot(now.at)) + Vector3(2.0, 0.3, 0)
			player.health = 100.0
			await _frames(90)
			var squad: Array = actors.goons
			_check(squad.size() == now.count and squad.all(func(g): return absf(g.body.position.y - player.position.y) < 2.0), "the %d goons stand on the ground" % now.count)
			_check(player.health < 100.0, "the goons attack")
			player.health = 100.0
			# Punch from inside each one, so a crowd cannot take the hit for another.
			for goon in squad:
				for i in 2:
					main.gangs.punch(goon.body.position, Vector3(0, 0, 1))
			await _frames(5)
			_check(actors.goons.is_empty() or actors.step != now, "beating them ends the fight")
		"sneak":
			if main.drive.car:
				main.drive.leave()
			player.position = missions.ground(missions.spot(Vector2(410, 109))) + Vector3(0, 0.3, 0)
			await _frames(30)
			var guard: Dictionary = actors.guards[0]
			var ahead: Vector3 = guard.node.basis.z
			player.position = guard.node.position + ahead * 4.0
			var seen: bool = actors._watch(guard, 0.0)
			player.position = guard.node.position - ahead * 5.0
			var unseen: bool = not actors._watch(guard, 0.0)
			_check(seen and unseen, "a guard sees ahead and not behind")
			for other in actors.guards:
				other.node.position.y -= 50.0
			player.position = missions.ground(missions.spot(now.at)) + Vector3(0, 0.3, 0)
		"escort":
			var friend: Node3D = actors.follower
			player.position = friend.position + Vector3(0, 0.3, 6.0)
			var gap: float = friend.position.distance_to(player.position)
			await _frames(60)
			_check(friend.position.distance_to(player.position) < gap - 2.0, "the friend follows")
			_drive_here(main)
			main.drive.car.position = missions.ground(missions.spot(now.at)) + Vector3(0, 0.3, 0)
			player.position = main.drive.car.position
			await _frames(5)
			_check(missions.task() == now and main.police.heat > 0, "no arriving with the police behind")
			main.police.heat = 0


## Plays the whole campaign and a side job from start to finish, teleporting between objectives.
func _test_campaign(main: Node) -> void:
	main.menu.new_game(2)
	await _frames(10)
	var missions = main.missions
	var player = main.player
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.6
	for id in missions.PEOPLE:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform = Transform3D(Basis(), missions.npcs[id].position + Vector3(0, 1.0, 0))
		query.collision_mask = 1
		var free: bool = player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
		_check(free and absf(missions.npcs[id].position.y) < 6.0, "%s stands in the open at %s" % [id, missions.npcs[id].position])
	var total := 0
	# The whole story, then every side job.
	for mission: Dictionary in missions.CAMPAIGN.map(func(s): return s.MISSION) + missions.JOBS:
		var start: Vector2 = missions.spot(mission.start)
		var extra: int = mission.get("bonus", {}).get("reward", 0)
		main.drive.reset()
		player.position = missions.ground(start) + Vector3(0.8, 0.2, 0.8)
		await _interact(main)
		_check(missions.current == mission, "%s starts at its marker" % mission.id)
		player.health = 100.0
		var guard := 0
		while missions.current == mission and guard < 30:
			guard += 1
			var now: Dictionary = missions.task()
			match now.do:
				"leave_airport":
					player.position = Vector3(City.EDGE - 10, 0.3, City.TERMINAL.z)
				"car":
					main.drive.restore({"model": City.CARS[0], "tune": {}, "x": player.position.x, "y": player.position.y, "z": player.position.z + 2.0, "yaw": 0.0})
					main.drive.enter({"own": main.drive._cars[-1]})
				"go":
					var goal: Vector3 = missions.ground(missions.spot(now.at))
					if now.get("car", false):
						if main.drive.car == null:
							main.drive.restore({"model": City.CARS[0], "tune": {}, "x": goal.x, "y": goal.y + 0.2, "z": goal.z, "yaw": 0.0})
							main.drive.enter({"own": main.drive._cars[-1]})
						main.drive.car.position = goal + Vector3(0, 0.2, 0)
						player.position = main.drive.car.position
					else:
						player.position = goal + Vector3(0, 0.3, 0)
				"talk", "use":
					if main.drive.car:
						main.drive.leave()
					var at: Vector2 = missions.spot(now.get("npc", now.get("at")))
					if now.get("here", false):
						var villain: Node3D = missions.npcs[now.npc]
						_check(villain.visible and villain.position.distance_to(missions.actors.last_stop) < 4.0, "the villain stands by his stopped car")
						at = Vector2(villain.position.x, villain.position.z)
					player.position = missions.ground(at) + Vector3(1.0, 0.2, 1.0)
					await _interact(main)
					continue
				"tail", "ram", "race", "fight", "sneak", "escort":
					await _play_action(main, now)
				"tune":
					if main.drive.car == null:
						main.drive.restore({"model": City.CARS[0], "tune": {}, "x": City.GARAGE_CENTER.x, "y": 0.3, "z": City.GARAGE_CENTER.z, "yaw": 0.0})
						main.drive.enter({"own": main.drive._cars[-1]})
					var money := int(main.menu.data.money)
					main.tuning.open_shop()
					main.tuning.change("tint")
					main.tuning.cancel()
					_check(main.menu.data.money == money and main.drive.car.get_meta("tune").is_empty() and missions.task().do == "tune", "leaving without paying keeps the old parts")
					main.tuning.open_shop()
					main.tuning.change("tint")
					main.tuning.close()
					_check(int(main.menu.data.money) == money - 60, "the garage charges for the part")
					total -= 60
			await _frames(5)
		var paid := int(main.menu.data.money) - total
		_check((mission.get("job", false) or mission.id in main.menu.data.done) and missions.current != mission and (paid == mission.reward or paid == mission.reward + extra),
			"%s pays once (R$ %d)" % [mission.id, int(main.menu.data.money)])
		total = int(main.menu.data.money)
		if mission.id == "m7":
			_check(not missions.npcs.nando.visible, "Nando is gone until rescued")
		if mission.has("outro"):
			_check(missions.scene != null, "the story closes with a last scene")
			missions.scene.finish()
			await _frames(5)
	_check(not missions.npcs.viana.visible and missions.npcs.nando.visible, "the cast is back to normal")
	_check(missions.available().size() > 0, "side jobs stay after the ending")
	# A timed job fails when the clock runs out, and pays nothing.
	main.drive.reset()
	missions.start("entrega", false)
	main.drive.restore({"model": City.CARS[0], "tune": {}, "x": player.position.x, "y": player.position.y, "z": player.position.z, "yaw": 0.0})
	main.drive.enter({"own": main.drive._cars[-1]})
	await _frames(5)
	_check(missions.step == 1 and missions.left > 80.0, "the job is timed")
	missions.left = 0.05
	await _frames(10)
	_check(missions.current.is_empty() and int(main.menu.data.money) == total, "running out of time fails the job")
	main.menu.load_slot(2)
	await _frames(5)
	_check(main.menu.data.done.size() == missions.CAMPAIGN.size() and int(main.menu.data.money) == total, "progress and money are kept")
	# Buying a house and resting in it.
	var homes = main.properties
	main.menu.data.money = 1600.0
	main.drive.reset()
	player.position = homes.gates.mare + Vector3(0, 0.3, 0)
	await _interact(main)
	_check(not homes.owned("mare"), "the first press only asks")
	await _interact(main)
	_check(homes.owned("mare") and int(main.menu.data.money) == 100, "the second press buys the house")
	player.health = 30.0
	await _interact(main)
	var rooms = main.interiors
	rooms.panel.press(homes.walk_in.bind("mare"))
	await _frames(20)
	_check(rooms.inside == "casa" and player.position.y > 100.0, "the owner walks into the house")
	var walk := PhysicsShapeQueryParameters3D.new()
	walk.shape = CapsuleShape3D.new()
	walk.shape.radius = 0.35
	walk.shape.height = 1.6
	walk.collision_mask = 1
	walk.transform = Transform3D(Basis(), player.position + Vector3(0, 1.0, 0))
	walk.motion = Vector3(rooms.counter_spot.x - player.position.x, 0, rooms.counter_spot.z - player.position.z)
	_check(player.get_world_3d().direct_space_state.cast_motion(walk)[0] == 1.0, "the way to the bed is clear")
	player.position = rooms.counter_spot
	await _frames(5)
	rooms.offer().get("action", func(): pass).call()
	_check(rooms.panel.open and rooms.panel.rows.size() == 2, "the bed opens the house panel")
	main.menu.data.outfits = ["praia"]
	rooms.panel.press(rooms.try_on.bind("praia"))
	_check(main.menu.data.outfit == "praia", "the wardrobe changes clothes")
	rooms.sleep()
	_check(player.health == 100.0 and homes.spawn_point().distance_to(homes.gates.mare) < 1.0, "resting heals and sets the home")
	main.menu.save()
	_check(Save.read(main.menu.slot).y < 40.0, "a save made at home resumes at the gate")
	player.position = rooms.exit_spot
	await _frames(5)
	rooms.offer().get("action", func(): pass).call()
	_check(rooms.inside == "" and player.position.distance_to(homes.gates.mare) < 3.0, "and walks out again")
	main.menu.data.outfit = ""


## Walks into every shop, buys something in each and keeps it through a save.
func _test_interiors(main: Node) -> void:
	main.menu.new_game(2)
	await _frames(20)
	var shops = main.interiors
	var player = main.player
	var data: Dictionary = main.menu.data
	data.money = 90000.0
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.6
	for id in shops.PLACES:
		var door: Vector3 = main.missions.ground(Vector2(shops.doors[id].x, shops.doors[id].z))
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform = Transform3D(Basis(), door + Vector3(0, 1.0, 0))
		query.collision_mask = 1
		_check(player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(), "the door of %s is clear" % id)
		player.position = door + Vector3(0, 0.2, 0)
		await _interact(main)
		_check(shops.inside == id, "the door of %s lets the player in" % id)
		await _frames(30)
		_check(player.is_on_floor() and player.position.y > 100.0, "%s has a floor" % id)
		# Walk up to the counter with the stick, then open it.
		main.controls._stick = Vector2(0, -1)
		await _frames(260)
		main.controls._stick = Vector2.ZERO
		_check(shops.offer().get("label") == shops.PLACES[id].button, "the counter of %s can be reached on foot" % id)
		await _interact(main)
		_check(shops.panel.open and not shops.panel.rows.is_empty(), "%s has things on offer" % id)
		var money := int(data.money)
		match id:
			"roupas":
				shops.panel.press(shops.try_on.bind("social"))
				_check(player.outfit == "social" and data.outfit == "" and int(data.money) == money, "clothes can be tried on for free")
				shops.panel.close()
				_check(player.outfit == "", "clothes not paid for come off")
				shops.open_counter()
				shops.panel.press(shops.try_on.bind("praia"))
				shops.panel.press(shops.buy_outfit)
				_check(data.outfit == "praia" and "praia" in data.outfits and int(data.money) == money - 250, "bought clothes are paid and worn")
			"barbeiro":
				shops.panel.press(shops.try_style.bind("black"))
				_check(player.hair == "black" and data.hair == "", "a haircut is previewed")
				shops.panel.press(shops.pay_haircut)
				_check(data.hair == "black" and int(data.money) == money - 90, "the haircut is paid for")
			"lanchonete":
				player.health = 40.0
				shops.panel.press(shops.eat.bind(shops.FOOD[2]))
				_check(player.health == 100.0 or player.health >= 100.0 - 1.0, "a meal restores health")
				_check(int(data.money) == money - 45, "the meal is paid for")
				shops.panel.press(shops.buy_business)
				_check(not data.business.has(id), "buying a business asks first")
				shops.panel.press(shops.buy_business)
				_check(data.business.has(id) and shops.takings(id) == 0, "the business is bought")
				data.play_time += 3600.0
				money = int(data.money)
				shops.panel.press(shops.collect)
				_check(int(data.money) == money + 400 and shops.takings(id) == 0, "takings pile up to a limit and are collected")
			"academia":
				var before := Stats.level(data, "forca")
				shops.panel.press(shops.train.bind(shops.TRAINING[0]))
				_check(Stats.level(data, "forca") > before and int(data.money) == money - 60, "training builds strength")
			"carros":
				shops.panel.press(shops.buy_car.bind(shops.CARS[1]))
				_check(data.garage.size() == 1 and int(data.money) == money - 3000, "a bought car goes to the garage")
				var kerb: Vector3 = shops.doors.carros + shops._fronts.carros * 5.0
				shops.panel.press(shops.take_out.bind(0, kerb, shops._fronts.carros))
				shops.panel.press(shops.take_out.bind(0, kerb, shops._fronts.carros))
				var out: Array = main.drive._cars.filter(func(c): return c.has_meta("entry"))
				_check(out.size() == 1 and out[0].position.distance_to(kerb) < 16.0, "the car is delivered once, at the kerb")
				main.menu.save()
				var saved: Dictionary = Save.read(2)
				_check(shops.inside == id and saved.y < 40.0 and Vector2(saved.x - shops.doors[id].x, saved.z - shops.doors[id].z).length() < 1.0,
					"a save made indoors resumes outside the door")
		shops.panel.close()
		player.position = shops.exit_spot + Vector3(0, 0.1, 0)
		await _interact(main)
		_check(shops.inside == "" and player.position.y < 100.0 and shops.room == null, "the player leaves %s" % id)
		await _frames(30)
		_check(player.is_on_floor(), "and stands on the pavement")
	main.menu.load_slot(2)
	await _frames(10)
	data = main.menu.data
	_check(data.outfit == "praia" and player.outfit == "praia" and player.hair == "black" and data.garage.size() == 1
		and data.business.has("lanchonete") and Stats.level(data, "forca") > 0.0, "purchases and skills are loaded again")
	var delivered: Array = main.drive._cars.filter(func(c): return c.has_meta("entry"))
	_check(delivered.size() == 1 and is_same(delivered[0].get_meta("entry"), data.garage[0]), "the loaded car is still the garage car")
	Police.enabled = true
	main.police.heat = 3
	player.position = main.missions.ground(Vector2(shops.doors.roupas.x, shops.doors.roupas.z)) + Vector3(0, 0.2, 0)
	shops.enter("roupas")
	_check(shops.inside == "", "shops close their doors to a wanted man")
	main.police.reset()
	Police.enabled = false
	# The garage at home: park the delivered car in it and take it out again.
	var homes = main.properties
	data.owned.append("mare")
	var gate: Vector3 = homes.gates.mare
	player.position = gate + Vector3(0, 0.3, 0)
	_check(homes.offer().get("label") == "CASA", "a house with cars opens its panel")
	_check(main.drive.deliver(data.garage[0], gate, Vector3.RIGHT), "there is room for a car at the house")
	await _frames(10)
	homes.offer().action.call()
	_check(shops.panel.open and shops.panel.rows.size() >= 3, "the house lists rest, store and take out")
	shops.panel.press(homes.store.bind(main.drive.parked_near(gate, 20.0)))
	_check(main.drive.parked_near(gate, 20.0) == null and data.garage.size() == 1, "the car is stored without being duplicated")
	shops.panel.press(homes.take_out.bind("mare", 0))
	_check(main.drive.parked_near(gate, 20.0) != null, "and comes back out")
	shops.panel.close()
	var broken := Save.new_data()
	broken.merge({"garage": [1, {"model": 2}], "stats": {"forca": "x"}, "outfits": "x", "business": []}, true)
	Save.write(2, broken)
	var cleaned := Save.read(2)
	_check(cleaned.garage.is_empty() and cleaned.stats.is_empty() and cleaned.outfits.is_empty() and cleaned.business.is_empty(), "odd values in a save are dropped")


## Guard, roll, combo and taking a gang's turf.
func _test_turf(main: Node) -> void:
	main.menu.new_game(2)
	await _frames(30)
	var player = main.player
	var gangs = main.gangs
	var data: Dictionary = main.menu.data
	main.controls._holds[99] = "block"
	await _frames(10)
	_check(player.blocking, "holding the button guards")
	player.health = 100.0
	player.take_damage(50.0)
	_check(player.health == 90.0, "a guard takes most of a blow")
	var from: Vector3 = player.position
	main.controls._jump = true
	await _frames(10)
	player.take_damage(50.0)
	_check(player.health == 90.0 and player.model_animation_player.current_animation == "Roll", "a roll is out of reach")
	await _frames(40)
	_check(player.position.distance_to(from) > 1.5 and player.is_on_floor(), "and covers some ground")
	main.controls._holds.erase(99)
	await _frames(10)
	var chain := []
	for i in 3:
		main.controls._punch = true
		await _frames(2)
		chain.append(player.finisher)
		while player._punch_left > 0.0:
			await physics_frame
	_check(chain == [false, false, true], "the third punch in a row is the finisher")
	player.finisher = false
	# Two fighters downed mid-swing must not stop the rest of the crew from hitting back.
	player.position = gangs.GANGS[1][1] + Vector3(0, 0.3, 0)
	await _frames(20)
	var crew: Array = gangs.members.filter(func(m): return m.gang == 1)
	for i in 2:
		crew[i].cooldown = 1.3
		crew[i].health = 0
		crew[i].wait = 30.0
	crew[2].hostile = true
	crew[2].body.position = player.position + Vector3(0, 0, 0.8)
	player.health = 100.0
	await _frames(120)
	_check(player.health < 100.0, "downed fighters free their turn to swing")
	gangs.reset()
	player.health = 100.0
	# Pausing with a panel open leaves only the pause menu.
	main.interiors.panel.show_panel("teste", func(): return [])
	main.menu.pause()
	_check(not main.interiors.panel.open and not main.menu._pause_button.visible, "pausing closes shop panels and hides the buttons")
	main.menu.resume()
	data.stats.forca = 1000.0
	_check(Stats.level(data, "forca") == 100.0, "skills stay within limits")
	data.stats.forca = 0.0
	_check(not main.drive.deliver({"model": "inexistente", "tune": {}}, player.position, Vector3.RIGHT), "an unknown car is not delivered")
	var money := int(data.money)
	player.position = gangs.GANGS[0][1] + Vector3(0, 0.3, 0)
	await _frames(20)
	for member in gangs.members.filter(func(m): return m.gang == 0):
		for i in 3:
			gangs.punch(member.body.position - Vector3(0, 0, 1), Vector3(0, 0, 1))
	_check(data.turf == ["Maré"] and Stats.level(data, "respeito") >= 10.0, "downing the whole crew takes the turf")
	data.play_time += 3600.0
	await _frames(10)
	_check(int(data.money) == money + 250, "the turf pays when visited, up to its limit")
	player.health = 100.0
	await _frames(2400)
	_check(player.health == 100.0 and not gangs.any_hostile()
		and gangs.members.filter(func(m): return m.gang == 0).all(func(m): return not m.body.visible), "the beaten crew stays gone")
	main.menu.save()
	main.menu.load_slot(2)
	await _frames(10)
	_check(main.menu.data.turf == ["Maré"] and main.gangs.taken == ["Maré"], "the turf is kept in the save")


## Keeps a pedestrian standing where the test wants them.
func _stand(person: Dictionary, at: Vector3) -> void:
	person.flat = at
	person.node.position = at
	person.down = 0.0


func _test_police(main: Node) -> void:
	Police.enabled = true
	main.menu.new_game(1)
	await _frames(10)
	var police = main.police
	var player = main.player
	var life = main.life
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.6
	for door in [City.POLICE_DOOR, City.HOSPITAL_DOOR]:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform = Transform3D(Basis(), door + Vector3(0, 1.0, 0))
		query.collision_mask = 1
		_check(player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(), "the door at %s is clear" % door)
	police.crime("roubo", Vector3(3, 0, -5000))
	_check(police.stars() == 0, "a crime nobody saw is ignored")
	player.position = Vector3(3.0, 0.2, 230.0)
	main.menu.data.money = 500.0
	await _frames(5)
	police.reset()
	_stand(life.people[0], player.position + Vector3(0, 0, 1.0))
	_stand(life.people[1], player.position + Vector3(4, 0, 4))
	police.punch(player.position, Vector3(0, 0, 1))
	_check(life.people[0].down > 0.0, "a punch knocks a passer-by down")
	_check(police.stars() == 1, "a witness gets the player wanted")
	var closest := INF
	var strayed := 0.0
	var arrived := false
	var waited := 0
	while police.heat > 0 and waited < 3000:
		waited += 1
		await physics_frame
		for unit in police.cars:
			var grid := City.unbend(unit.at)
			var off_x := absf(fposmod(grid.x + City.HALF + City.PITCH / 2.0, City.PITCH) - City.PITCH / 2.0)
			var off_z := absf(fposmod(grid.y + City.HALF + City.PITCH / 2.0, City.PITCH) - City.PITCH / 2.0)
			strayed = maxf(strayed, minf(off_x, off_z))
			closest = minf(closest, unit.body.position.distance_to(player.position))
		arrived = arrived or not police.officers.is_empty()
	_check(closest < 16.0, "a patrol car drives to the player (%.1f m)" % closest)
	_check(strayed < City.ROAD / 2.0 + 1.0, "police cars keep to the streets (%.1f m off the middle)" % strayed)
	_check(arrived, "officers get out on foot")
	_check(police.heat == 0 and player.position.distance_to(City.POLICE_DOOR) < 1.0 and int(main.menu.data.money) == 400,
		"one star ends in an arrest and a fine (%.1f s)" % (waited / 60.0))
	# Punching an officer is serious, and three punches floor one.
	player.position = Vector3(3.0, 0.2, 230.0)
	await _frames(5)
	police.reset()
	var officer: Dictionary = police.add_officer(player.position + Vector3(0, 0, 1.0))
	for i in 3:
		police.punch(player.position, Vector3(0, 0, 1))
	_check(officer.health == 0 and officer.down > 0.0 and police.stars() >= 3, "hitting an officer raises the level (%d stars)" % police.stars())
	# Far from everyone, the search is eventually called off.
	police.reset()
	police.heat = 3
	police.last_seen = player.position
	player.position = Vector3(40, 130, -650)
	player.velocity = Vector3.ZERO
	await _frames(1200)
	_check(police.heat == 0, "getting away clears the stars")
	# Running someone over, and a knock-out while wanted.
	police.reset()
	main.drive.restore({"model": City.CARS[0], "tune": {}, "x": 3.5, "y": 0.2, "z": 230.0, "yaw": 0.0})
	player.position = Vector3(3.5, 0.3, 230.0)
	main.drive.enter({"own": main.drive._cars[-1]})
	_stand(life.people[2], main.drive.car.position + Vector3(0, 0, 2.6))
	_stand(life.people[3], main.drive.car.position + Vector3(5, 0, 5))
	main.drive.speed = 12.0
	police._run_over()
	_check(life.people[2].down > 0.0 and police.stars() >= 1, "running someone over is a crime")
	main.drive.reset()
	player.take_damage(200.0)
	_check(police.heat == 0 and police.cars.is_empty() and police.officers.is_empty()
		and player.position.distance_to(City.HOSPITAL_DOOR) < 0.1, "a knock-out ends the chase")
	# The death screen opens at the end of the frame; leave it only after that.
	await _frames(2)
	main.menu.show_screen("home")
	main.menu.resume()
	Police.enabled = false


func _layout() -> void:
	for n in 3:
		await process_frame


func _test_damage(main: Node) -> void:
	main.menu.new_game(2)
	await _frames(30)
	var life = main.life
	var drive = main.drive
	var data: Dictionary = main.menu.data
	_check(life.cars[0].axles.size() == 2 and life.cars[0].axles[0].position.z > life.cars[0].axles[1].position.z,
		"traffic cars have two turning axles")
	await _frames(600)
	_check(life.cars.any(func(c): return c.spin != 0.0), "traffic wheels turn")
	var shown: Array = life.cars.filter(func(c): return c.node.visible)
	var honks := [0]
	life.honked.connect(func(): honks[0] += 1)
	main.player.position = shown[0].node.position + shown[0].node.basis.z * 5.0
	await _frames(200)
	_check(honks[0] >= 1, "a blocked driver honks")
	var outfits := {}
	for person in life.people:
		for mesh: MeshInstance3D in person.node.find_children("*", "MeshInstance3D", true, false):
			if not mesh.has_meta("hair"):
				outfits[mesh.get_surface_override_material(0)] = true
	_check(outfits.size() > 3, "passers-by wear different clothes")
	_check(life.people.all(func(p): return p.node.position.distance_to(main.player.position) > 65.0 or p.animation.active),
		"every passer-by in sight is animated")
	var walker: Dictionary = life.people[4]
	_stand(walker, main.player.position + Vector3(6, 0, 6))
	walker.panic = 0.0
	walker.rest = 3.0
	var spot: Vector3 = walker.flat
	await _frames(30)
	_check(walker.flat == spot and walker.animation.current_animation == walker.idle, "a passer-by can stop for a while")

	main.player.position = City.SPAWN
	data.garage = [{"model": City.CARS[0], "tune": {}}]
	_check(drive.deliver(data.garage[0], City.SPAWN + Vector3(3, 0, 0), Vector3.BACK), "a garage car is brought out")
	var car: CharacterBody3D = drive._cars.back()
	drive.enter({"own": car})
	await _frames(60)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(8, 4, 1)
	wall.add_child(shape)
	wall.position = car.position + car.basis.z * 6.0 + Vector3(0, 1.5, 0)
	wall.rotation.y = car.rotation.y
	main.add_child(wall)
	drive.speed = 22.0
	await _frames(40)
	wall.queue_free()
	var dent: float = car.get_meta("damage", 0.0)
	_check(dent > 5.0 and data.garage[0].damage == dent, "a crash damages the car and its garage entry")
	drive.hurt(car, 90.0)
	await _frames(3)
	_check(drive._smoke.emitting and drive.condition(90.0) < 0.7 and drive.condition(0.0) == 1.0, "a wreck smokes and loses power")
	_check(drive.snapshot().damage == 90.0, "damage goes into the save")
	drive.speed = 0.0
	data.money = 1000.0
	main.tuning.open_shop()
	main.tuning.repair()
	_check(car.get_meta("damage") == 0.0 and data.money == 550.0 and not main.tuning._repair.visible, "the workshop repairs for a price")
	main.tuning.cancel()
	drive.hurt(car, 30.0)
	drive.leave()
	main.properties.store(car)
	await _frames(3)
	drive.deliver(data.garage[0], City.SPAWN + Vector3(3, 0, 0), Vector3.BACK)
	_check(drive._cars.back().get_meta("damage", 0.0) == 30.0, "a stored car comes back as it was")

	main.police.heat = 7
	main.capture(data)
	main.police.reset()
	main.restore(data)
	_check(main.police.heat == 7, "a loaded save keeps the wanted level")
	main.police.reset()
	var odd := {"heat": "muito"}
	Save._clean(odd)
	_check(odd.heat == 0.0, "a strange wanted level is cleared")


func _test_raid(main: Node) -> void:
	main.menu.new_game(2)
	await _frames(20)
	var data: Dictionary = main.menu.data
	data.turf.append("Maré")
	data.business["raid_Maré"] = data.play_time - 700.0
	await _frames(3)
	_check(main.raid == "Maré" and main.gangs.raiders.size() == 4 and main.gps.active, "a crew comes back for a turf")
	var money := int(data.money)
	for member in main.gangs.raiders:
		member.health = 0
		member.wait = 30.0
	await _frames(3)
	_check(main.raid == "" and int(data.money) == money + 500 and main.gangs.raiders.is_empty() and "Maré" in data.turf,
		"beating them keeps the turf and pays")
	data.business["raid_Maré"] = data.play_time - 700.0
	await _frames(3)
	main._raid_left = 0.0
	await _frames(3)
	_check(main.raid == "" and not "Maré" in data.turf and main.gangs.members.size() == 8, "ignoring them loses it")


func _frames(count: int) -> void:
	for n in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_failures += 1
