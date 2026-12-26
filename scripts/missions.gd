extends Node3D
## Runs the campaign and side jobs: characters, start points, objectives, rewards, failure.
## What happens in each mission is data in scripts/campaign/.

const City := preload("res://scripts/city.gd")
const Countryside := preload("res://scripts/countryside.gd")
const Economy := preload("res://scripts/economy.gd")
const Stats := preload("res://scripts/stats.gd")
const Cutscene := preload("res://scripts/cutscene.gd")
const Actors := preload("res://scripts/mission_actors.gd")
const Hero := preload("res://scripts/hero_model.gd")
const CAMPAIGN := [preload("res://scripts/campaign/m1.gd"), preload("res://scripts/campaign/m2.gd"),
	preload("res://scripts/campaign/m3.gd"), preload("res://scripts/campaign/m4.gd"), preload("res://scripts/campaign/m5.gd"),
	preload("res://scripts/campaign/m6.gd"), preload("res://scripts/campaign/m7.gd"), preload("res://scripts/campaign/m8.gd"),
	preload("res://scripts/campaign/m9.gd"), preload("res://scripts/campaign/m10.gd"), preload("res://scripts/campaign/m11.gd"),
	preload("res://scripts/campaign/m12.gd"), preload("res://scripts/campaign/m13.gd")]
const JOBS := preload("res://scripts/campaign/jobs.gd").JOBS
## Name, spot, clothes and build. They share the protagonist's body until there are other models.
const PEOPLE := {
	"nando": ["Nando", Vector2(-22, 136.5), preload("res://assets/characters/hero/npc_nando.png"), Vector3(0.95, 1.0, 0.95)],
	"osvaldo": ["Osvaldo", Vector2(-55.5, -200), preload("res://assets/characters/hero/npc_osvaldo.png"), Vector3(1.0, 0.95, 1.0)],
	"duarte": ["Duarte", Vector2(406, 20), preload("res://assets/characters/hero/npc_duarte.png"), Vector3(1.12, 1.03, 1.12)],
	"ze": ["Zé", Vector2(-850, 72), preload("res://assets/characters/hero/npc_ze.png"), Vector3(1.08, 0.94, 1.08)],
	"beto": ["Beto", Vector2(90, 150), preload("res://assets/characters/hero/npc_beto.png"), Vector3(1.1, 0.98, 1.1)],
	"viana": ["Viana", Vector2(272, -128), preload("res://assets/characters/hero/npc_viana.png"), Vector3(1.04, 1.04, 1.04)],
}
const REACH := 3.2

var main: Node
var current := {}
var step := 0
var left := 0.0 # Seconds left, 0 when the step is not timed.
var notice := ""
var notice_time := 0.0
var scene: Cutscene
var npcs := {}
var actors: Actors
var _elapsed := 0.0 # Time and crimes of this mission, for its optional goal.
var _crimes := 0
var _retarget := 0.0
var _marker := MeshInstance3D.new()
var _placed := false
var _quiet := 0.0 # The key that closed a scene must not open the next one.


func _ready() -> void:
	var built := Hero.build("")
	var template: Node3D = built.node
	for id in PEOPLE:
		var model: Node3D = template.duplicate()
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.visibility_range_end = 120.0
			for surface in mesh.mesh.get_surface_count():
				var material := mesh.mesh.surface_get_material(surface)
				if material.resource_name == "MI_Superhero_Male":
					var shirt: StandardMaterial3D = material.duplicate()
					shirt.albedo_texture = PEOPLE[id][2]
					mesh.set_surface_override_material(surface, shirt)
		model.scale *= PEOPLE[id][3]
		add_child(model)
		var animation: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
		animation.play(built.clips.idle)
		npcs[id] = model
	template.free()
	_marker.visible = false
	add_child(_marker)
	actors = Actors.new()
	actors.main = main
	add_child(actors)


## A small gem over someone to talk to, a low ring on a place to reach.
func _marker_mesh(person: bool) -> Mesh:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	if person:
		var gem := SphereMesh.new()
		gem.radius = 0.2
		gem.height = 0.55
		gem.radial_segments = 4
		gem.rings = 1
		glow.albedo_color = Color(1.0, 0.8, 0.15)
		gem.material = glow
		return gem
	var ring := CylinderMesh.new()
	ring.top_radius = 2.4
	ring.bottom_radius = 2.4
	ring.height = 0.7
	ring.cap_top = false
	ring.cap_bottom = false
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(1.0, 0.8, 0.2, 0.4)
	ring.material = glow
	return ring


## Flat position of a character or point, following the winding streets.
func spot(at: Variant) -> Vector2:
	return City.bend(PEOPLE[at][1] if at is String else at)


