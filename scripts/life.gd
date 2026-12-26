extends Node3D
## Pedestrians and traffic recycled around the player.
# shortcut: pedestrians walk straight lines and do not go into buildings.

signal honked

const City := preload("res://scripts/city.gd")
const Hero := preload("res://scripts/hero_model.gd")
const Roads := preload("res://scripts/roads.gd")
const Look := preload("res://scripts/look.gd")

const STOP := 9.5 # Meters before the middle of a crossing.

const PEOPLE := 14
const CARS := 12
const LANE := 3.5
const SIDEWALK := 8.8
const KEEP := 110.0
const CLOSE := 45.0 # Traffic nearer than this has wheels that turn.
const SEEN := 60.0 # Passers-by are drawn up to here, and animated a little further.
# Outfit, hair and hair colour of the passers-by.
const LOOKS := [["", "curto", "castanho"], ["praia", "", ""], ["social", "curto", "preto"], ["noite", "black", "preto"],
	["atleta", "", ""], ["rubro", "curto", "loiro"], ["praia", "black", "castanho"], ["social", "", ""], ["", "curto", "ruivo"]]

var player: Node3D
var city: City
var people: Array[Dictionary] = []
var cars: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var time := 0.0
var night := false
var blockers: Array[Node3D] = [] # Other cars the traffic waits behind.
var _lamps: Array[StandardMaterial3D] = []


func _ready() -> void:
	_rng.seed = 7
	var built := Hero.build("")
	var template: Node3D = built.node
	for i in PEOPLE:
		var model: Node3D = template.duplicate()
		# Not everyone is the same height or build.
		var girth := _rng.randf_range(0.9, 1.1)
		model.scale *= Vector3(girth, _rng.randf_range(0.93, 1.06), girth)
		add_child(model)
		var look: Array = LOOKS[i % LOOKS.size()]
		Look.apply(model, look[0], look[1], look[2])
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.visibility_range_end = SEEN
		people.append({"node": model, "way": Vector3.FORWARD, "speed": _rng.randf_range(1.1, 1.7),
			"animation": model.find_children("*", "AnimationPlayer", true, false)[0], "clip": built.clips.walk,
			"run": built.clips.get("run", built.clips.walk), "idle": built.clips.idle, "panic": 0.0, "down": 0.0, "rest": 0.0})
	template.free()
	for i in CARS:
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		var car_name: String = City.CARS[i % City.CARS.size()]
		var far := MeshInstance3D.new()
		far.mesh = city.car_mesh(car_name)
		far.visibility_range_begin = CLOSE
		body.add_child(far)
		var split := city.car_split(car_name)
		var near := MeshInstance3D.new()
		near.mesh = split.body
		near.visibility_range_end = CLOSE
		body.add_child(near)
		var axles: Array[MeshInstance3D] = []
		for part: Dictionary in split.axles:
			var axle := MeshInstance3D.new()
			axle.mesh = part.mesh
			axle.position = part.at
			axle.visibility_range_end = CLOSE
			body.add_child(axle)
			axles.append(axle)
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.9, 1.5, 4.3)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position.y = 0.8
		body.add_child(collider)
		var lights := _car_lights()
		body.add_child(lights)
		add_child(body)
		cars.append({"lights": lights, "node": body, "name": car_name, "way": Vector3.FORWARD, "speed": _rng.randf_range(6.0, 9.0),
			"axles": axles, "spin": 0.0, "honked": false})
	for person in people:
		_place(person, SIDEWALK, false, 8.0)
	for car in cars:
		_place_car(car, 15.0)
	_build_lights()


static func _on_road(at: Vector3) -> bool:
	var middle_x := absf(fposmod(at.x + City.HALF + City.PITCH / 2.0, City.PITCH) - City.PITCH / 2.0)
	var middle_z := absf(fposmod(at.z + City.HALF + City.PITCH / 2.0, City.PITCH) - City.PITCH / 2.0)
	return minf(middle_x, middle_z) < City.ROAD / 2.0


