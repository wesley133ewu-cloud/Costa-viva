extends Node3D
## Entering, driving and leaving cars: parked ones, traffic and the ones the player left behind.
# shortcut: arcade handling on two spheres, no suspension; damage scratches and smokes but does not dent.

const City := preload("res://scripts/city.gd")
const CarModel := preload("res://scripts/car_model.gd")
const Water := preload("res://scripts/water.gd")
const Stats := preload("res://scripts/stats.gd")

const REACH := 3.6
const TOP_SPEED := 28.0
const OFF_ROAD_SPEED := 17.0
const REVERSE_SPEED := 7.0
const ACCELERATION := 9.0
const BRAKING := 22.0
const DRAG := 4.0
const TURN_RATE := 1.9
const GRAVITY := 18.0
const KEPT := 8
const CRASH_MIN := 6.0 # Slower knocks leave no mark.

var main: Node
var player: CharacterBody3D
var city: City
var life: Node
var controls: Control
var car: CharacterBody3D
var speed := 0.0
var active := true
var tuning: CanvasLayer
var _cars: Array[CharacterBody3D] = [] # Every car the player has touched, oldest first.
var _taken: Array[Dictionary] = []
var _hidden_traffic: Array[Dictionary] = []
var _entering := 0.0
var _last: CharacterBody3D
var _spin := 0.0
var _steer := 0.0
var _headlight := SpotLight3D.new()
var _smoke := CPUParticles3D.new()


func _ready() -> void:
	_headlight.spot_range = 28.0
	_headlight.spot_angle = 32.0
	_headlight.light_energy = 3.0
	_headlight.light_color = Color(1.0, 0.94, 0.8)
	_headlight.visible = false
	add_child(_headlight)
	var fade := Gradient.new()
	fade.colors = [Color.WHITE, Color(1, 1, 1, 0)]
	var round_spot := GradientTexture2D.new()
	round_spot.gradient = fade
	round_spot.fill = GradientTexture2D.FILL_RADIAL
	round_spot.fill_from = Vector2(0.5, 0.5)
	round_spot.fill_to = Vector2(1.0, 0.5)
	var puff := StandardMaterial3D.new()
	puff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	puff.vertex_color_use_as_albedo = true
	puff.albedo_texture = round_spot
	var quad := QuadMesh.new()
	quad.material = puff
	_smoke.mesh = quad
	_smoke.amount = 14
	_smoke.lifetime = 1.4
	_smoke.emitting = false
	_smoke.direction = Vector3.UP
	_smoke.spread = 18.0
	_smoke.initial_velocity_min = 0.6
	_smoke.initial_velocity_max = 1.4
	_smoke.gravity = Vector3(0, 0.6, 0)
	_smoke.scale_amount_min = 0.6
	_smoke.scale_amount_max = 1.3
	add_child(_smoke)


## What is left of the engine at a damage of 0..100.
static func condition(damage: float) -> float:
	return 0.25 if damage >= 100.0 else 1.0 - damage * 0.0045


## Sets a car's damage; a car from the garage keeps it there too.
func hurt(body: CharacterBody3D, damage: float) -> void:
	damage = clampf(damage, 0.0, 100.0)
	body.set_meta("damage", damage)
	if body.has_meta("entry"):
		body.get_meta("entry").damage = damage
	CarModel.scratch(body.get_child(0), damage)


## New speed for a throttle of -1..1 (negative brakes, then reverses).
static func next_speed(current: float, throttle: float, top: float, delta: float) -> float:
	if throttle > 0.05:
		current += (BRAKING if current < 0.0 else ACCELERATION * throttle) * delta
	elif throttle < -0.05:
		current -= (BRAKING if current > 0.0 else ACCELERATION * 0.6) * delta
	else:
		current = move_toward(current, 0.0, DRAG * delta)
	return clampf(current, -REVERSE_SPEED, top)