## The walkable surface under a flat position, ignoring the bodies in `skip`.
func ground(at: Vector2, skip: Array[RID] = []) -> Vector3:
	var grid := City.unbend(at)
	var guess := City.relief(grid.x, grid.y) + Countryside.height(at.x, at.y)
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, guess + 2.5, at.y), Vector3(at.x, guess - 3.0, at.y), 1)
	ray.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position if hit else Vector3(at.x, guess, at.y)


func find(id: String) -> Dictionary:
	for script in CAMPAIGN:
		if script.MISSION.id == id:
			return script.MISSION
	for job in JOBS:
		if job.id == id:
			return job
	return {}


## What can be started now: the next story mission and, after the third one, the side jobs.
func available() -> Array:
	var list := []
	if not current.is_empty():
		return list
	var done: Array = main.menu.data.done
	for script in CAMPAIGN:
		if not script.MISSION.id in done:
			list.append(script.MISSION)
			break
	if "m3" in done:
		list.append_array(JOBS)
	return list


## Picks up where the save left off.
func restore() -> void:
	var data: Dictionary = main.menu.data
	current = find(data.mission)
	notice_time = 0.0
	step = 0
	left = 0.0
	actors.clear()
	if not current.is_empty():
		step = clampi(int(data.step), 0, current.steps.size() - 1)
		_reset_goals()
		_begin_step()
	_casting()


func start(id: String, with_scene := true) -> void:
	current = find(id)
	if current.is_empty():
		return
	step = 0
	left = 0.0
	var mission := current
	_reset_goals()
	_casting()
	var begin := func():
		if current == mission:
			_announce(mission.name)
			_begin_step()
			_store()
	if with_scene and mission.has("intro"):
		var partner := ""
		if mission.start is String:
			partner = mission.start
		play(mission.intro, partner, begin)
	else:
		begin.call()


func play(shots: Array, partner: String, after: Callable) -> void:
	scene = Cutscene.new()
	scene.main = main
	scene.shots = shots
	if partner != "":
		scene.partner = npcs[partner]
		scene.partner_name = PEOPLE[partner][0]
	scene.finished.connect(func():
		scene = null
		_quiet = 0.3
		after.call())
	add_child(scene)


## Who is around: Nando is held at the port between the raid and his rescue,
## and the villain only shows up for the showdown.
func _casting() -> void:
	var done: Array = main.menu.data.done
	var held := "m7" in done and not "m8" in done
	npcs.nando.visible = not held or actors.follower == npcs.nando or task().get("npc", "") == "nando"
	npcs.viana.visible = current.get("id", "") == "m11"


func _reset_goals() -> void:
	_elapsed = 0.0
	_crimes = main.police.crimes


## The optional goal of a mission: quick, unhurt or without crimes.
func bonus_met() -> bool:
	var bonus: Dictionary = current.get("bonus", {})
	match bonus.get("kind"):
		"rapido":
			return _elapsed <= bonus.value
		"inteiro":
			return main.player.health >= bonus.value
		"limpo":
			return main.police.crimes == _crimes
	return false


func task() -> Dictionary:
	return {} if current.is_empty() else current.steps[step]


func objective() -> String:
	return task().get("text", "")


## Flat position of the current objective, or null.
func target() -> Variant:
	var now := task()
	var moving: Variant = actors.target()
	if moving != null:
		return moving
	if now.get("here", false):
		return Vector2(npcs[now.npc].position.x, npcs[now.npc].position.z)
	if now.get("do") == "escort":
		return spot(now.at)
	if now.has("npc"):
		return spot(now.npc)
	if now.has("at"):
		return spot(now.at)
	return null


func _begin_step() -> void:
	var now := task()
	if now.has("limit"):
		left = now.limit
	elif not now.get("keep", false):
		left = 0.0
	actors.begin(now)
	# The villain stands beside the car that was just stopped.
	if now.get("here", false) and actors.last_stop != Vector3.ZERO:
		npcs[now.npc].position = ground(Vector2(actors.last_stop.x + 2.5, actors.last_stop.z))
	var at: Variant = target()
	if at != null:
		main.gps.set_target(at, current.name)
	_casting()


func _store() -> void:
	var data: Dictionary = main.menu.data
	data.mission = current.get("id", "")
	data.step = float(step)
	main.menu.save()