## Anyone close runs away from a punch or a speeding car.
func scare(origin: Vector3, radius := 14.0) -> void:
	for person in people:
		var node: Node3D = person.node
		if node.position.distance_to(origin) < radius:
			if person.way.dot(node.position - origin) < 0.0:
				person.way = -person.way
			person.panic = 4.0
			person.rest = 0.0


## A punch or a bumper: whoever is in reach goes down, and later gets up and runs.
func knock(origin: Vector3, forward: Vector3, reach: float) -> bool:
	for person in people:
		var offset: Vector3 = person.node.position - origin
		if person.down > 0.0 or offset.length() > reach or absf(offset.y) > 1.5:
			continue
		if offset.length() > 0.5 and forward.dot(offset.normalized()) < 0.4:
			continue
		person.down = 7.0
		person.animation.active = true
		person.animation.play("Death01", 0.1)
		return true
	return false


## Two headlamps and two tail lamps, drawn only at night.
func _car_lights() -> Node3D:
	var root := Node3D.new()
	for end in [[2.2, Color(1.0, 0.95, 0.75)], [-2.2, Color(1.0, 0.15, 0.1)]]:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = end[1]
		var box := BoxMesh.new()
		box.size = Vector3(0.28, 0.14, 0.06)
		box.material = material
		for x in [-0.62, 0.62]:
			var lamp := MeshInstance3D.new()
			lamp.mesh = box
			lamp.position = Vector3(x, 0.68, end[0])
			lamp.visibility_range_end = 100.0
			root.add_child(lamp)
	return root


## True when `at`, on a street, is inside the grid and clear of hills, stadium and overpass.
static func open_street(at: Vector3, way: Vector3) -> bool:
	if absf(at.x) > City.HALF or absf(at.z) > City.HALF:
		return false
	if absf(way.z) > 0.5 and absf(at.x - City.OVERPASS_X) < 10.0:
		return false
	var side := way.cross(Vector3.UP) * 14.0
	for point in [at + side, at - side]:
		var block := Vector3((floorf((point.x + City.HALF) / City.PITCH) + 0.5) * City.PITCH - City.HALF, 0,
			(floorf((point.z + City.HALF) / City.PITCH) + 0.5) * City.PITCH - City.HALF)
		if City._replaced(block):
			return false
	return true


## Puts someone on a street near the player, `offset` from its middle, on the right-hand side.
func _place(who: Dictionary, offset: float, road_user: bool, closest: float) -> void:
	var node: Node3D = who.node
	var centre := City.unbend(Vector2(player.position.x, player.position.z))
	for attempt in 30:
		var way := Vector3(1, 0, 0).rotated(Vector3.UP, _rng.randi() % 4 * PI / 2.0).round()
		var line := roundf((_rng.randf_range(-80, 80) + City.HALF
			+ (centre.x if way.z != 0.0 else centre.y)) / City.PITCH) * City.PITCH - City.HALF
		var along := _rng.randf_range(-80, 80) + (centre.y if way.z != 0.0 else centre.x)
		var at := Vector3(line, 0, along) if way.z != 0.0 else Vector3(along, 0, line)
		at += way.cross(Vector3.UP) * offset
		var free := not road_user or cars.all(func(c): return c == who or c.node.position.distance_to(at) > 10.0)
		if open_street(at, way) and at.distance_to(player.position) > closest and free:
			who.way = way
			who.flat = at
			node.position = City._lifted(at)
			node.visible = true
			return
	node.visible = false
	node.position = Vector3(0, -100, 0)


