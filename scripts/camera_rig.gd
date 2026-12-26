extends Node3D
## Orbit camera that follows the target and pulls in when a wall is in the way.

const SENSITIVITY := 0.005
const STICK_SPEED := 450.0

var target: CharacterBody3D
var controls: Control
var yaw := 0.0
var pitch := -0.22
var _arm: SpringArm3D
var _intro_active := false
var _intro: Tween
var camera: Camera3D
var sensitivity := 1.0
var orbiting := false
var _orbit := 0.0
var vehicle: CharacterBody3D
var showcase := false
var indoors := false
var fitting := false # Looking at the protagonist from the front, beside a shop panel.
var _looked := 0.0


func _ready() -> void:
	_arm = SpringArm3D.new()
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	_arm.shape = probe
	_arm.spring_length = 4.6
	_arm.collision_mask = 1
	_arm.add_excluded_object(target.get_rid())
	add_child(_arm)

	camera = Camera3D.new()
	camera.fov = 68.0
	camera.far = 450.0
	camera.current = true
	_arm.add_child(camera)
	position = target.position + Vector3.UP * 1.55


## Follows a car from behind; null returns to the protagonist on foot.
func follow(car: CharacterBody3D) -> void:
	if vehicle and is_instance_valid(vehicle):
		_arm.remove_excluded_object(vehicle.get_rid())
	vehicle = car
	if car:
		_arm.add_excluded_object(car.get_rid())
		_intro_active = false
		if _intro:
			_intro.kill()


func play_intro(to_yaw := 0.0) -> void:
	if not is_instance_valid(target):
		return
	_intro_active = true
	yaw = to_yaw
	pitch = -0.22
	rotation = Vector3(-0.85, yaw, 0.0)
	position = target.global_position + Vector3(0, 12.0, 0)
	_arm.spring_length = 10.0
	if _intro:
		_intro.kill()
	_intro = create_tween()
	var tween := _intro
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "position", target.global_position + Vector3.UP * 1.55, 2.4)
	tween.tween_property(self, "rotation", Vector3(-0.22, to_yaw, 0.0), 2.4)
	tween.tween_property(_arm, "spring_length", 4.6, 2.4)
	tween.chain().tween_callback(func(): _intro_active = false)


func _process(delta: float) -> void:
	if orbiting:
		# Slow flyover behind the menu. Saved yaw and pitch stay untouched.
		if _intro:
			_intro.kill()
		_intro_active = false
		_orbit = wrapf(_orbit + delta * 0.06, -PI, PI)
		rotation = Vector3(-0.32, _orbit, 0.0)
		# A room has a ceiling, so stay under it.
		position = target.position + Vector3.UP * (1.8 if indoors else 9.0)
		_arm.spring_length = 3.0 if indoors else 18.0
		controls.consume_look()
		return
	if _intro_active:
		return
	if fitting:
		# The model faces +Z; the panel covers the right side of the screen.
		rotation = Vector3(-0.1, 0.0, 0.0)
		_arm.spring_length = 2.6
		position = target.position + Vector3(0.7, 1.15, 0.0)
		controls.consume_look()
		return
	if showcase and vehicle:
		# Slow turn around the car, aimed to its right so the menu does not cover it.
		yaw = wrapf(yaw + delta * 0.35, -PI, PI)
		rotation = Vector3(-0.3, yaw, 0.0)
		_arm.spring_length = 6.5
		position = vehicle.position + Vector3.UP * 0.9 + Basis(Vector3.UP, yaw).x * 1.7
		return
	_arm.spring_length = 7.0 if vehicle else (3.2 if indoors else 4.6)
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	var look: Vector2 = (controls.consume_look() + stick * STICK_SPEED * delta) * sensitivity
	yaw = wrapf(yaw - look.x * SENSITIVITY, -PI, PI)
	pitch = clampf(pitch - look.y * SENSITIVITY, -1.1, 0.35)
	var at := target.position + Vector3.UP * 1.55
	if vehicle:
		_looked = 1.5 if look != Vector2.ZERO else maxf(_looked - delta, 0.0)
		if _looked == 0.0 and vehicle.get_real_velocity().length() > 1.0:
			yaw = lerp_angle(yaw, vehicle.rotation.y + PI, 1.0 - exp(-3.0 * delta))
		at = vehicle.position + Vector3.UP * 2.0
	rotation = Vector3(pitch, yaw, 0.0)
	position = position.lerp(at, 1.0 - exp(-20.0 * delta))
