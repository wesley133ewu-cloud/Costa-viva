extends CharacterBody3D
## Third-person movement and animation of a swappable rigged protagonist.

signal punched(origin: Vector3, forward: Vector3)
signal knocked_out
signal stepped

const Hero := preload("res://scripts/hero_model.gd")
const Water := preload("res://scripts/water.gd")
const Look := preload("res://scripts/look.gd")

const WALK_SPEED := 2.6
const RUN_SPEED := 6.2
const ACCELERATION := 18.0
const JUMP_VELOCITY := 4.6
const GRAVITY := 12.0
const DODGE_TIME := 0.55
const DODGE_SPEED := 6.5

var controls: Control
var camera_rig: Node3D
var model: Node3D
var model_animation_player: AnimationPlayer
var model_id := ""
var health := 100.0
var seated := false
var outfit := "" # Bought clothes and haircut; only the default hero wears them.
var hair := ""
var tint := "preto"
var stamina := 1.0 # Speed multiplier from fitness.
var toughness := 1.0 # Damage taken, lower with strength.
var swimming := false
var _step_time := 0.0
var _collider: CollisionShape3D
var _calm_time := 0.0
var _clips := {}
var _turned := false
var _jumped := false
var _punch_left := 0.0
var blocking := false
var finisher := false # The third punch of a chain hits twice as hard.
var _chain := 0
var _chain_left := 0.0
var _dodge := 0.0
var _dodge_way := Vector3.ZERO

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
	_collider = collider

	set_model(model_id, _turned)


## Swaps the protagonist. Falls back to the default hero if the file is unusable.
func set_model(id: String, turned: bool) -> void:
	var built := Hero.build(id)
	if built.is_empty():
		id = ""
		built = Hero.build(id)
	var facing := model.rotation.y - (PI if _turned else 0.0) if model else 0.0
	if model:
		model.queue_free()
	model_id = id
	_turned = turned
	_punch_left = 0.0
	model = built.node
	model_animation_player = built.player
	_clips = built.clips
	model.rotation.y = facing + (PI if turned else 0.0)
	add_child(model)
	dress(outfit, hair, tint)
	_play_character_animation("idle")


func dress(new_outfit: String, new_hair: String, new_tint: String) -> void:
	outfit = new_outfit
	hair = new_hair
	tint = new_tint
	if model and model_id == "":
		Look.apply(model, outfit, hair, tint)


