extends Node3D
## Orbit camera: follows smoothly, pulls back when running, moves in front of walls quickly
## and eases back out.

const SENSITIVITY := 0.005
const HEIGHT := 1.55

var target: CharacterBody3D
var controls: Control
var config
var camera := Camera3D.new()
var yaw := 0.0
var pitch := -0.2
var _length := 3.4
var _probe := SphereShape3D.new()


func _ready() -> void:
	_probe.radius = 0.22
	camera.fov = 68.0
	camera.current = true
	add_child(camera)
	position = target.position + Vector3.UP * HEIGHT
	camera.position = Vector3(0, 0, _length)


func _process(delta: float) -> void:
	var look: Vector2 = controls.consume_look() * SENSITIVITY * config.sensitivity
	yaw = wrapf(yaw - look.x, -PI, PI)
	pitch = clampf(pitch - look.y, -1.1, 0.4)
	rotation = Vector3(pitch, yaw, 0.0)
	position = position.lerp(target.position + Vector3.UP * HEIGHT, 1.0 - exp(-14.0 * delta))
	var running := Vector2(target.velocity.x, target.velocity.z).length() > 3.0
	var wanted := 4.3 if running else 3.4
	var vehicle = target.vehicle
	if vehicle:
		wanted = 4.0 + vehicle.length() * 0.6
		# Swing back behind the car while moving and not being dragged.
		if absf(target.drive_speed) > 3.0 and look == Vector2.ZERO:
			yaw = lerp_angle(yaw, vehicle.rotation.y, 1.0 - exp(-2.0 * delta))

	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform = Transform3D(Basis(), global_position)
	query.motion = global_basis.z * wanted
	query.collision_mask = 1
	query.exclude = [vehicle.solid.get_rid()] if vehicle else []
	var safe: float = get_world_3d().direct_space_state.cast_motion(query)[0] * wanted
	var rate := 25.0 if safe < _length else 3.0
	_length = lerpf(_length, safe, 1.0 - exp(-rate * delta))
	camera.position = Vector3(0, 0, _length)
