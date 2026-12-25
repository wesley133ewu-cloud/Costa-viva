extends Node3D
## What the current mission step puts in the world: a car to tail, stop or race, goons,
## guards watching a yard and someone who follows the player.

const City := preload("res://scripts/city.gd")
const Roads := preload("res://scripts/roads.gd")
const Police := preload("res://scripts/police.gd")
const CarModel := preload("res://scripts/car_model.gd")
const Hero := preload("res://scripts/hero_model.gd")
const GOON := preload("res://assets/characters/hero/npc_capanga.png")

const TAIL_NEAR := 9.0
const TAIL_FAR := 75.0
const SIGHT := 11.0
const SIGHT_HALF := 40.0 # Degrees to each side.
const HITS := 3

var main: Node
var step := {}
var runner: AnimatableBody3D
var goons: Array[Dictionary] = []
var guards: Array[Dictionary] = []
var follower: Node3D
var started := false # A runner waits until the player is in a car nearby.
var gate := 0 # Next checkpoint of a race.
var hits := 0
var last_stop := Vector3.ZERO # Where the last car was stopped.
var _follower_id := ""
var _at := Vector2.ZERO
var _path := PackedVector2Array()
var _bad := 0.0 # Seconds spent breaking the rule of the step.
var _wait := 0.0
var _speed := 0.0 # The player's speed a frame ago, before any impact slowed it.


func begin(now: Dictionary) -> void:
	clear()
	step = now
	match now.get("do"):
		"tail", "ram", "race":
			_spawn_runner(now)
		"fight":
			var skin: Texture2D = load(now.skin) if now.has("skin") else GOON
			goons = main.gangs.add_squad(main.missions.ground(main.missions.spot(now.at)), now.count, skin)
		"sneak":
			for pair in now.guards:
				guards.append(_guard(main.missions.ground(pair[0]), main.missions.ground(pair[1])))
		"lose":
			_wanted(now.stars)
		"escort":
			_follower_id = now.npc
			follower = main.missions.npcs[now.npc]
			follower.visible = true
			follower.position = main.missions.ground(main.missions.spot(now.from))
			if now.has("stars"):
				_wanted(now.stars)


func clear() -> void:
	if runner:
		main.life.blockers.erase(runner)
		runner.queue_free()
		runner = null
	if not goons.is_empty():
		main.gangs.remove_squad(goons)
		goons = []
	for guard in guards:
		guard.node.queue_free()
	guards.clear()
	if follower:
		follower.position = main.missions.ground(main.missions.spot(_follower_id))
		follower.visible = true
		_play(follower, "Idle")
		follower = null
	step = {}
	started = false
	gate = 0
	hits = 0
	_speed = 0.0
	_bad = 0.0
	_wait = 3.0


## Where the player should head, or null to use the step's own marker.
func target() -> Variant:
	if step.get("do") == "race" and started:
		return main.missions.spot(step.route[gate])
	if runner:
		return Vector2(runner.position.x, runner.position.z)
	return null


