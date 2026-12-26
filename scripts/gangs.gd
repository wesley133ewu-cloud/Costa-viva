extends Node3D
## Two original street gangs: they hang around their turf and fight back when punched.

signal landed(knocked_out: bool)
signal turf_taken(turf: String)

const Hero := preload("res://scripts/hero_model.gd")

const MEMBERS := 4
const ACTIVE_DISTANCE := 90.0
const HITS := 3
const DAMAGE := 8.0
## Turf name, center and shirt texture.
const GANGS := [
	["Maré", Vector3(-32, 0.5, 160), "res://assets/characters/hero/gang_mare.png"],
	["Ladeira", Vector3(0, 8.0, -494), "res://assets/characters/hero/gang_ladeira.png"],
]

var player: CharacterBody3D
var members: Array[Dictionary] = []
var taken: Array = [] # Turfs the player has won; the same array the save keeps.
var raiders: Array[Dictionary] = [] # A crew back for a turf it lost.
var _clips := {}


func _ready() -> void:
	var built := Hero.build("")
	var template: Node3D = built.node
	_clips = built.clips
	for g in GANGS.size():
		for i in MEMBERS:
			var home: Vector3 = GANGS[g][1] + Vector3(cos(i * TAU / MEMBERS), 0, sin(i * TAU / MEMBERS)) * 4.0
			_spawn(g, template.duplicate(), load(GANGS[g][2]), home)
	template.free()
	reset()


func _spawn(gang: int, model: Node3D, texture: Texture2D, home: Vector3) -> Dictionary:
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
	dress(model, texture)
	body.add_child(model)
	add_child(body)
	var member := {"gang": gang, "body": body, "model": model, "home": home,
		"animation": model.find_children("*", "AnimationPlayer", true, false)[0]}
	members.append(member)
	return member


## Hired muscle for a mission, around `center`. They turn on the player together.
func add_squad(center: Vector3, count: int, texture: Texture2D) -> Array[Dictionary]:
	var squad: Array[Dictionary] = []
	for i in count:
		var at := center + Vector3(cos(i * TAU / count), 0, sin(i * TAU / count)) * 3.0
		var member := _spawn(GANGS.size(), Hero.build("").node, texture, at + Vector3(0, 0.3, 0))
		_revive(member)
		# Weaker than gang regulars, since they come all at once.
		member.health = 2
		member.damage = 3.0
		squad.append(member)
	return squad


## Sends a crew to `turf` and returns its center, or zero when no gang has that name.
func raid(turf: String) -> Vector3:
	end_raid()
	for gang in GANGS:
		if gang[0] == turf:
			raiders = add_squad(gang[1], MEMBERS, load(gang[2]))
			return gang[1]
	return Vector3.ZERO


func end_raid() -> void:
	remove_squad(raiders)
	raiders.clear()


func remove_squad(squad: Array[Dictionary]) -> void:
	for member in squad:
		members.erase(member)
		member.body.queue_free()


func dress(model: Node3D, texture: Texture2D) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface)
			if material.resource_name == "MI_Superhero_Male":
				var shirt: StandardMaterial3D = material.duplicate()
				shirt.albedo_texture = texture
				mesh.set_surface_override_material(surface, shirt)


func reset() -> void:
	for member in members:
		_revive(member)


func turf_at(at: Vector3) -> String:
	for gang in GANGS:
		if Vector2(at.x - gang[1].x, at.z - gang[1].z).length() < 30.0:
			return gang[0]
	return ""


func any_hostile() -> bool:
	return members.any(func(m): return m.hostile and m.health > 0)


## The player's punch: hits the closest member in front, and angers that whole gang.
func punch(origin: Vector3, forward: Vector3) -> void:
	var target := {}
	var closest := 1.9
	for member in members:
		var offset: Vector3 = member.body.position - origin
		var distance := offset.length()
		if member.health > 0 and distance < closest and (distance < 0.5 or forward.dot(offset / distance) > 0.4):
			target = member
			closest = distance
	if target.is_empty():
		return
	target.health -= 2 if player.finisher else 1
	landed.emit(target.health <= 0)
	for member in members:
		if member.gang == target.gang:
			member.hostile = true
	if target.health <= 0:
		target.wait = 30.0
		target.animation.play("Death01", 0.1)
		# The whole crew down at once loses the turf. Mission squads own none.
		if target.gang < GANGS.size() and members.all(func(m): return m.gang != target.gang or m.health <= 0):
			taken.append(GANGS[target.gang][0])
			turf_taken.emit(GANGS[target.gang][0])


func _revive(member: Dictionary) -> void:
	member.body.position = member.home
	member.body.velocity = Vector3.ZERO
	member.health = HITS
	member.hostile = false
	member.wait = 0.0
	member.cooldown = 0.0
	member.goal = member.home


func _physics_process(delta: float) -> void:
	for member in members:
		var body: CharacterBody3D = member.body
		# Cools down even when downed or far away, or it would keep holding an attack slot.
		member.cooldown = maxf(member.cooldown - delta, 0.0)
		# A conquered crew leaves the streets, after lying there for a moment.
		var gone: bool = member.gang < GANGS.size() and GANGS[member.gang][0] in taken and member.wait < 27.0
		var near := not gone and body.position.distance_to(player.position) < ACTIVE_DISTANCE
		body.visible = near
		member.animation.active = near
		if gone:
			member.health = 0
			member.hostile = false
			continue
		if member.health <= 0:
			member.wait -= delta
			if member.wait <= 0.0:
				_revive(member)
			continue
		if not near:
			member.hostile = false
			continue
		if body.position.distance_to(member.home) > 45.0:
			member.hostile = false
			member.goal = member.home
		var goal: Vector3 = player.position if member.hostile else member.goal
		var offset := Vector3(goal.x - body.position.x, 0, goal.z - body.position.z)
		var distance := offset.length()
		var direction := offset / distance if distance > 0.01 else Vector3.ZERO
		var speed := 3.8 if member.hostile else 1.2
		var clip: String = _clips.run if member.hostile else _clips.walk
		if distance < (1.2 if member.hostile else 0.5):
			speed = 0.0
			clip = _clips.idle
			# Only two swing at once; the rest wait for an opening.
			if member.hostile and member.cooldown == 0.0 and absf(player.position.y - body.position.y) < 1.5 \
					and members.filter(func(m): return m.cooldown > 0.0).size() < 2:
				member.cooldown = 1.3
				player.take_damage(member.get("damage", DAMAGE))
			elif not member.hostile and randf() < delta * 0.25:
				member.goal = member.home + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
		if member.cooldown > 0.8:
			clip = _clips.punch
		body.velocity = Vector3(direction.x * speed, body.velocity.y - 12.0 * delta, direction.z * speed)
		body.move_and_slide()
		if direction != Vector3.ZERO:
			member.model.rotation.y = lerp_angle(member.model.rotation.y, atan2(direction.x, direction.z), 1.0 - exp(-10.0 * delta))
		var animation: AnimationPlayer = member.animation
		if animation.current_animation != clip:
			animation.play(clip, 0.15)
