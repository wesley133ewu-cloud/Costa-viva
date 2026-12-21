extends SceneTree
## godot --headless --fixed-fps 60 --path . -s test/smoke_test.gd

var _failures := 0
var main: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	var loading: Node = load("res://scenes/loading.tscn").instantiate()
	root.add_child(loading)
	for i in 600:
		await process_frame
		if loading.game and loading.game.controls.enabled:
			break
	_check(loading.game != null and loading.game.controls.enabled, "loading screen hands over to the game")
	loading.free()
	var scaler = load("res://scripts/core/frame_rate.gd")
	_check(scaler.next_scale(0.75, 30.0, 0.75) < 0.75, "low FPS lowers resolution")
	_check(scaler.next_scale(0.45, 10.0, 0.75) >= 0.45, "resolution has a floor")
	_check(scaler.next_scale(0.75, 60.0, 0.75) <= 0.75, "resolution respects the preset ceiling")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(90)
	_check(main.city.is_loaded, "all blocks loaded progressively")
	_check(main.player.is_on_floor(), "player stands on the ground")
	_check(main.pedestrians.people.size() == main.config.preset().peds, "pedestrian pool filled")
	_check(main.traffic.cars.size() == main.config.preset().cars, "car pool filled (%d)" % main.traffic.cars.size())
	var animations: AnimationPlayer = main.player.model.player
	_check(animations.has_animation("idle") and animations.has_animation("walk") and animations.has_animation("run"), "player has idle, walk and run clips")
	_check(main.player.model.clip_speed.walk > 0.5, "walk speed measured: %s" % main.player.model.clip_speed)

	var start: Vector3 = main.player.position
	main.controls._stick = Vector2(0, -1)
	await _frames(120)
	_check(main.player.position.z < start.z - 2.5, "stick up walks forward")
	_check(animations.current_animation == "walk", "walking plays the walk clip")
	main.controls._run = true
	await _frames(40)
	_check(animations.current_animation == "run", "running plays the run clip")
	main.controls._run = false
	main.controls._jump = true
	await _frames(10)
	_check(main.player.position.y > 0.4, "jump leaves the ground")
	main.controls._stick = Vector2.ZERO
	await _frames(90)

	main.player.position = City.SPAWN
	main.controls._stick = Vector2(-1, 0)
	await _frames(300)
	_check(main.player.position.x > 9.0, "building wall stops the player")
	main.controls._stick = Vector2(1, 0)
	await _frames(200)
	_check(main.player.position.x > 19.0, "player steps off the curb onto the road")
	main.controls._stick = Vector2(-1, 0)
	await _frames(170)
	_check(main.player.position.x < 17.5 and main.player.position.y > 0.08, "player climbs the curb")
	main.controls._stick = Vector2.ZERO

	var car_start: Array = main.traffic.cars.map(func(c): return c.position)
	var person_start: Array = main.pedestrians.people.map(func(p): return p.node.position)
	var inside := 0
	var overlaps := 0
	var off_road := 0
	var travelled := {}
	for second in 60:
		await _frames(60)
		var cars: Array = main.traffic.cars
		for i in cars.size():
			travelled[i] = travelled.get(i, 0.0) + cars[i].speed
			var p: Vector3 = cars[i].position
			var to_road := func(v: float) -> float: return absf(fposmod(v, 48.0) - 24.0)
			if minf(to_road.call(p.x + 48.0), to_road.call(p.z + 48.0)) > 9.0 and minf(to_road.call(p.x), to_road.call(p.z)) > 9.0:
				off_road += 1
			for j in range(i + 1, cars.size()):
				if cars[i].position.distance_to(cars[j].position) < 2.0:
					overlaps += 1
		for person in main.pedestrians.people:
			var at: Vector3 = person.node.position
			for rect in main.city.building_rects:
				if rect.grow(-0.2).has_point(Vector2(at.x, at.z)):
					inside += 1
	var moving_cars := 0
	for key in travelled:
		if travelled[key] > 20.0:
			moving_cars += 1
	_check(moving_cars >= main.traffic.cars.size() - 1, "cars keep circulating (%d of %d)" % [moving_cars, main.traffic.cars.size()])
	_check(overlaps <= 2, "cars keep their distance (overlap samples: %d)" % overlaps)
	_check(inside == 0, "pedestrians stay out of buildings (%d)" % inside)
	var walked := 0
	for i in person_start.size():
		if main.pedestrians.people[i].node.position.distance_to(person_start[i]) > 2.0:
			walked += 1
	_check(walked >= person_start.size() / 2, "pedestrians walk around (%d of %d)" % [walked, person_start.size()])

	main.traffic.forced_red = true
	await _frames(60 * 14)
	var turning: int = main.traffic._routes.values().filter(func(r): return r.turning).size()
	var stopped: int = main.traffic.cars.filter(func(c): return c.speed < 0.5).size()
	_check(turning == 0 and stopped >= main.traffic.cars.size() - 1, "cars stop at red lights (%d stopped, %d turning)" % [stopped, turning])
	main.traffic.forced_red = false

	_check(main.traffic.idle.size() > 3, "parked cars exist (%d)" % main.traffic.idle.size())
	main.player.position = City.SPAWN + Vector3(1.6, 0, -5.0)
	await _frames(20)
	_check(main.controls.action == "ENTRAR", "enter button appears next to a car")
	main.vehicles.toggle()
	_check(main.player.vehicle != null and main.controls.driving, "player enters the car")
	var car_at: Vector3 = main.player.position
	main.controls._stick = Vector2(0, -1)
	await _frames(90)
	_check(main.player.position.distance_to(car_at) > 4.0, "car drives (%.1f m)" % main.player.position.distance_to(car_at))
	main.controls._stick = Vector2.ZERO
	await _frames(240)
	main.vehicles.toggle()
	await _frames(30)
	_check(main.player.vehicle == null and main.player.is_on_floor(), "player leaves the car")

	var money: int = main.config.money
	_check(main.missions.target != Vector3.ZERO, "a delivery is active")
	main.player.position = main.missions.target + Vector3(0, 0.3, 0)
	await _frames(5)
	_check(main.config.money > money, "delivery pays (R$ %d)" % main.config.money)

	for q in 3:
		main.config.set_value("quality", q)
		await _frames(5)
		_check(main.pedestrians.people.size() == main.config.preset().peds, "preset %s applies" % main.config.preset().name)
	for mode in [2, 3]:
		main.config.set_value("time_mode", mode)
		await _frames(40)
	_check(main.day_night.night > 0.9, "night falls")

	print("FAILED: %d" % _failures if _failures else "ALL OK")
	quit(1 if _failures else 0)


const City := preload("res://scripts/world/city.gd")


func _frames(count: int) -> void:
	for n in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_failures += 1