func _process(_delta: float) -> void:
	var wanted: bool = controls.consume_use()
	var found := {} if car or not active or player.swimming else _nearest()
	controls.show_use(car != null or not found.is_empty())
	controls.show_shop(active and car != null and City.in_garage(car.position) and absf(speed) < 3.0)
	if controls.consume_shop() and tuning:
		tuning.open_shop()
		return
	if controls.consume_horn() and car and active:
		main.audio.horn()
		life.scare(car.position, 12.0)
	if not active or not wanted or _entering > 0.0:
		return
	if car:
		leave()
	elif not found.is_empty():
		enter(found)


func _nearest() -> Dictionary:
	var best := {}
	var reach := REACH
	for other in _cars:
		var distance := other.position.distance_to(player.position)
		if distance < reach:
			reach = distance
			best = {"own": other}
	for spot in city.parked:
		var distance: float = (spot.at as Transform3D).origin.distance_to(player.position)
		if distance < reach and not spot in _taken:
			reach = distance
			best = {"parked": spot}
	for traffic in life.cars:
		var node: Node3D = traffic.node
		var distance := node.position.distance_to(player.position)
		if node.visible and distance < reach:
			reach = distance
			best = {"traffic": traffic}
	return best


func enter(found: Dictionary) -> void:
	if found.has("own"):
		car = found.own
		_cars.erase(car)
	elif found.has("parked"):
		var spot: Dictionary = found.parked
		var at: Transform3D = spot.at
		_taken.append(spot)
		spot.solid.disabled = true
		_show_instance(spot, false)
		car = _make(spot.car, at.origin, atan2(at.basis.z.x, at.basis.z.z))
	else:
		var traffic: Dictionary = found.traffic
		var node: Node3D = traffic.node
		car = _make(traffic.name, node.position, node.rotation.y)
		life.cars.erase(traffic)
		node.visible = false
		node.process_mode = Node.PROCESS_MODE_DISABLED
		node.position.y = -100.0
		_hidden_traffic.append(traffic)
	_cars.append(car)
	_last = car
	while _cars.size() > KEPT:
		_cars.pop_front().queue_free()
	speed = 0.0
	_entering = 0.6
	player.model.rotation.y = car.rotation.y + (PI if player._turned else 0.0)
	player.seat(car)
	if not found.has("own"):
		# Someone is at the wheel of a passing car, so bystanders care too.
		main.police.crime("roubo", car.position, found.has("traffic"))
	main.camera_rig.follow(car)
	controls.set_driving(true)
	main.audio.engine(true)


func leave() -> void:
	var at := _exit_spot()
	car.velocity = Vector3.ZERO
	speed = 0.0
	car = null
	_headlight.visible = false
	_smoke.emitting = false
	_entering = 0.0
	player.stand(at)
	main.camera_rig.follow(null)
	controls.set_driving(false)
	main.audio.engine(false)


## Back to the untouched city, for a new game, a loaded save or a knock-out.
func reset() -> void:
	if tuning:
		tuning.cancel()
	if car:
		leave()
	_last = null
	for other in _cars:
		other.queue_free()
	_cars.clear()
	for spot in _taken:
		spot.solid.disabled = false
		_show_instance(spot, true)
	_taken.clear()
	for traffic in _hidden_traffic:
		traffic.node.process_mode = Node.PROCESS_MODE_INHERIT
		life.cars.append(traffic)
	_hidden_traffic.clear()


## The last car used, with its tuning, for the save file.
func snapshot() -> Dictionary:
	if _last == null or not is_instance_valid(_last):
		return {}
	# Parts being tried in the garage are not saved until paid for.
	var tune: Dictionary = tuning.before if tuning and tuning.open and _last == car else _last.get_meta("tune")
	var saved := {"model": _last.get_child(0).get_meta("car"), "tune": tune,
		"x": _last.position.x, "y": _last.position.y, "z": _last.position.z, "yaw": _last.rotation.y,
		"damage": _last.get_meta("damage", 0.0)}
	if _last.has_meta("entry"):
		saved.garage = float(main.menu.data.garage.find(_last.get_meta("entry")))
	return saved


