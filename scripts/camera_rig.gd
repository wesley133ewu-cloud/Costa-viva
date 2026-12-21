extends Node3D
## Orbit camera that follows the target and pulls in when a wall is in the way.

const SENSITIVITY := 0.005

var target: CharacterBody3D
var controls: Control
var yaw := 0.0
var pitch := -0.22


func _ready() -> void:
	var arm := SpringArm3D.new()
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	arm.shape = probe
	arm.spring_length = 4.6
	arm.collision_mask = 1
	arm.add_excluded_object(target.get_rid())
	add_child(arm)

	var camera := Camera3D.new()
	camera.fov = 68.0
	camera.far = 450.0
	camera.current = true
	arm.add_child(camera)
	position = target.position + Vector3.UP * 1.55


func _process(delta: float) -> void:
	var look: Vector2 = controls.consume_look()
	yaw = wrapf(yaw - look.x * SENSITIVITY, -PI, PI)
	pitch = clampf(pitch - look.y * SENSITIVITY, -1.1, 0.35)
	rotation = Vector3(pitch, yaw, 0.0)
	position = position.lerp(target.position + Vector3.UP * 1.55, 1.0 - exp(-20.0 * delta))
