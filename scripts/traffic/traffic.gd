extends Node3D
## Right-hand traffic on the avenue grid with synchronized traffic lights and car following.

const Car := preload("res://scripts/traffic/car.gd")
const CarMesh := preload("res://scripts/traffic/car_mesh.gd")

const LANE := 3.0
const STOP := 12.0  # distance from the intersection centre where a car's centre stops
const NODES := 6
const GREEN := 10.0
const YELLOW := 2.0
const CLEAR := 2.0
const PHASE := GREEN + YELLOW + CLEAR

enum {RED, AMBER, GO}

var mats
var player: Node3D
var cars: Array[Car] = []
## Parked or player-owned cars, no AI.
var idle: Array[Car] = []
var _horn := AudioStreamPlayer3D.new()
var _horn_wait := 0.0
var clock := 0.0
var forced_red := false
var engine_stream: AudioStream
var _routes := {}
var _rng := RandomNumberGenerator.new()


static func node_position(n: Vector2i) -> Vector3:
	return Vector3((n.x - 2.5) * 48.0, 0, (n.y - 2.5) * 48.0)


## axis 0: cars moving along Z. axis 1: along X.
func light(axis: int) -> int:
	if forced_red:
		return RED
	var t := fmod(clock + PHASE * axis, PHASE * 2.0)
	if t < GREEN:
		return GO
	return AMBER if t < GREEN + YELLOW else RED


func set_count(count: int) -> void:
	while cars.size() > count:
		var car: Car = cars.pop_back()
		_routes.erase(car)
		car.queue_free()
	var tries := 0
	while cars.size() < count and tries < 300:
		tries += 1
		var car := Car.new()
		var route := _random_route()
		if not _free_spot(route.from_point, 12.0):
			car.free()
			continue
		car.setup(mats, _rng.randi() % CarMesh.TYPES.size(), _rng.randi() % CarMesh.COLORS.size())
		add_child(car)
		if engine_stream:
			car.engine.stream = engine_stream
			car.engine.play(_rng.randf())
		cars.append(car)
		_routes[car] = route
		_place(car, route.from_point, route.heading)


func _ready() -> void:
	_horn.stream = load("res://assets/audio/horn.wav")
	_horn.max_distance = 40.0
	_horn.volume_db = -6.0
	add_child(_horn)


func add_parked(at: Vector3, angle: float, type: int, color: int) -> Car:
	var car := Car.new()
	car.setup(mats, type, color)
	add_child(car)
	car.position = at
	car.rotation.y = angle
	if engine_stream:
		car.engine.stream = engine_stream
	idle.append(car)
	return car


## Takes a car away from the AI so the player can drive it.
func claim(car: Car) -> void:
	cars.erase(car)
	_routes.erase(car)
	if car not in idle:
		idle.append(car)


func _free_spot(at: Vector3, radius: float) -> bool:
	if player and player.position.distance_to(at) < radius:
		return false
	return cars.all(func(c: Car) -> bool: return c.position.distance_to(at) > radius)


func _place(car: Car, at: Vector3, heading: Vector3) -> void:
	car.position = at
	car.rotation.y = atan2(-heading.x, -heading.z)


func _neighbours(n: Vector2i) -> Array:
	var result := []
	for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var next: Vector2i = n + step
		if next.x >= 0 and next.x < NODES and next.y >= 0 and next.y < NODES:
			result.append(next)
	return result


func _segment(a: Vector2i, b: Vector2i) -> Dictionary:
	var heading := (node_position(b) - node_position(a)).normalized()
	var right := heading.cross(Vector3.UP)
	return {"a": a, "b": b, "heading": heading, "turning": false, "t": 0.0, "stuck": 0.0, "cruise": _rng.randf_range(6.0, 10.5),
		"from_point": node_position(a) + heading * STOP + right * LANE,
		"to_point": node_position(b) - heading * STOP + right * LANE}


func _random_route() -> Dictionary:
	var a := Vector2i(_rng.randi() % NODES, _rng.randi() % NODES)
	var options := _neighbours(a)
	var route := _segment(a, options[_rng.randi() % options.size()])
	var t := _rng.randf()
	route.from_point = route.from_point.lerp(route.to_point, t * 0.8)
	return route


