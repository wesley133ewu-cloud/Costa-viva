extends Node3D
## Wanted level: witnessed crimes, patrol cars on the streets, officers on foot and arrests.
# shortcut: police cars cannot be taken and officers carry no guns; add both with the combat stage.

signal busted

const City := preload("res://scripts/city.gd")
const Countryside := preload("res://scripts/countryside.gd")
const Roads := preload("res://scripts/roads.gd")
const CarModel := preload("res://scripts/car_model.gd")
const Hero := preload("res://scripts/hero_model.gd")
const Life := preload("res://scripts/life.gd")

const UNIFORM := "res://assets/characters/hero/npc_police.png"
const THRESHOLDS: Array[int] = [1, 3, 6, 10, 15] # Heat needed for each star.
const SCENE_RADIUS := 25.0
const CARS_PER_STAR: Array[int] = [1, 1, 2, 2, 3, 4] # Index 0 is the patrol.
const FOOT_PER_STAR: Array[int] = [0, 1, 2, 3, 4, 4]
const CRIMES := {"agressão": 1, "roubo": 1, "atropelamento": 2, "batida": 2, "policial": 3}
const CAR_SIGHT := 55.0
const FOOT_SIGHT := 40.0
const PERSON_SIGHT := 22.0
const RUN_SPEED := 5.2
const ARREST_TIME := 1.2

## Off in the older tests, so no patrol wanders into them.
static var enabled := true

var main: Node
var heat := 0
var crimes := 0 # Witnessed ones, for the optional mission goals.
var unseen := 0.0
var last_seen := Vector3.ZERO
var cars: Array[Dictionary] = []
var officers: Array[Dictionary] = []
var _arrest := 0.0
var _ram_wait := 0.0
var _spawn_wait := 0.0
var _deploy_wait := 0.0
var _blink := 0.0
var _template: Node3D
var _clips := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var built := Hero.build("")
	_template = built.node
	_clips = built.clips
	for mesh: MeshInstance3D in _template.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 80.0
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface)
			if material.resource_name == "MI_Superhero_Male":
				var copy: StandardMaterial3D = material.duplicate()
				copy.albedo_texture = load(UNIFORM)
				mesh.set_surface_override_material(surface, copy)


func _exit_tree() -> void:
	_template.free()


func stars() -> int:
	var count := 0
	for needed in THRESHOLDS:
		count += int(heat >= needed)
	return count


## Counts only if somebody saw it: the police, or a passer-by when `public`.
func crime(kind: String, at: Vector3, public := true) -> void:
	if not enabled:
		return
	var seen := kind == "policial" or _police_near(at)
	if not seen and public:
		seen = main.life.people.any(func(p): return p.down <= 0.0 and p.node.position.distance_to(at) < PERSON_SIGHT)
	if not seen:
		return
	crimes += 1
	if heat == 0:
		main.missions._announce("Você está sendo procurado!")
	heat = mini(heat + CRIMES[kind], 20)
	unseen = 0.0
	last_seen = at


func _police_near(at: Vector3) -> bool:
	return at.distance_to(City.POLICE_DOOR) < 30.0 \
		or cars.any(func(u): return u.body.position.distance_to(at) < CAR_SIGHT) \
		or officers.any(func(o): return o.down <= 0.0 and o.body.position.distance_to(at) < FOOT_SIGHT)


## The player's punch: officers, passers-by and gang members can all be hit.
func punch(origin: Vector3, forward: Vector3) -> void:
	if not enabled:
		return
	for officer in officers:
		var offset: Vector3 = officer.body.position - origin
		if officer.health > 0 and offset.length() < 1.9 and (offset.length() < 0.5 or forward.dot(offset.normalized()) > 0.4):
			officer.health -= 1
			if officer.health <= 0:
				_knock_officer(officer)
			crime("policial", origin)
			return
	if main.life.knock(origin, forward, 1.9):
		crime("agressão", origin)
	elif main.gangs.members.any(func(m): return m.health > 0 and m.body.position.distance_to(origin) < 1.9):
		crime("agressão", origin, false)


func reset() -> void:
	heat = 0
	unseen = 0.0
	_arrest = 0.0
	for officer in officers.duplicate():
		_remove_officer(officer)
	for unit in cars.duplicate():
		_remove_car(unit)
	main.audio.siren(0.0)