## Puts the saved car back where it was left. Ignores anything odd in the file.
func restore(saved: Variant) -> void:
	if not saved is Dictionary or not str(saved.get("model")) in City.CARS or not saved.get("tune") is Dictionary:
		return
	for key in ["x", "y", "z", "yaw"]:
		if not saved.get(key) is float or not is_finite(saved[key]):
			return
	# A car from the garage stays tied to its entry, so taking it out again moves this one.
	var garage: Array = main.menu.data.garage
	var index := int(saved.get("garage", -1.0))
	var entry: Variant = garage[index] if index >= 0 and index < garage.size() and garage[index].model == saved.model else null
	_last = _make(saved.model, Vector3(saved.x, saved.y, saved.z), saved.yaw, entry.tune if entry else saved.tune.duplicate())
	if entry:
		_last.set_meta("entry", entry)
	_restore_damage(_last, entry.get("damage") if entry else saved.get("damage"))
	_cars.append(_last)


func _restore_damage(body: CharacterBody3D, damage: Variant) -> void:
	if damage is float and is_finite(damage) and damage > 0.0:
		hurt(body, damage)


## Parks a car from the garage near `at`, facing `along`. False when there is no room.
func deliver(entry: Dictionary, at: Vector3, along: Vector3) -> bool:
	if not entry.model in City.CARS:
		return false
	var out: CharacterBody3D
	for other in _cars:
		if other.has_meta("entry") and is_same(other.get_meta("entry"), entry):
			out = other
	if out != null and out == car:
		return false
	for shift in [0.0, 6.0, -6.0, 12.0, -12.0]:
		var spot: Vector3 = main.missions.ground(Vector2(at.x + along.x * shift, at.z + along.z * shift))
		if not _clear(spot, along, out):
			continue
		if out != null:
			_cars.erase(out)
			out.queue_free()
		_last = _make(entry.model, spot, atan2(along.x, along.z), entry.tune)
		_last.set_meta("entry", entry)
		_restore_damage(_last, entry.get("damage"))
		_cars.append(_last)
		return true
	return false


## True when a car fits there; `skip` is the car about to be moved.
func _clear(at: Vector3, along: Vector3, skip: CharacterBody3D) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = 0.9
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	if skip != null:
		query.exclude = [skip.get_rid()]
	for z in [-1.4, 1.4]:
		query.transform = Transform3D(Basis(), at + along * z + Vector3(0, 1.3, 0))
		if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return false
	return true


## The last car used, if it is standing within `reach` of a point.
func parked_near(at: Vector3, reach: float) -> CharacterBody3D:
	if _last == null or not is_instance_valid(_last) or _last == car or _last.position.distance_to(at) > reach:
		return null
	return _last


## Takes a car off the street, into the garage.
func stow(body: CharacterBody3D) -> void:
	_cars.erase(body)
	if _last == body:
		_last = null
	body.queue_free()


## Driver side first, then the other side, behind, and the roof as a last resort.
func _exit_spot() -> Vector3:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	for offset in [Vector3(1.7, 0, 0), Vector3(-1.7, 0, 0), Vector3(0, 0, -3.2), Vector3(0, 0, 3.2)]:
		var at: Vector3 = car.position + car.basis * offset
		query.transform = Transform3D(Basis(), at + Vector3(0, 1.15, 0))
		if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return at + Vector3(0, 0.3, 0)
	return car.position + Vector3(0, 2.0, 0)


func _show_instance(spot: Dictionary, shown: bool) -> void:
	for child in spot.chunk.get_children():
		if child is MultiMeshInstance3D and child.get_meta("model") == spot.id:
			var at: Transform3D = spot.at
			var unit: float = 1.0 / city._shared[spot.id].scale
			var box: AABB = city._load_model(City._car_file(spot.car)).box
			var offset := Vector3(box.get_center().x, box.position.y, box.get_center().z)
			var place := at * Transform3D(Basis(), -offset) * Transform3D(Basis().scaled(Vector3.ONE * unit), Vector3.ZERO)
			place.origin -= child.position
			if not shown:
				place.basis = place.basis.scaled(Vector3.ZERO)
			child.multimesh.set_instance_transform(spot.index, place)


