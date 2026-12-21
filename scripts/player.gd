extends CharacterBody3D
## Third-person movement using a real rigged retro 32-bit GLB protagonist.

const WALK_SPEED := 2.6
const RUN_SPEED := 6.2
const ACCELERATION := 18.0
const JUMP_VELOCITY := 4.6
const GRAVITY := 12.0
const HERO_MODEL_PATH := "res://assets/characters/player_gta.glb"

var controls: Control
var camera_rig: Node3D
var model: Node3D
var model_animation_player: AnimationPlayer
var _jumped := false
var animation_names := {"idle": "parado", "walk": "andar", "run": "correr", "jump": "pular"}

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(55.0)
	floor_snap_length = 0.3

	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.9
	add_child(collider)

	var scene := load(HERO_MODEL_PATH) as PackedScene
	if scene == null:
		push_error("Costa Viva: modelo 3D do protagonista não foi encontrado.")
		return
	model = scene.instantiate() as Node3D
	if model == null:
		push_error("Costa Viva: falha ao instanciar o modelo 3D do protagonista.")
		return
	add_child(model)
	model.scale = Vector3.ONE
	model_animation_player = _find_animation_player(model)
	if model_animation_player == null:
		push_warning("Costa Viva: modelo carregado sem AnimationPlayer.")
	else:
		_play_character_animation("idle")

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null

func _physics_process(delta: float) -> void:
	if model == null or controls == null or camera_rig == null:
		return
	var input: Vector2 = controls.get_move()
	var direction: Vector3 = Basis(Vector3.UP, camera_rig.yaw) * Vector3(input.x, 0.0, input.y)
	var moving := input.length() > 0.08
	var running: bool = controls.is_running()
	var speed := RUN_SPEED if running else WALK_SPEED
	var target := direction * speed
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, ACCELERATION * delta)
	velocity.x = flat.x
	velocity.z = flat.z

	var jump: bool = controls.consume_jump()
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif jump:
		velocity.y = JUMP_VELOCITY
		_jumped = true
	move_and_slide()

	if direction.length() > 0.05:
		var heading := atan2(-direction.x, -direction.z)
		model.rotation.y = lerp_angle(model.rotation.y, heading + PI, 1.0 - exp(-12.0 * delta))

	if not is_on_floor():
		_play_character_animation("jump" if velocity.y > 0.0 else "idle")
	elif moving:
		_play_character_animation("run" if running else "walk")
	else:
		_play_character_animation("idle")

func consume_jumped() -> bool:
	var jumped := _jumped
	_jumped = false
	return jumped

func _play_character_animation(kind: String) -> void:
	if model_animation_player == null:
		return
	var clip_name: String = animation_names.get(kind, "parado")
	if not model_animation_player.has_animation(clip_name):
		return
	if model_animation_player.current_animation != clip_name:
		model_animation_player.play(clip_name, 0.12)