func advance() -> void:
	if current.is_empty():
		return
	if step + 1 < current.steps.size():
		step += 1
		main.audio.play("confirm")
		_begin_step()
		_store()
		return
	var data: Dictionary = main.menu.data
	var id: String = current.id
	var finished := current
	var reward: int = current.reward
	if current.get("job", false):
		data.jobs[id] = float(data.jobs.get(id, 0.0)) + 1.0
	elif id in data.done:
		reward = 0
	else:
		data.done.append(id)
	var extra: int = current.bonus.reward if reward > 0 and bonus_met() else 0
	Economy.earn(data, reward + extra)
	if reward > 0:
		Stats.train(data, "respeito", 2.0 if current.get("job", false) else 6.0)
	_announce("%s concluída  +R$ %d%s" % [current.name, reward + extra, "  (com bônus)" if extra > 0 else ""])
	_end()
	if finished.has("outro"):
		play(finished.outro, finished.get("outro_with", ""), func(): pass)


func fail(reason := "") -> void:
	if current.is_empty():
		return
	_announce("%s falhou. %s" % [current.name, reason])
	_end()


func _end() -> void:
	actors.clear()
	current = {}
	step = 0
	left = 0.0
	main.gps.cancel()
	_store()
	_casting()


## The car was customized and paid for.
func tuned() -> void:
	if task().get("do") == "tune":
		advance()


func _announce(text: String) -> void:
	notice = text
	notice_time = 5.0


## The action button on offer right now, as {label, action}, or empty.
func _offer() -> Dictionary:
	var player: CharacterBody3D = main.player
	if player.seated or player.swimming:
		return {}
	if main.interiors and main.interiors.inside != "":
		return main.interiors.offer()
	var here := Vector2(player.position.x, player.position.z)
	var now := task()
	if now.get("do") == "talk" and here.distance_to(Vector2(npcs[now.npc].position.x, npcs[now.npc].position.z)) < REACH:
		return {"label": "FALAR", "action": func(): play(now.scene, now.npc, advance)}
	if now.get("do") == "use" and here.distance_to(spot(now.at)) < REACH + 1.0:
		return {"label": now.label, "action": func(): play(now.scene, "", advance) if now.has("scene") else advance.call()}
	for mission in available():
		if here.distance_to(spot(mission.start)) < REACH:
			return {"label": "TRABALHO" if mission.get("job", false) else "MISSÃO", "action": start.bind(mission.id)}
	var door: Dictionary = main.interiors.offer() if main.interiors else {}
	return door if not door.is_empty() else main.properties.offer()


func _process(delta: float) -> void:
	if main.menu == null:
		return
	if not _placed and Engine.get_physics_frames() > 2:
		_placed = true
		for id in npcs:
			if actors.follower != npcs[id] and not (task().get("here", false) and task().npc == id and actors.last_stop != Vector3.ZERO):
				npcs[id].position = ground(spot(id))
	# The menu still counts as playing during scenes.
	if not main.menu.is_playing or scene != null or is_instance_valid(main.arrival):
		# Scenes and menus are filmed without it.
		_marker.visible = false
		return
	notice_time = maxf(notice_time - delta, 0.0)
	var player: CharacterBody3D = main.player
	var here := Vector2(player.position.x, player.position.z)
	_elapsed += delta
	if left > 0.0:
		left -= delta
		if left <= 0.0:
			fail("O tempo acabou.")
	var now := task()
	var reached := false
	match now.get("do"):
		"leave_airport":
			reached = player.position.x < City.EDGE - 4.0
		"car":
			reached = main.drive.car != null
		"go":
			reached = here.distance_to(spot(now.at)) < (9.0 if now.get("car", false) else 6.0) \
				and (main.drive.car != null or not now.get("car", false))
	if reached:
		advance()
	else:
		var result := actors.check(delta)
		if result == "done":
			advance()
		elif result != "":
			fail(result)
	_retarget -= delta
	# A moving target needs a fresh route now and then.
	if _retarget <= 0.0 and actors.target() != null:
		_retarget = 1.0
		main.gps.set_target(actors.target(), current.name)
	_place_marker(delta)
	_quiet -= delta
	var offer: Dictionary = {} if _quiet > 0.0 else _offer()
	main.controls.show_action(offer.get("label", ""))
	if main.controls.consume_action() and not offer.is_empty():
		offer.action.call()


func _place_marker(delta: float) -> void:
	var at: Variant = target()
	_marker.visible = at != null
	if at == null:
		return
	var chased: bool = actors.runner != null and not (task().do == "race" and actors.started)
	var person: bool = chased or (task().has("npc") and task().do != "escort")
	var key := "%s %s" % [at, person]
	if _marker.get_meta("key", "") != key:
		_marker.set_meta("key", key)
		_marker.mesh = _marker_mesh(person)
		_marker.position = ground(at) + Vector3(0, 2.5 if person else 0.35, 0)
	if chased:
		_marker.position = actors.runner.position + Vector3(0, 2.6, 0)
	_marker.rotate_y(delta * 2.0)