## "" while the step goes on, "done" when it is met, anything else is why it failed.
func check(delta: float) -> String:
	var player: CharacterBody3D = main.player
	var here := Vector2(player.position.x, player.position.z)
	var car: CharacterBody3D = main.drive.car
	match step.get("do"):
		"tail":
			if not _ready_to_go(car, 45.0):
				return ""
			var arrived := _roll(step.speed, delta)
			var away := runner.position.distance_to(player.position)
			var close := away < TAIL_NEAR
			_bad = _bad + delta if close or away > TAIL_FAR else 0.0
			if _bad > (3.0 if close else 7.0):
				return "Você foi visto." if close else "Você perdeu o carro de vista."
			if arrived and away < TAIL_FAR:
				return "done"
		"ram":
			if not _ready_to_go(car, 45.0):
				return ""
			var arrived := _roll(step.speed, delta)
			_wait -= delta
			var impact := maxf(absf(main.drive.speed), absf(_speed))
			_speed = main.drive.speed
			if car and _wait <= 0.0 and impact > 5.0 and car.position.distance_to(runner.position) < 5.2:
				_wait = 1.2
				hits += 1
				main.audio.crash()
				main.drive.speed *= 0.6
				if hits >= HITS:
					last_stop = runner.position
					return "done"
				main.missions._announce("Batida %d de %d!" % [hits, HITS])
			_bad = _bad + delta if runner.position.distance_to(player.position) > 130.0 else 0.0
			if arrived or _bad > 8.0:
				return "O alvo escapou."
		"race":
			if not started:
				if car == null or car.position.distance_to(runner.position) > 30.0:
					_wait = 3.0
					return ""
				_wait -= delta
				main.missions._announce("JÁ!" if _wait <= 0.0 else str(ceili(_wait)))
				started = _wait <= 0.0
				return ""
			var arrived := _roll(step.speed, delta)
			if car and here.distance_to(main.missions.spot(step.route[gate])) < 14.0:
				gate += 1
				main.audio.play("confirm")
				if gate == step.route.size():
					return "done"
			if arrived:
				return "O rival chegou primeiro."
		"fight":
			var standing := 0
			for goon in goons:
				if goon.health > 0:
					standing += 1
					goon.hostile = goon.hostile or player.position.distance_to(goon.body.position) < 14.0
				else:
					goon.wait = 1e9 # Stays down.
			if standing == 0:
				return "done"
		"sneak":
			for guard in guards:
				if _watch(guard, delta):
					return "Os capangas viram você."
			if not player.seated and here.distance_to(main.missions.spot(step.at)) < 3.5:
				return "done"
		"lose":
			if main.police.heat == 0:
				return "done"
		"escort":
			_follow(delta)
			if follower.position.distance_to(player.position) > 70.0:
				return "Você deixou %s para trás." % main.missions.PEOPLE[_follower_id][0]
			if here.distance_to(main.missions.spot(step.at)) < 10.0 and follower.position.distance_to(player.position) < 7.0:
				if main.police.heat == 0:
					return "done"
				main.missions._announce("Despiste a polícia antes de parar aqui.")
	return ""


func _wanted(stars: int) -> void:
	main.police.heat = Police.THRESHOLDS[stars - 1]
	main.police.unseen = 0.0
	main.police.last_seen = main.player.position


# --- Cars -----------------------------------------------------------------------

func _ready_to_go(car: CharacterBody3D, reach: float) -> bool:
	started = started or (car != null and car.position.distance_to(runner.position) < reach)
	return started


func _spawn_runner(now: Dictionary) -> void:
	runner = AnimatableBody3D.new()
	runner.sync_to_physics = false
	runner.add_child(CarModel.build(now.get("model", "rally_coupe_brasa"), {"paint": now.get("paint", 1)}))
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.5, 4.3)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.8
	runner.add_child(collider)
	# Streets only between the waypoints, which are all on roads.
	var points: Array = [now.from] + now.route
	var path := PackedVector2Array()
	for i in range(1, points.size()):
		path.append_array(Roads.route(points[i - 1], points[i]))
	_path = Roads.bent(path)
	_at = _path[0]
	var ahead := _path[mini(2, _path.size() - 1)] - _at
	runner.rotation.y = atan2(ahead.x, ahead.y)
	runner.position = main.missions.ground(_at)
	add_child(runner)
	main.life.blockers.append(runner)


## Moves the runner along its path. True when it has arrived.
func _roll(speed: float, delta: float) -> bool:
	var left := speed * delta
	var before := _at
	while left > 0.0 and not _path.is_empty():
		var gap := _at.distance_to(_path[0])
		_at = _at.move_toward(_path[0], left)
		if gap <= left:
			_path.remove_at(0)
		left -= gap
	var moved := _at - before
	if moved.length() > 0.01:
		runner.rotation.y = lerp_angle(runner.rotation.y, atan2(moved.x, moved.y), 1.0 - exp(-10.0 * delta))
	var skip: Array[RID] = [runner.get_rid()]
	if main.drive.car:
		skip.append(main.drive.car.get_rid())
	runner.position = main.missions.ground(_at, skip)
	return _path.is_empty()


# --- People -----------------------------------------------------------------------