func _physics_process(delta: float) -> void:
	for i in PEOPLE:
		var person := people[i]
		var node: Node3D = person.node
		# Set before any early exit: an unanimated body seen from afar stands with open arms.
		# The camera sits behind the player, so this reaches past the drawing distance.
		person.animation.active = node.position.distance_to(player.position) < SEEN + 10.0
		if person.down > 0.0:
			person.down -= delta
			person.panic = 4.0
			continue
		person.panic = maxf(person.panic - delta, 0.0)
		var scared: bool = person.panic > 0.0
		# Now and then someone stops for a while.
		if person.rest > 0.0 and not scared:
			person.rest -= delta
			if node.position.distance_to(player.position) > KEEP:
				person.rest = 0.0
			else:
				if person.animation.current_animation != person.idle:
					person.animation.play(person.idle, 0.3)
				continue
		var next: Vector3 = person.flat + person.way * person.speed * (2.8 if scared else 1.0) * delta
		if next.distance_to(player.position) > KEEP or not open_street(next, person.way):
			_place(person, SIDEWALK, false, 35.0)
			continue
		var on_road := _on_road(next)
		# Wait on the curb while the crossing street has the right of way.
		if on_road and not scared and not _on_road(person.flat) and Roads.light(time, 1 if absf(person.way.z) > 0.5 else 0) != "red":
			if person.animation.current_animation != person.idle:
				person.animation.play(person.idle, 0.2)
			continue
		next.y = 0.0 if on_road else City.CURB
		person.flat = next
		if not on_road and not scared and _rng.randf() < delta * 0.03:
			person.rest = _rng.randf_range(2.0, 7.0)
		node.position = City._lifted(next)
		node.rotation.y = City.turned(next, atan2(person.way.x, person.way.z))
		var animation: AnimationPlayer = person.animation
		var clip: String = person.run if scared else person.clip
		if animation.current_animation != clip:
			animation.play(clip, 0.2)
	time += delta
	for axis in 2:
		var state := Roads.light(time, axis)
		_lamps[axis].albedo_color = Color("2ee060") if state == "green" else (Color("f2c21a") if state == "yellow" else Color("e0352b"))
	var dark: bool = _lamps.size() > 0 and night
	for i in cars.size():
		cars[i].lights.visible = dark
		_drive_car(i, delta)


## Right-hand lane position `distance` meters along the street from `a` to `b`.
static func lane_flat(a: Vector2i, b: Vector2i, distance: float) -> Vector3:
	var way := Vector2(b - a)
	var at := Roads.node_position(a) + way * distance + way.orthogonal() * -LANE
	return Vector3(at.x, 0.0, at.y)


func _place_car(car: Dictionary, closest: float) -> void:
	var node: Node3D = car.node
	var near := Vector2i(((City.unbend(Vector2(player.position.x, player.position.z)) + Vector2.ONE * City.HALF) / City.PITCH).round())
	for attempt in 30:
		var a := near + Vector2i(_rng.randi_range(-1, 1), _rng.randi_range(-1, 1))
		a = a.clamp(Vector2i.ZERO, Vector2i.ONE * City.BLOCKS)
		var options := Roads.neighbours(a)
		if options.is_empty():
			continue
		var b := options[_rng.randi() % options.size()]
		var along := _rng.randf_range(STOP, City.PITCH - STOP - 1.0)
		var flat := lane_flat(a, b, along)
		var at := City._lifted(flat)
		var free := cars.all(func(c): return c == car or c.node.position.distance_to(at) > 10.0)
		if free and at.distance_to(player.position) > closest and at.distance_to(player.position) < KEEP:
			car.from = a
			car.to = b
			car.along = along
			car.turn = []
			car.stuck = 0.0
			car.flat = flat
			node.position = at
			node.rotation.y = City.turned(flat, atan2(b.x - a.x, b.y - a.y))
			node.visible = true
			return
	car.from = Vector2i.ZERO
	car.to = Vector2i.RIGHT
	car.along = 0.0
	car.turn = []
	car.stuck = 0.0
	node.visible = false
	node.position = Vector3(0, -100, 0)


