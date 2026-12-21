extends Node3D
## Orbit camera that follows the target and pulls in when a wall is in the way.

const SENSITIVITY := 0.005

var target: CharacterBody3D
var controls: Control
var yaw := 0.0
var pitch := -0.22
var _arm: SpringArm3D
var _intro_active := false


func _ready() -> void:
	_arm = SpringArm3D.new()
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	_arm.shape = probe
	_arm.spring_length = 4.6
	_arm.collision_mask = 1
	_arm.add_excluded_object(target.get_rid())
	add_child(_arm)

	var camera := Camera3D.new()
	camera.fov = 68.0
	camera.far = 450.0
	camera.current = true
	_arm.add_child(camera)
	position = target.position + Vector3.UP * 1.55


func play_intro() -> void:
	if not is_instance_valid(target):
		return
	_intro_active = true
	yaw = 0.0
	pitch = -0.85
	rotation = Vector3(pitch, yaw, 0.0)
	position = target.global_position + Vector3(0, 12.0, 0)
	_arm.spring_length = 10.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "position", target.global_position + Vector3.UP * 1.55, 2.4)
	tween.tween_property(self, "rotation", Vector3(-0.22, 0.0, 0.0), 2.4)
	tween.tween_property(_arm, "spring_length", 4.6, 2.4)
	tween.chain().tween_callback(func(): _intro_active = false)


func _process(delta: float) -> void:
	if _intro_active:
		return
	var look: Vector2 = controls.consume_look()
	yaw = wrapf(yaw - look.x * SENSITIVITY, -PI, PI)
	pitch = clampf(pitch - look.y * SENSITIVITY, -1.1, 0.35)
	rotation = Vector3(pitch, yaw, 0.0)
	position = position.lerp(target.position + Vector3.UP * 1.55, 1.0 - exp(-20.0 * delta))