func _physics_process(delta: float) -> void:
	if not enabled or main.menu == null or not main.menu.is_playing:
		return
	_ram_wait -= delta
	_spawn_wait -= delta
	_deploy_wait -= delta
	_run_over()
	if heat > 0:
		_watch(delta)
	var level := stars()
	_fleet(level)
	for i in cars.size():
		_drive(i, level, delta)
	_patrol_on_foot(level, delta)
	_lights(level, delta)


## Out of sight long enough and the search is called off.
func _watch(delta: float) -> void:
	var at: Vector3 = main.player.position
	var seen := cars.any(func(u): return _sees(u.body.position, at, CAR_SIGHT)) \
		or officers.any(func(o): return o.down <= 0.0 and _sees(o.body.position, at, FOOT_SIGHT))
	if seen:
		unseen = 0.0
		last_seen = at
		return
	# Staying at the scene is not an escape: the cars on the way will get there.
	if Vector2(at.x - last_seen.x, at.z - last_seen.z).length() < SCENE_RADIUS:
		return
	unseen += delta
	if unseen > 8.0 + 3.0 * stars():
		heat = 0
		main.missions._announce("Você despistou a polícia.")


func _sees(from: Vector3, to: Vector3, reach: float) -> bool:
	if from.distance_to(to) > reach:
		return false
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.6, 0), to + Vector3(0, 1.2, 0), 1)
	ray.exclude = _moving_bodies()
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _moving_bodies() -> Array[RID]:
	var list: Array[RID] = []
	for unit in cars:
		list.append(unit.body.get_rid())
	for car in main.life.cars:
		list.append(car.node.get_rid())
	if main.drive.car:
		list.append(main.drive.car.get_rid())
	return list


# --- Patrol cars -------------------------------------------------------------

func _fleet(level: int) -> void:
	var player: Vector3 = main.player.position
	var wanted := CARS_PER_STAR[level]
	for unit in cars.duplicate():
		var away: float = unit.body.position.distance_to(player)
		# Left behind, or no longer needed and too far to be missed.
		if away > 220.0 or (cars.size() > wanted and away > 80.0):
			_remove_car(unit)
	if cars.size() < wanted and _spawn_wait <= 0.0:
		_spawn_wait = 1.0
		var at: Variant = _spawn_spot(player)
		if at != null:
			add_car(at)


## A road point out of arm's reach, behind the camera when possible.
func _spawn_spot(player: Vector3) -> Variant:
	var here := Vector2(player.x, player.z)
	var yaw: float = main.camera_rig.yaw
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var fallback: Variant = null
	for attempt in 40:
		var at := _road_point(here, 130.0)
		var offset := at - here
		if offset.length() < 60.0 or offset.length() > 160.0:
			continue
		if offset.normalized().dot(ahead) < 0.3:
			return at
		if offset.length() > 100.0:
			fallback = at
	return fallback


## A random crossing or dirt road point around `near` (world x, z).
func _road_point(near: Vector2, reach: float) -> Vector2:
	if near.x < -City.EDGE:
		var road: Array = Countryside.ROADS[_rng.randi() % Countryside.ROADS.size()]
		return road[_rng.randi() % road.size()]
	var grid := City.unbend(near)
	for attempt in 10:
		var at := grid + Vector2(_rng.randf_range(-reach, reach), _rng.randf_range(-reach, reach))
		var node := Vector2i(((at + Vector2.ONE * City.HALF) / City.PITCH).round()).clamp(Vector2i.ZERO, Vector2i.ONE * City.BLOCKS)
		if not Roads.neighbours(node).is_empty():
			return City.bend(Roads.node_position(node))
	return near


func add_car(at: Vector2) -> Dictionary:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var model := CarModel.service("rally_sedan_quindim", Color("1c3f8f"), "POLÍCIA")
	body.add_child(model)
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.5, 4.3)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.8
	body.add_child(collider)
	body.position = Vector3(at.x, _ground(at), at.y)
	add_child(body)
	var unit := {"body": body, "lamps": model.get_meta("lamps"), "at": at, "path": PackedVector2Array(), "replan": 0.0, "side": 0.0}
	cars.append(unit)
	main.life.blockers.append(body)
	return unit


func _remove_car(unit: Dictionary) -> void:
	cars.erase(unit)
	main.life.blockers.erase(unit.body)
	unit.body.queue_free()


