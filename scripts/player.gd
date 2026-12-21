extends CharacterBody3D
## Third-person movement, relative to the camera direction.

const CharacterModel := preload("res://scripts/character_model.gd")
const PSX_CHARACTER_PATH := "res://assets/characters/simple-character-psx.glb"

const WALK_SPEED := 2.6
const RUN_SPEED := 6.2
const ACCELERATION := 18.0
const JUMP_VELOCITY := 4.6
const GRAVITY := 12.0

var controls: Control
var camera_rig: Node3D
var model: Node3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	# Lets the capsule climb the 12 cm curbs.
	floor_max_angle = deg_to_rad(55.0)
	floor_snap_length = 0.3

	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.9
	add_child(collider)

	# Use the imported PSX model when it exists; keep the procedural model as fallback.
	if ResourceLoader.exists(PSX_CHARACTER_PATH):
		var character_scene := load(PSX_CHARACTER_PATH) as PackedScene
		if character_scene != null:
			model = character_scene.instantiate() as Node3D
	if model == null:
		model = CharacterModel.new()
	add_child(model)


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
	if model is CharacterModel:
		(model as CharacterModel).animate(Vector2(velocity.x, velocity.z).length(), is_on_floor(), delta)
