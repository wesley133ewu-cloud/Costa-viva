extends Node3D
## Pooled pedestrians on a sidewalk graph: walking, crossing on red, pausing, chatting,
## waiting for the bus, entering doors and reacting to the player.

signal door_used(at: Vector3)

const Humanoid := preload("res://scripts/character/humanoid.gd")
const City := preload("res://scripts/world/city.gd")
const MODELS: Array[String] = ["m2", "f1", "m3", "f2", "m1"]
const WALK_RADIUS := 16.2  # from the block centre: clear of buildings and lamp posts
const ANIMATE_DISTANCE := 45.0

enum {WALK, PAUSE, WAIT, ENTER, REACT, SIT}

var city
var traffic
var player: Node3D
var camera: Camera3D
var people: Array[Dictionary] = []
var _graph := {}  # Vector3 -> Array[Vector3]
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 11
	var r := WALK_RADIUS
	for i in City.BLOCKS:
		for j in City.BLOCKS:
			var c := City.block_center(i, j) + Vector3(0, City.CURB, 0)
			for x in [-r, r]:
				for z in [-r, r]:
					var here: Vector3 = c + Vector3(x, 0, z)
					_link(here, c + Vector3(-x, 0, z))
					_link(here, c + Vector3(x, 0, -z))
					# Crosswalks to the next block.
					if i + int(signf(x)) >= 0 and i + int(signf(x)) < City.BLOCKS:
						_link(here, here + Vector3(signf(x) * (City.PITCH - 2 * r), 0, 0))
					if j + int(signf(z)) >= 0 and j + int(signf(z)) < City.BLOCKS:
						_link(here, here + Vector3(0, 0, signf(z) * (City.PITCH - 2 * r)))


func _link(a: Vector3, b: Vector3) -> void:
	for pair in [[_key(a), _key(b)], [_key(b), _key(a)]]:
		if not _graph.has(pair[0]):
			_graph[pair[0]] = []
		if pair[1] not in _graph[pair[0]]:
			_graph[pair[0]].append(pair[1])


func _key(p: Vector3) -> Vector3:
	return p.snappedf(0.1)


func set_count(count: int) -> void:
	while people.size() > count:
		people.pop_back().node.queue_free()
	while people.size() < count:
		var node := Humanoid.new()
		add_child(node)
		node.setup(MODELS[people.size() % MODELS.size()])
		var person := {"node": node}
		people.append(person)
		_respawn(person, 8.0)


func _respawn(person: Dictionary, minimum: float) -> void:
	var origin := player.position
	var near := _graph.keys().filter(func(p: Vector3) -> bool:
		var d := p.distance_to(origin)
		return d > minimum and d < maxf(55.0, minimum + 25.0))
	if near.is_empty():
		near = _graph.keys()
	var start: Vector3 = near[_rng.randi() % near.size()]
	var next: Vector3 = _graph[start][_rng.randi() % _graph[start].size()]
	person.merge({"from": start, "to": next, "state": WALK, "timer": 0.0, "speed": _rng.randf_range(0.8, 1.5),
		"offset": _rng.randf_range(-0.45, 0.45)}, true)
	var node: Node3D = person.node
	node.visible = true
	# Keep to the sidewalk while crossing crosswalks: spawn only on block edges.
	node.position = start.lerp(next, _rng.randf()) if start.distance_to(next) > 20.0 else start
	person.action = "idle"
	var roll := _rng.randf()
	if roll < 0.14:
		_take_spot(person, city.seats, SIT, "sit")
	elif roll < 0.24:
		_take_spot(person, city.bus_stops, WAIT, "phone")
	elif roll < 0.30:
		_take_spot(person, city.vendor_spots, WAIT, "talk")
	elif roll < 0.46:
		_start_chat(person)
	_attach(person)


## Spots are [position, facing]; each holds one person.
func _take_spot(person: Dictionary, spots: Array, state: int, action: String) -> void:
	var free := spots.filter(func(s: Array) -> bool:
		return s[0].distance_to(player.position) < 60.0 and people.all(func(p: Dictionary) -> bool:
			return p == person or p.node.position.distance_to(s[0]) > 0.7))
	if free.is_empty():
		return
	var spot: Array = free[_rng.randi() % free.size()]
	person.node.position = spot[0]
	_face(person.node, spot[1], 1.0)
	person.state = state
	person.action = action
	person.timer = _rng.randf_range(30.0, 90.0)


## Re-links a person to the nearest sidewalk leg, so walking away never cuts through a block.
func _attach(person: Dictionary) -> void:
	var at: Vector3 = person.node.position
	var best := INF
	for a: Vector3 in _graph:
		if a.distance_squared_to(at) > 1600.0:
			continue
		for b: Vector3 in _graph[a]:
			var d := Geometry3D.get_closest_point_to_segment(at, a, b).distance_to(at)
			if d < best:
				best = d
				person.from = a
				person.to = b