func _start_turn(route: Dictionary) -> void:
	var options := _neighbours(route.b)
	options.erase(route.a)
	var next := _segment(route.b, options[_rng.randi() % options.size()])
	var p0: Vector3 = route.to_point
	var p2: Vector3 = next.from_point
	var control := (p0 + p2) / 2.0
	if absf(next.heading.dot(route.heading)) < 0.5:
		control = node_position(route.b) + route.heading.cross(Vector3.UP) * LANE + next.heading.cross(Vector3.UP) * LANE
	route.turning = true
	route.t = 0.0
	route.curve = [p0, control, p2]
	route.length = p0.distance_to(control) * 0.5 + control.distance_to(p2) * 0.5 + p0.distance_to(p2) * 0.5
	route.next = next


func _physics_process(delta: float) -> void:
	clock += delta
	for axis in 2:
		var state := light(axis)
		for lens in 3:
			mats.signals[axis][lens].emission_energy_multiplier = 2.5 if lens == 2 - state else 0.0
	_horn_wait -= delta
	for car in cars:
		_drive(car, delta)


## Free bumper-to-bumper distance ahead, considering every car and the player.
func _gap(car: Car, forward: Vector3) -> Array:
	var gap := 100.0
	var by_player := false
	var others: Array = [player] if player and not player.vehicle else []
	others.append_array(cars)
	others.append_array(idle)
	for other in others:
		if other == car:
			continue
		var offset: Vector3 = other.position - car.position
		var ahead := offset.dot(forward)
		if ahead <= 0.0 or (offset - forward * ahead).length() > (1.9 if other != player else 1.6):
			continue
		var bumper: float = ahead - car.length() / 2 - (0.3 if other == player else other.length() / 2)
		if bumper < gap:
			gap = bumper
			by_player = other == player or other == player.vehicle
	return [gap, by_player]


func _drive(car: Car, delta: float) -> void:
	var route: Dictionary = _routes[car]
	var forward := -car.basis.z
	var target: float = route.cruise
	var remaining := 100.0
	if route.turning:
		target = 4.5
	else:
		remaining = (route.to_point - car.position).dot(route.heading) - maxf(0.0, car.length() - 4.8) / 2
		target = minf(target, 4.0 + maxf(0.0, remaining - 4.0) * 0.4)
		var state := light(0 if absf(route.heading.z) > 0.5 else 1)
		var braking := car.speed * car.speed / 14.0
		if state == RED and remaining > -0.5 or state == AMBER and remaining > braking + 1.0:
			target = minf(target, sqrt(maxf(0.0, remaining - 0.2) * 8.0))
	var ahead := _gap(car, forward)
	var gap: float = ahead[0]
	var blocked := gap < 2.5
	target = minf(target, maxf(0.0, gap - 1.5) * 1.2)
	if ahead[1] and blocked and car.speed < 0.3 and _horn_wait <= 0.0:
		_horn_wait = 5.0
		_horn.position = car.position
		_horn.play()
	# Two cars turning across each other could wait forever; after a while one creeps through.
	route.stuck = route.stuck + delta if blocked and car.speed < 0.3 else 0.0
	if route.stuck > 8.0 and gap > 0.5 and not ahead[1]:
		target = 2.0
	var speed := move_toward(car.speed, target, (8.0 if target < car.speed else 3.0) * delta)
	var step := speed * delta
	var steer := 0.0
	if route.turning:
		route.t = minf(1.0, route.t + step / route.length)
		var c: Array = route.curve
		var at: Vector3 = c[0].lerp(c[1], route.t).lerp(c[1].lerp(c[2], route.t), route.t)
		var tangent: Vector3 = (c[1] - c[0]).lerp(c[2] - c[1], route.t).normalized()
		steer = clampf(forward.signed_angle_to(tangent, Vector3.UP) * 6.0, -0.5, 0.5)
		_place(car, at, tangent)
		if route.t >= 1.0:
			var next: Dictionary = route.next
			next.cruise = route.cruise
			_routes[car] = next
	else:
		car.position += route.heading * minf(step, maxf(0.0, remaining))
		if remaining <= step + 0.05 and light(0 if absf(route.heading.z) > 0.5 else 1) != RED:
			_start_turn(route)
	car.advance(speed, steer, delta)