func _ground(at: Vector2) -> float:
	var grid := City.unbend(at)
	var guess := City.relief(grid.x, grid.y) + Countryside.height(at.x, at.y)
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, guess + 2.5, at.y), Vector3(at.x, guess - 3.0, at.y), 1)
	ray.exclude = _moving_bodies()
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if hit else guess


## Route by the streets only: the last leg of the router leaves the road, so it is dropped.
func _plan(unit: Dictionary, goal: Vector2) -> void:
	var path := Roads.route(City.unbend(unit.at), City.unbend(goal))
	path.remove_at(path.size() - 1)
	unit.path = Roads.bent(path)


func _drive(index: int, level: int, delta: float) -> void:
	var unit := cars[index]
	var body: Node3D = unit.body
	var player: CharacterBody3D = main.player
	var flat := Vector2(player.position.x, player.position.z)
	unit.replan -= delta
	if unit.replan <= 0.0:
		if level > 0 and unseen == 0.0:
			_plan(unit, flat)
			unit.replan = 0.8
		elif unit.path.is_empty():
			# Searching around where the player was last seen, or just cruising.
			_plan(unit, _road_point(Vector2(last_seen.x, last_seen.z), 50.0) if level > 0 else _road_point(flat, 130.0))
			unit.replan = 1.0
	var speed := 8.0 if level == 0 else 13.0 + 3.0 * level
	var near := body.position.distance_to(player.position) < (6.0 if player.seated else 9.0)
	if level > 0 and near:
		speed = 0.0
	var way := Vector3(body.basis.z.x, 0, body.basis.z.z).normalized()
	for i in cars.size():
		if i < index and Life._ahead(body.position, way, cars[i].body.position, 7.0):
			speed = 0.0
	if level == 0 and (Life._ahead(body.position, way, player.position, 8.0)
			or main.life.cars.any(func(c): return Life._ahead(body.position, way, c.node.position, 7.0) and way.dot(c.node.basis.z) > 0.7)):
		speed = 0.0
	var at: Vector2 = unit.at
	var left := speed * delta
	while left > 0.0 and not unit.path.is_empty():
		var gap := at.distance_to(unit.path[0])
		at = at.move_toward(unit.path[0], left)
		if gap <= left:
			unit.path.remove_at(0)
		left -= gap
	var moved: Vector2 = at - unit.at
	unit.at = at
	var heading := body.rotation.y
	if moved.length() > 0.01:
		heading = lerp_angle(heading, atan2(moved.x, moved.y), 1.0 - exp(-10.0 * delta))
	# Cruising keeps to the right-hand lane, a chase takes the middle of the street.
	unit.side = move_toward(unit.side, Life.LANE if level == 0 else 0.0, 3.0 * delta)
	var shown: Vector2 = at + Vector2(-cos(heading), sin(heading)) * unit.side
	var next := Vector3(shown.x, _ground(shown), shown.y)
	var step := Vector2(next.x - body.position.x, next.z - body.position.z).length()
	var pitch := atan2(next.y - body.position.y, step) if step > 0.05 else 0.0
	body.transform = Transform3D(Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, -pitch), next)
	if level > 0 and speed == 0.0 and body.position.distance_to(player.position) < 14.0 and _deploy_wait <= 0.0 \
			and officers.filter(func(o): return o.down <= 0.0).size() < FOOT_PER_STAR[level]:
		_deploy_wait = 1.5
		add_officer(body.position + body.basis.x * 1.8 + Vector3(0, 0.3, 0))


func _lights(level: int, delta: float) -> void:
	_blink = fmod(_blink + delta, 0.5)
	var nearest := INF
	for unit in cars:
		unit.lamps[0].visible = level == 0 or _blink < 0.25
		unit.lamps[1].visible = level == 0 or _blink >= 0.25
		nearest = minf(nearest, unit.body.position.distance_to(main.player.position))
	main.audio.siren(clampf(1.0 - nearest / 130.0, 0.05, 1.0) if level > 0 and nearest < INF else 0.0)


# --- Officers on foot ----------------------------------------------------------

