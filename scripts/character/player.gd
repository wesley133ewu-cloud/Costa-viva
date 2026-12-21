extends CharacterBody3D
## Third-person movement, relative to the camera direction.

signal stepped

const City := preload("res://scripts/world/city.gd")
const Car := preload("res://scripts/traffic/car.gd")
const TOP_SPEED := 17.0

const Humanoid := preload("res://scripts/character/humanoid.gd")

const WALK_SPEED := 2.0
const RUN_SPEED := 5.2
const ACCELERATION := 14.0
const JUMP_VELOCITY := 4.6
const GRAVITY := 12.0

var controls: Control
var camera_rig: Node3D
var model: Humanoid
var vehicle: Car
var drive_speed := 0.0
var _collider := CollisionShape3D.new()
var _capsule := CapsuleShape3D.new()
var _stride := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	# Lets the capsule climb the 12 cm curbs.
	floor_max_angle = deg_to_rad(55.0)
	floor_snap_length = 0.3
	_capsule.radius = 0.32
	_capsule.height = 1.8
	_collider.shape = _capsule
	_collider.position.y = 0.9
	add_child(_collider)


func enter(car: Car) -> void:
	vehicle = car
	drive_speed = 0.0
	add_collision_exception_with(car.solid)
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 1.2, car.length())
	_collider.shape = box
	# Raised so the box clears the curbs.
	_collider.position.y = 0.85
	_collider.rotation.y = car.rotation.y
	position = car.position
	velocity = Vector3.ZERO
	model.visible = false
	if car.engine.stream:
		car.engine.play()


func leave() -> void:
	var car := vehicle
	var side := car.basis.x * 1.8
	var at := car.position - side
	# Driver side first; the other one if a wall is there.
	var probe := PhysicsPointQueryParameters3D.new()
	probe.position = at + Vector3.UP
	probe.collision_mask = 1
	if not get_world_3d().direct_space_state.intersect_point(probe).is_empty():
		at = car.position + side
	car.advance(0.0, 0.0, 0.1)
	car.engine.stop()
	vehicle = null
	_collider.shape = _capsule
	_collider.position.y = 0.9
	_collider.rotation.y = 0.0
	position = at + Vector3.UP * 0.2
	velocity = Vector3.ZERO
	model.visible = true
	remove_collision_exception_with(car.solid)


func _drive(delta: float) -> void:
	var input: Vector2 = controls.get_move()
	var braking: bool = controls.consume_jump()
	var target := -input.y * (TOP_SPEED if input.y < 0.0 else 5.0)
	var rate := 9.0 if target * drive_speed < 0.0 else 6.0
	if braking or controls.is_braking():
		target = 0.0
		rate = 18.0
	drive_speed = move_toward(drive_speed, target, rate * delta)
	vehicle.rotation.y -= input.x * clampf(drive_speed / 5.0, -1.0, 1.0) * 1.7 * delta
	var forward := -vehicle.basis.z
	_collider.rotation.y = vehicle.rotation.y
	velocity = forward * drive_speed
	move_and_slide()
	drive_speed = get_real_velocity().dot(forward)
	var on_road := absf(fposmod(position.x, City.PITCH) - City.PITCH / 2) > City.BLOCK / 2 \
		or absf(fposmod(position.z, City.PITCH) - City.PITCH / 2) > City.BLOCK / 2
	position.y = 0.0 if on_road else City.CURB
	vehicle.position = position
	vehicle.advance(drive_speed, -input.x * 0.5, delta)


func set_appearance(appearance: String) -> void:
	var heading := 0.0
	if model:
		heading = model.rotation.y
		model.queue_free()
	model = Humanoid.new()
	add_child(model)
	model.setup(appearance)
	model.rotation.y = heading


func _physics_process(delta: float) -> void:
	if vehicle:
		_drive(delta)
		return
	var input: Vector2 = controls.get_move()
	var direction: Vector3 = Basis(Vector3.UP, camera_rig.yaw) * Vector3(input.x, 0.0, input.y)
	var speed := RUN_SPEED if controls.is_running() else WALK_SPEED
	var target := direction * speed

	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, ACCELERATION * delta)
	velocity.x = flat.x
	velocity.z = flat.z

	var jump: bool = controls.consume_jump()
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif jump:
		velocity.y = JUMP_VELOCITY

	move_and_slide()

	if direction.length() > 0.05:
		var heading := atan2(-direction.x, -direction.z)
		model.rotation.y = lerp_angle(model.rotation.y, heading, 1.0 - exp(-12.0 * delta))
	var ground_speed := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	model.animate(ground_speed, is_on_floor())
	if is_on_floor() and ground_speed > 0.4:
		_stride += ground_speed * delta
		if _stride > (0.75 if ground_speed < 2.7 else 1.35):
			_stride = 0.0
			stepped.emit()
