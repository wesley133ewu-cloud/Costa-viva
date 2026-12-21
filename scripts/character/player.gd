extends CharacterBody3D
## Third-person movement, relative to the camera direction.

signal stepped

const Humanoid := preload("res://scripts/character/humanoid.gd")

const WALK_SPEED := 2.0
const RUN_SPEED := 5.2
const ACCELERATION := 14.0
const JUMP_VELOCITY := 4.6
const GRAVITY := 12.0

var controls: Control
var camera_rig: Node3D
var model: Humanoid
var _stride := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	# Lets the capsule climb the 12 cm curbs.
	floor_max_angle = deg_to_rad(55.0)
	floor_snap_length = 0.3
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.8
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.9
	add_child(collider)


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