func _start_chat(person: Dictionary) -> void:
	for other in people:
		if other != person and other.get("state") == WALK and other.node.position.distance_to(player.position) > 25.0:
			var node: Node3D = person.node
			var corner: Vector3 = person.from
			node.position = corner + Vector3(-0.45, 0, -0.45)
			other.node.position = corner + Vector3(0.45, 0, 0.45)
			var toward: Vector3 = (other.node.position - node.position).normalized()
			_face(node, toward, 1.0)
			_face(other.node, -toward, 1.0)
			var duration := _rng.randf_range(15.0, 40.0)
			for one in [person, other]:
				one.state = WAIT
				one.action = "talk"
				one.timer = duration
			_attach(other)
			return


func _face(node: Node3D, direction: Vector3, weight: float) -> void:
	node.rotation.y = lerp_angle(node.rotation.y, atan2(-direction.x, -direction.z), weight)


func _crossing_blocked(person: Dictionary) -> bool:
	var leg: Vector3 = person.to - person.from
	if leg.length() > 20.0:
		return false
	var road_axis := 0 if absf(leg.x) > absf(leg.z) else 1
	var flat: Vector3 = person.node.position - person.from
	# Only wait at the kerb, never in the middle of the road.
	return flat.length() < 1.6 and traffic.light(road_axis) != traffic.RED


func _physics_process(delta: float) -> void:
	for person in people:
		_update(person, delta)


func _update(person: Dictionary, delta: float) -> void:
	var node: Humanoid = person.node
	var distance := node.position.distance_to(player.position)
	if distance > 75.0:
		_respawn(person, 30.0)
		return
	# Only animate what the camera can actually see.
	node.player.active = distance < 6.0 or distance < ANIMATE_DISTANCE and camera.is_position_in_frustum(node.position + Vector3.UP)
	person.timer -= delta
	if distance < 1.3 and person.state != REACT and person.state != SIT:
		person.resume = person.state if person.state != PAUSE else WALK
		person.state = REACT
		person.timer = 1.2
	var moving := 0.0
	match person.state:
		REACT:
			_face(node, (player.position - node.position).normalized(), delta * 6.0)
			# Step aside so the player is never boxed in.
			var away := node.position - player.position
			away.y = 0
			if away.length() < 0.8:
				node.position += away.normalized() * delta
			if person.timer <= 0.0 and distance >= 1.3:
				person.state = person.resume
		PAUSE, WAIT, SIT:
			if person.timer <= 0.0:
				person.state = WALK
				person.action = "idle"
				_attach(person)
		ENTER:
			var offset: Vector3 = person.door - node.position
			offset.y = 0
			if offset.length() < 0.2:
				door_used.emit(person.door)
				_respawn(person, 30.0)
				return
			moving = person.speed
			node.position += offset.normalized() * moving * delta
			_face(node, offset.normalized(), delta * 8.0)
		WALK:
			var along: Vector3 = (person.to - person.from).normalized()
			var goal: Vector3 = person.to + along.cross(Vector3.UP) * person.offset
			var offset := goal - node.position
			offset.y = 0
			if offset.length() < 0.5:
				_next_leg(person)
			elif not _crossing_blocked(person):
				var direction := offset.normalized()
				for other in people:
					if other != person:
						var apart: Vector3 = node.position - other.node.position
						if apart.length() < 0.8 and apart.length() > 0.01:
							direction = (direction + apart.normalized() * 0.7).normalized()
				moving = person.speed
				node.position += direction * moving * delta
				_face(node, direction, delta * 8.0)
				if _rng.randf() < delta * 0.02:
					person.state = PAUSE
					person.action = "phone" if _rng.randf() < 0.5 else "idle"
					person.timer = _rng.randf_range(2.0, 7.0)
				elif _rng.randf() < delta * 0.25:
					_try_door(person)
	var on_road := fposmod(node.position.x, City.PITCH) < 6.0 or fposmod(node.position.x, City.PITCH) > City.PITCH - 6.0 \
		or fposmod(node.position.z, City.PITCH) < 6.0 or fposmod(node.position.z, City.PITCH) > City.PITCH - 6.0
	node.position.y = 0.0 if on_road and person.state != SIT else City.CURB
	if node.player.active:
		node.animate(moving, true, person.action)


func _next_leg(person: Dictionary) -> void:
	var options: Array = _graph[person.to].duplicate()
	if options.size() > 1:
		options.erase(person.from)
	person.from = person.to
	person.to = options[_rng.randi() % options.size()]


## Doors sit 1.7 m in from the walking line, so a straight step never crosses a wall.
func _try_door(person: Dictionary) -> void:
	var position: Vector3 = person.node.position
	for door in city.doors:
		if position.distance_to(door) < 2.3:
			person.door = door
			person.state = ENTER
			return