## Follows the lane, waits at red lights and turns along a curve at crossings.
func _drive_car(index: int, delta: float) -> void:
	var car := cars[index]
	var node: Node3D = car.node
	if not node.visible or node.position.distance_to(player.position) > KEEP or car.stuck > 8.0:
		_place_car(car, 45.0)
		return
	if _blocked(index):
		car.stuck += delta
		# The driver loses patience with whoever stands in the way, once per stop.
		if car.stuck > 1.5 and not car.honked and node.position.distance_to(player.position) < 9.0:
			car.honked = true
			honked.emit()
		return
	car.stuck = 0.0
	car.honked = false
	var step: float = car.speed * delta
	var next: Vector3
	if car.turn.is_empty():
		var along: float = car.along + step
		var line := City.PITCH - STOP
		var axis := 0 if car.from.x == car.to.x else 1
		if car.along <= line and along >= line:
			if Roads.light(time, axis) != "green":
				car.along = line
				return
			var options := Roads.neighbours(car.to)
			if options.size() > 1:
				options.erase(car.from)
			var after := options[_rng.randi() % options.size()]
			var start := lane_flat(car.from, car.to, line)
			var end := lane_flat(car.to, after, STOP)
			var into := Vector3(car.to.x - car.from.x, 0, car.to.y - car.from.y)
			var out := Vector3(after.x - car.to.x, 0, after.y - car.to.y)
			var corner := (start + end) / 2.0 if absf(into.dot(out)) > 0.5 else start + into * (end - start).dot(into)
			if into.dot(out) < -0.5:
				corner = start + into * 9.0
			for n in range(1, 9):
				var t := n / 8.0
				car.turn.append(start.lerp(corner, t).lerp(corner.lerp(end, t), t))
			car.from = car.to
			car.to = after
			car.along = STOP
			return
		car.along = along
		next = lane_flat(car.from, car.to, along)
	else:
		next = car.flat.move_toward(car.turn[0], step)
		if next.is_equal_approx(car.turn[0]):
			car.turn.pop_front()
	car.flat = next
	next = City._lifted(next)
	var moved := next - node.position
	var yaw := atan2(moved.x, moved.z) if Vector2(moved.x, moved.z).length() > 0.001 else node.rotation.y
	var pitch := atan2(moved.y, Vector2(moved.x, moved.z).length()) if moved.length() > 0.001 else 0.0
	node.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch), next)
	if next.distance_to(player.position) < CLOSE + 20.0:
		car.spin = fmod(car.spin + moved.length() / 0.3, TAU)
		for axle: MeshInstance3D in car.axles:
			axle.rotation.x = car.spin


## Brakes for the player and for cars ahead. Crossing cars yield by index so they never deadlock.
func _blocked(index: int) -> bool:
	var node: Node3D = cars[index].node
	var at := node.position
	var way := Vector3(node.basis.z.x, 0, node.basis.z.z).normalized()
	if _ahead(at, way, player.position, 8.0):
		return true
	for blocker in blockers:
		if _ahead(at, way, blocker.position, 7.0) and way.dot(blocker.basis.z) > 0.7:
			return true
	for i in cars.size():
		var other: Node3D = cars[i].node
		if i != index and _ahead(at, way, other.position, 7.0) and (way.dot(other.basis.z) > 0.7 or i < index):
			return true
	return false


## One lamp per approach on every crossing; north-south and east-west each share a material.
func _build_lights() -> void:
	var pole := BoxMesh.new()
	pole.size = Vector3(0.16, 4.2, 0.16)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("24262a")
	pole.material = dark
	var poles: Array[Transform3D] = []
	var heads: Array[Array] = [[], []]
	for y in Roads.SIZE:
		for x in Roads.SIZE:
			var node := Vector2i(x, y)
			for other in Roads.neighbours(node):
				var into := Vector2(node - other)
				var at := Roads.node_position(node) - into * (City.ROAD / 2.0 + 0.6) - into.orthogonal() * (City.ROAD / 2.0 + 0.5)
				var base := City._lifted(Vector3(at.x, 0, at.y))
				poles.append(Transform3D(Basis(), base + Vector3(0, 2.1, 0)))
				heads[0 if node.x == other.x else 1].append(Transform3D(Basis(), base + Vector3(0, 4.4, 0)))
	_many(pole, poles)
	for axis in 2:
		var lamp := BoxMesh.new()
		lamp.size = Vector3(0.42, 0.6, 0.42)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lamp.material = material
		_lamps.append(material)
		_many(lamp, heads[axis])


func _many(mesh: Mesh, places: Array) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, places[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


static func _ahead(at: Vector3, way: Vector3, other: Vector3, reach: float) -> bool:
	var offset := other - at
	var distance := offset.dot(way)
	return distance > 0.0 and distance < reach and absf(offset.dot(way.cross(Vector3.UP))) < 2.4