func _play(model: Node3D, clip: String) -> void:
	var animation: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	if animation.has_animation(clip) and animation.current_animation != clip:
		animation.play(clip, 0.2)


## A guard walking between two points, with the cone he can see drawn on the ground.
func _guard(a: Vector3, b: Vector3) -> Dictionary:
	var node := Node3D.new()
	var built := Hero.build("")
	main.gangs.dress(built.node, GOON)
	node.add_child(built.node)
	var points := PackedVector3Array()
	for n in 8:
		var from := deg_to_rad(-SIGHT_HALF + n * SIGHT_HALF / 4.0)
		var to := deg_to_rad(-SIGHT_HALF + (n + 1) * SIGHT_HALF / 4.0)
		points.append_array([Vector3(0, 0.08, 0), Vector3(sin(to), 0, cos(to)) * SIGHT + Vector3(0, 0.08, 0),
			Vector3(sin(from), 0, cos(from)) * SIGHT + Vector3(0, 0.08, 0)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	red.albedo_color = Color(1.0, 0.2, 0.15, 0.4)
	mesh.surface_set_material(0, red)
	var cone := MeshInstance3D.new()
	cone.mesh = mesh
	node.add_child(cone)
	node.position = a
	node.rotation.y = atan2(b.x - a.x, b.z - a.z)
	add_child(node)
	return {"node": node, "model": built.node, "clips": built.clips, "a": a, "b": b, "going": true, "pause": 0.0}


## Walks one guard. True when he sees the player.
func _watch(guard: Dictionary, delta: float) -> bool:
	var node: Node3D = guard.node
	var goal: Vector3 = guard.b if guard.going else guard.a
	guard.pause = maxf(guard.pause - delta, 0.0)
	var offset := Vector3(goal.x - node.position.x, 0, goal.z - node.position.z)
	if guard.pause == 0.0:
		if offset.length() < 0.2:
			guard.going = not guard.going
			guard.pause = 1.5
		else:
			node.position = node.position.move_toward(goal, 1.3 * delta)
			node.rotation.y = lerp_angle(node.rotation.y, atan2(offset.x, offset.z), 1.0 - exp(-6.0 * delta))
	_play(guard.model, guard.clips.idle if guard.pause > 0.0 else guard.clips.walk)
	var player: CharacterBody3D = main.player
	var to := Vector3(player.position.x - node.position.x, 0, player.position.z - node.position.z)
	var away := to.length()
	if away > SIGHT or absf(player.position.y - node.position.y) > 3.0:
		return false
	var ahead := Vector3(sin(node.rotation.y), 0, cos(node.rotation.y))
	# Anyone this close is heard, and a running engine is never missed.
	if away > 2.0 and not player.seated and ahead.dot(to / away) < cos(deg_to_rad(SIGHT_HALF)):
		return false
	var ray := PhysicsRayQueryParameters3D.create(node.position + Vector3(0, 1.6, 0), player.position + Vector3(0, 1.0, 0), 1)
	if main.drive.car:
		ray.exclude = [main.drive.car.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Walks beside the player, and rides along in the car.
func _follow(delta: float) -> void:
	var player: CharacterBody3D = main.player
	if player.seated:
		follower.visible = false
		follower.position = main.drive.car.position
		return
	follower.visible = true
	var offset := Vector3(player.position.x - follower.position.x, 0, player.position.z - follower.position.z)
	if offset.length() < 2.0:
		_play(follower, "Idle")
		return
	var stride := minf(5.5 * delta, offset.length() - 1.8)
	var way := offset.normalized()
	# Steer around walls instead of walking through them.
	for turn in [0.0, 0.9, -0.9, 1.7, -1.7]:
		var next: Vector3 = follower.position + way.rotated(Vector3.UP, turn) * stride
		var ray := PhysicsRayQueryParameters3D.create(follower.position + Vector3(0, 0.8, 0), next + way.rotated(Vector3.UP, turn) * 0.4 + Vector3(0, 0.8, 0), 1)
		if player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			follower.position = main.missions.ground(Vector2(next.x, next.z))
			follower.rotation.y = atan2(next.x - player.position.x, next.z - player.position.z) + PI
			break
	_play(follower, "Jog_Fwd")