func add_officer(at: Vector3) -> Dictionary:
	var body := CharacterBody3D.new()
	body.collision_layer = 4
	body.collision_mask = 1
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.9
	body.add_child(collider)
	var model: Node3D = _template.duplicate()
	body.add_child(model)
	body.position = at
	add_child(body)
	var officer := {"body": body, "model": model, "animation": model.find_children("*", "AnimationPlayer", true, false)[0],
		"health": 3, "down": 0.0, "cooldown": 0.6, "leave": 0.0, "detour": 0.0, "turn": 0.0, "age": 0.0}
	officers.append(officer)
	return officer


func _remove_officer(officer: Dictionary) -> void:
	officers.erase(officer)
	officer.body.queue_free()


func _knock_officer(officer: Dictionary) -> void:
	officer.health = 0
	officer.down = 12.0
	officer.animation.play("Death01", 0.1)


func _patrol_on_foot(level: int, delta: float) -> void:
	var player: CharacterBody3D = main.player
	var caught := false
	for officer in officers.duplicate():
		var body: CharacterBody3D = officer.body
		if officer.down > 0.0:
			officer.down -= delta
			if officer.down <= 0.0:
				_remove_officer(officer)
			continue
		officer.age += delta
		officer.cooldown = maxf(officer.cooldown - delta, 0.0)
		officer.leave = officer.leave + delta if level == 0 else 0.0
		var away := body.position.distance_to(player.position)
		if away > 90.0 or officer.leave > 8.0:
			_remove_officer(officer)
			continue
		var goal := player.position
		if level == 0:
			goal = body.position * 2.0 - player.position # Walk away.
		elif unseen > 0.0:
			goal = last_seen
		var offset := Vector3(goal.x - body.position.x, 0, goal.z - body.position.z)
		var direction := offset.normalized()
		var speed := RUN_SPEED if level > 0 else 1.4
		if offset.length() < (2.6 if player.seated else 1.1):
			speed = 0.0
		# Step around whatever is in the way.
		officer.detour -= delta
		if officer.detour > 0.0:
			direction = direction.rotated(Vector3.UP, officer.turn)
		elif speed > 0.0 and officer.age > 0.5 and body.get_real_velocity().length() < speed * 0.3:
			officer.detour = 0.8
			officer.turn = 1.3 if _rng.randf() < 0.5 else -1.3
		body.velocity = Vector3(direction.x * speed, body.velocity.y - 12.0 * delta, direction.z * speed)
		body.move_and_slide()
		if speed > 0.0:
			officer.model.rotation.y = lerp_angle(officer.model.rotation.y, atan2(direction.x, direction.z), 1.0 - exp(-10.0 * delta))
		var clip: String = _clips.idle if speed == 0.0 else (_clips.get("run", _clips.walk) if level > 0 else _clips.walk)
		if officer.cooldown > 0.7:
			clip = _clips.get("punch", clip)
		if officer.animation.current_animation != clip:
			officer.animation.play(clip, 0.15)
		var reach := 3.0 if player.seated else 1.5
		if level == 0 or away > reach or absf(player.position.y - body.position.y) > 1.6:
			continue
		if player.seated:
			# Pulled out of a stopped car.
			caught = caught or absf(main.drive.speed) < 2.0
		elif level <= 2:
			caught = true
		elif officer.cooldown == 0.0:
			officer.cooldown = 1.1
			player.take_damage(9.0)
	_arrest = _arrest + delta if caught else 0.0
	if _arrest >= ARREST_TIME and heat > 0:
		_arrest = 0.0
		busted.emit()


## Driving into people, officers or a police car.
func _run_over() -> void:
	var car: CharacterBody3D = main.drive.car
	if car == null or absf(main.drive.speed) < 6.0:
		return
	var forward: Vector3 = car.basis.z * signf(main.drive.speed)
	if main.life.knock(car.position, forward, 3.0):
		main.audio.crash()
		main.drive.speed *= 0.8
		crime("atropelamento", car.position)
	for officer in officers:
		var offset: Vector3 = officer.body.position - car.position
		if officer.down <= 0.0 and offset.length() < 3.0 and forward.dot(offset.normalized()) > 0.6:
			_knock_officer(officer)
			main.audio.crash()
			crime("policial", car.position)
	if _ram_wait <= 0.0 and absf(main.drive.speed) > 9.0:
		for unit in cars:
			var offset: Vector3 = unit.body.position - car.position
			if offset.length() < 4.8 and forward.dot(offset.normalized()) > 0.6:
				_ram_wait = 3.0
				crime("batida", car.position)