func _physics_process(delta: float) -> void:
	if model == null or controls == null or camera_rig == null:
		return
	_punch_left = maxf(_punch_left - delta, 0.0)
	_calm_time += delta
	if _calm_time > 6.0:
		health = minf(health + 4.0 * delta, 100.0)
	var water := Water.surface(position.x, position.z)
	# Chest deep to start, a bit less to stand up again.
	swimming = water - position.y > (0.9 if swimming else 1.15)
	_dodge = maxf(_dodge - delta, 0.0)
	_chain_left = maxf(_chain_left - delta, 0.0)
	blocking = controls.is_blocking() and is_on_floor() and not swimming
	if controls.consume_punch() and not blocking and _punch_left == 0.0 and is_on_floor() and not swimming and _clips.has("punch"):
		_chain = _chain % 3 + 1 if _chain_left > 0.0 else 1
		finisher = _chain == 3
		var kind := "punch2" if _chain > 1 and _clips.has("punch2") else "punch"
		_punch_left = model_animation_player.get_animation(_clips[kind]).length
		_chain_left = _punch_left + 0.6
		_play_character_animation(kind)
		var yaw := model.rotation.y - (PI if _turned else 0.0)
		punched.emit(position, Vector3(sin(yaw), 0, cos(yaw)))
	var input: Vector2 = controls.get_move()
	if _punch_left > 0.0:
		input = Vector2.ZERO
	var direction: Vector3 = Basis(Vector3.UP, camera_rig.yaw) * Vector3(input.x, 0.0, input.y)
	var moving := input.length() > 0.08
	var running: bool = controls.is_running()
	var speed := RUN_SPEED if running else WALK_SPEED
	if swimming:
		speed = 3.6 if running else 2.2
	if running:
		speed *= stamina
	var target := direction * speed
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, ACCELERATION * delta)
	velocity.x = flat.x
	velocity.z = flat.z

	var jump: bool = controls.consume_jump() and _punch_left == 0.0
	if blocking:
		if jump and _dodge == 0.0:
			# Toward the stick, or away from whatever is in front.
			var facing := model.rotation.y - (PI if _turned else 0.0)
			_dodge_way = direction.normalized() if moving else -Vector3(sin(facing), 0, cos(facing))
			_dodge = DODGE_TIME
		jump = false
		velocity.x *= 0.3
		velocity.z *= 0.3
	if _dodge > 0.0:
		velocity.x = _dodge_way.x * DODGE_SPEED
		velocity.z = _dodge_way.z * DODGE_SPEED
	floor_snap_length = 0.0 if swimming else 0.3
	if swimming:
		# Buoyancy holds the shoulders at the surface.
		var rise := clampf((water - 1.2 - position.y) * 3.0, -3.0, 2.5)
		velocity.y = move_toward(velocity.y, rise, 14.0 * delta)
		if Water.falling(position.x, position.z):
			velocity.z = 6.0
	elif not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif jump:
		velocity.y = JUMP_VELOCITY
		_jumped = true
	move_and_slide()

	if direction.length() > 0.05:
		var heading := atan2(-direction.x, -direction.z)
		model.rotation.y = lerp_angle(model.rotation.y, heading + PI + (PI if _turned else 0.0), 1.0 - exp(-12.0 * delta))

	if moving and is_on_floor() and not swimming:
		_step_time += delta
		if _step_time > (0.3 if running else 0.48):
			_step_time = 0.0
			stepped.emit()
	# The swim clips are drawn around the water line, not around the feet.
	var afloat := swimming and model_animation_player.has_animation("Swim_Idle")
	model.position.y = move_toward(model.position.y, water - position.y + 0.14 if afloat else 0.0, 5.0 * delta)
	if _punch_left > 0.0:
		return
	if _dodge > 0.0 and model_animation_player.has_animation("Roll"):
		if model_animation_player.current_animation != "Roll":
			model_animation_player.play("Roll", 0.08, model_animation_player.get_animation("Roll").length / DODGE_TIME)
		return
	if blocking and model_animation_player.has_animation("Sword_Idle"):
		if model_animation_player.current_animation != "Sword_Idle":
			model_animation_player.get_animation("Sword_Idle").loop_mode = Animation.LOOP_LINEAR
			model_animation_player.play("Sword_Idle", 0.12)
		return
	if swimming:
		var stroke := "Swim_Fwd" if moving else "Swim_Idle"
		if model_animation_player.has_animation(stroke):
			if model_animation_player.current_animation != stroke:
				model_animation_player.play(stroke, 0.25)
		else:
			_play_character_animation("walk")
	elif not is_on_floor():
		# A short step off a curb is not a jump.
		if velocity.y > 0.0 or velocity.y < -2.0:
			_play_character_animation("jump")
	elif moving:
		_play_character_animation("run" if running else "walk")
	else:
		_play_character_animation("idle")

## Plays the sit-down clip beside the door, then stays hidden inside the car.
func seat(_car: Node3D) -> void:
	seated = true
	swimming = false
	model.position.y = 0.0
	set_physics_process(false)
	_collider.disabled = true
	velocity = Vector3.ZERO
	if model_animation_player.has_animation("Sitting_Enter"):
		model_animation_player.play("Sitting_Enter", 0.12)
	get_tree().create_timer(0.55).timeout.connect(func():
		if seated:
			model.visible = false)


func stand(at: Vector3) -> void:
	seated = false
	position = at
	_collider.disabled = false
	model.visible = true
	_play_character_animation("idle")
	set_physics_process(true)


func take_damage(amount: float) -> void:
	# The car protects its driver.
	# A roll is out of reach, and a guard takes most of a blow.
	if seated or _dodge > 0.0:
		return
	_calm_time = 0.0
	health = maxf(health - amount * toughness * (0.2 if blocking else 1.0), 0.0)
	if health == 0.0:
		knocked_out.emit()

func consume_jumped() -> bool:
	var jumped := _jumped
	_jumped = false
	return jumped

func _play_character_animation(kind: String) -> void:
	var clip: String = _clips.get(kind, _clips.get("walk" if kind == "run" else "idle", ""))
	if clip != "" and model_animation_player.current_animation != clip:
		model_animation_player.play(clip, 0.12)
