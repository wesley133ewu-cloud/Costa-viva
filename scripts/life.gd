extends Node3D
## Pedestrians and traffic recycled around the player.
# shortcut: straight lines only (no turning, no traffic lights); add a road graph when missions need routes.

const City := preload("res://scripts/city.gd")
const Hero := preload("res://scripts/hero_model.gd")

const PEOPLE := 14
const CARS := 12
const LANE := 3.5
const SIDEWALK := 8.8
const KEEP := 110.0
const SHIRTS: Array[String] = ["", "res://assets/characters/hero/gang_mare.png", "res://assets/characters/hero/gang_ladeira.png"]

var player: Node3D
var city: City
var people: Array[Dictionary] = []
var cars: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	var built := Hero.build("")
	var template: Node3D = built.node
	for i in PEOPLE:
		var model: Node3D = template.duplicate()
		# Not everyone is the same height or build.
		var girth := _rng.randf_range(0.9, 1.1)
		model.scale *= Vector3(girth, _rng.randf_range(0.93, 1.06), girth)
		var shirt := SHIRTS[i % SHIRTS.size()]
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.visibility_range_end = 70.0
			for surface in mesh.mesh.get_surface_count():
				var material := mesh.mesh.surface_get_material(surface)
				if shirt != "" and material.resource_name == "MI_Superhero_Male":
					var copy: StandardMaterial3D = material.duplicate()
					copy.albedo_texture = load(shirt)
					mesh.set_surface_override_material(surface, copy)
		add_child(model)
		people.append({"node": model, "way": Vector3.FORWARD, "speed": _rng.randf_range(1.1, 1.7),
			"animation": model.find_children("*", "AnimationPlayer", true, false)[0], "clip": built.clips.walk})
	template.free()
	for i in CARS:
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		var model := MeshInstance3D.new()
		var car_name: String = City.CARS[i % City.CARS.size()]
		model.mesh = city.car_mesh(car_name)
		body.add_child(model)
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.9, 1.5, 4.3)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position.y = 0.8
		body.add_child(collider)
		add_child(body)
		cars.append({"node": body, "name": car_name, "way": Vector3.FORWARD, "speed": _rng.randf_range(6.0, 9.0)})
	for person in people:
		_place(person, SIDEWALK, false, 8.0)
	for car in cars:
		_place(car, LANE, true, 15.0)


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
	for attempt in 30:
		var way := Vector3(1, 0, 0).rotated(Vector3.UP, _rng.randi() % 4 * PI / 2.0).round()
		var line := roundf((_rng.randf_range(-80, 80) + City.HALF
			+ (player.position.x if way.z != 0.0 else player.position.z)) / City.PITCH) * City.PITCH - City.HALF
		var along := _rng.randf_range(-80, 80) + (player.position.z if way.z != 0.0 else player.position.x)
		var at := Vector3(line, 0, along) if way.z != 0.0 else Vector3(along, 0, line)
		at += way.cross(Vector3.UP) * offset
		var free := not road_user or cars.all(func(c): return c == who or c.node.position.distance_to(at) > 10.0)
		if open_street(at, way) and at.distance_to(player.position) > closest and free:
			who.way = way
			node.position = at
			node.visible = true
			return
	node.visible = false
	node.position = Vector3(0, -100, 0)


func _physics_process(delta: float) -> void:
	for i in PEOPLE:
		var person := people[i]
		var node: Node3D = person.node
		var next: Vector3 = node.position + person.way * person.speed * delta
		if next.distance_to(player.position) > KEEP or not open_street(next, person.way):
			_place(person, SIDEWALK, false, 35.0)
			continue
		var middle_x := absf(fposmod(next.x + City.HALF + City.PITCH / 2.0, City.PITCH) - City.PITCH / 2.0)
		var middle_z := absf(fposmod(next.z + City.HALF + City.PITCH / 2.0, City.PITCH) - City.PITCH / 2.0)
		var on_road := minf(middle_x, middle_z) < City.ROAD / 2.0
		next.y = City.relief(next.x, next.z) + (0.0 if on_road else City.CURB)
		node.position = next
		node.rotation.y = atan2(person.way.x, person.way.z)
		var animation: AnimationPlayer = person.animation
		animation.active = next.distance_to(player.position) < 60.0
		if animation.current_animation != person.clip:
			animation.play(person.clip)
	for i in cars.size():
		var car := cars[i]
		var node: Node3D = car.node
		var way: Vector3 = car.way
		if _blocked(i):
			continue
		var next: Vector3 = node.position + way * car.speed * delta
		if next.distance_to(player.position) > KEEP or not open_street(next, way):
			_place(car, LANE, true, 45.0)
			continue
		next.y = City.relief(next.x, next.z)
		var front := next + way * 1.5
		var back := next - way * 1.5
		var pitch := atan2(City.relief(front.x, front.z) - City.relief(back.x, back.z), 3.0)
		node.transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.RIGHT, -pitch), next)


## Brakes for the player and for cars ahead. Crossing cars yield by index so they never deadlock.
func _blocked(index: int) -> bool:
	var at: Vector3 = cars[index].node.position
	var way: Vector3 = cars[index].way
	if _ahead(at, way, player.position, 8.0):
		return true
	for i in cars.size():
		if i != index and _ahead(at, way, cars[i].node.position, 7.0) and (cars[i].way == way or i < index):
			return true
	return false


static func _ahead(at: Vector3, way: Vector3, other: Vector3, reach: float) -> bool:
	var offset := other - at
	var distance := offset.dot(way)
	return distance > 0.0 and distance < reach and absf(offset.dot(way.cross(Vector3.UP))) < 2.4
