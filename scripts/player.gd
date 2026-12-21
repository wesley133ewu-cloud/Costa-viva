extends CharacterBody3D
## Third-person movement, using the camera direction and an animated GLB protagonist.

const CharacterModel := preload("res://scripts/character_model.gd")
const HERO_MODEL_DATA := "res://assets/characters/costa-viva-hero.glb.b64"

const WALK_SPEED := 2.6
const RUN_SPEED := 6.2
const ACCELERATION := 18.0
const JUMP_VELOCITY := 4.6
const GRAVITY := 12.0

var controls: Control
var camera_rig: Node3D
var model: Node3D
var external_model := false
var model_animation_player: AnimationPlayer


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

	# Usa o protagonista urbano low-poly com jaqueta, criado no próprio projeto.
	# Não carrega o GLB genérico que estava substituindo o personagem escolhido.
	model = CharacterModel.new()
	external_model = false
	add_child(model)


func _load_hero_model() -> Node3D:
	if not FileAccess.file_exists(HERO_MODEL_DATA):
		return null
	var encoded := FileAccess.get_file_as_string(HERO_MODEL_DATA).strip_edges()
	var glb_bytes := Marshalls.base64_to_raw(encoded)
	if glb_bytes.is_empty():
		push_warning("Costa Viva: arquivo do protagonista vazio ou inválido.")
		return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_buffer(glb_bytes, "", state)
	if error != OK:
		push_warning("Costa Viva: não foi possível carregar o protagonista GLB.")
		return null
	return document.generate_scene(state) as Node3D


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _physics_process(delta: float) -> void:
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

	move_and_slide()

	if direction.length() > 0.05:
		var heading := atan2(-direction.x, -direction.z)
		var yaw_offset := PI if external_model else 0.0
		model.rotation.y = lerp_angle(model.rotation.y, heading + yaw_offset, 1.0 - exp(-12.0 * delta))

	if external_model:
		_update_external_animation(moving, running)
	elif model is CharacterModel:
		(model as CharacterModel).animate(Vector2(velocity.x, velocity.z).length(), is_on_floor(), delta)


func _update_external_animation(moving: bool, running: bool) -> void:
	if model_animation_player == null:
		return
	var animation_name := "idle"
	if not is_on_floor():
		animation_name = "jump" if velocity.y > 0.0 else "fall"
	elif moving:
		animation_name = "run" if running else "walk"
	if not model_animation_player.has_animation(animation_name):
		animation_name = "idle"
	if model_animation_player.has_animation(animation_name) and model_animation_player.current_animation != animation_name:
		var clip := model_animation_player.get_animation(animation_name)
		clip.loop_mode = Animation.LOOP_LINEAR if animation_name in ["idle", "walk", "run"] else Animation.LOOP_NONE
		model_animation_player.play(animation_name, 0.15)