func _make(model_name: String, at: Vector3, yaw: float, tune := {}) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.floor_max_angle = deg_to_rad(50.0)
	body.floor_snap_length = 0.6
	body.floor_constant_speed = true
	body.add_child(CarModel.build(model_name, tune))
	body.set_meta("tune", tune)
	for z in [-1.25, 1.25]:
		var sphere := SphereShape3D.new()
		sphere.radius = 0.75
		var collider := CollisionShape3D.new()
		collider.shape = sphere
		collider.position = Vector3(0, 0.75, z)
		body.add_child(collider)
	body.position = at + Vector3(0, 0.05, 0)
	body.rotation.y = yaw
	add_child(body)
	return body


func _physics_process(delta: float) -> void:
	if car == null or not active:
		return
	_entering = maxf(_entering - delta, 0.0)
	var input: Vector2 = Vector2.ZERO if _entering > 0.0 else controls.get_drive()
	var on_street := absf(car.position.x) < City.HALF and absf(car.position.z) < City.HALF
	var tune: Dictionary = car.get_meta("tune")
	var power := 1.0 + 0.12 * CarModel.value(tune, "engine")
	var control := (1.0 + 0.12 * CarModel.value(tune, "handling")) * Stats.steering(main.menu.data)
	var damage: float = car.get_meta("damage", 0.0)
	var pull := power * condition(damage)
	var throttle := input.y * (pull if input.y > 0.0 else control)
	speed = next_speed(speed, throttle, (TOP_SPEED if on_street else OFF_ROAD_SPEED) * pull, delta)
	# No turning while standing still; calmer steering at high speed.
	var grip := clampf(speed / 7.0, -1.0, 1.0) / (1.0 + absf(speed) / 30.0)
	car.rotation.y -= input.x * TURN_RATE * control * grip * delta
	var forward := car.basis.z
	var fall := -1.0 if car.is_on_floor() else car.velocity.y - GRAVITY * delta
	car.velocity = Vector3(forward.x * speed, fall, forward.z * speed)
	var before := speed
	car.move_and_slide()
	if car.is_on_wall():
		speed = car.get_real_velocity().dot(forward)
		var blow := absf(before) - absf(speed)
		if blow > CRASH_MIN:
			main.audio.crash()
			var worse := minf(damage + (blow - CRASH_MIN) * 1.5, 100.0)
			hurt(car, worse)
			if worse >= 100.0 and damage < 100.0:
				main.missions._announce("O motor quebrou. Vá devagar até a oficina.")
			elif worse >= 50.0 and damage < 50.0:
				main.missions._announce("O carro está soltando fumaça. Passe na oficina.")
	var model: Node3D = car.get_child(0)
	var up := car.basis.inverse() * (car.get_floor_normal() if car.is_on_floor() else Vector3.UP)
	var lean := Basis(Quaternion(Vector3.UP, up.normalized()))
	model.basis = model.basis.slerp(lean, 1.0 - exp(-10.0 * delta)).orthonormalized()
	if car.position.y < -10.0:
		car.position = City.SPAWN
		speed = 0.0
	player.position = car.position
	main.audio.engine_speed(absf(speed) / TOP_SPEED)
	_spin = fmod(_spin + speed / 0.3 * delta, TAU)
	_steer = move_toward(_steer, -input.x * 0.45, 2.5 * delta)
	for wheel: Node3D in model.get_meta("wheels"):
		wheel.rotation = Vector3(_spin, _steer if wheel.position.z > 0.0 else 0.0, 0.0)
	_headlight.visible = sin(main._day_phase) < -0.1
	_headlight.position = car.position + forward * 2.3 + Vector3(0, 0.8, 0)
	_headlight.rotation = Vector3(-0.08, car.rotation.y + PI, 0.0)
	_smoke.emitting = damage >= 50.0
	_smoke.color = Color(0.12, 0.11, 0.1, 0.65) if damage >= 85.0 else Color(0.55, 0.55, 0.55, 0.5)
	_smoke.position = car.position + forward * 1.6 + Vector3(0, 1.0, 0)
	if Water.surface(car.position.x, car.position.z) - car.position.y > 0.9:
		# The engine drowns and the driver swims out.
		main.audio.crash()
		leave()
