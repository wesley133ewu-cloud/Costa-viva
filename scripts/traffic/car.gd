extends Node3D
## A drivable vehicle body: visuals, wheels, lights and collision. Who decides speed and steering
## is separate (traffic AI today, the player in a later update).

const CarMesh := preload("res://scripts/traffic/car_mesh.gd")

var speed := 0.0
var type := 0
var _wheels: Array[Node3D] = []
var _body := MeshInstance3D.new()
var _brakes := Node3D.new()
var engine := AudioStreamPlayer3D.new()
var driver_door := Marker3D.new()
var solid := AnimatableBody3D.new()
var _spin := 0.0


func setup(mats, car_type: int, color_index: int) -> void:
	type = car_type
	var info: Dictionary = CarMesh.TYPES[type]
	_body.mesh = CarMesh.body(mats, type, color_index)
	add_child(_body)
	for at in CarMesh.wheel_positions(type):
		var wheel := MeshInstance3D.new()
		wheel.mesh = CarMesh.wheel(mats)
		wheel.position = at
		wheel.visibility_range_end = 70.0
		add_child(wheel)
		_wheels.append(wheel)
	var lens := BoxMesh.new()
	lens.size = Vector3(0.34, 0.15, 0.04)
	lens.material = mats.brakelight
	for side in [-1.0, 1.0]:
		var light := MeshInstance3D.new()
		light.mesh = lens
		light.position = Vector3(side * (info.w / 2 - 0.26), 0.68, info.l / 2 + 0.045)
		_brakes.add_child(light)
	_brakes.visible = false
	add_child(_brakes)
	solid.sync_to_physics = false
	var shape := BoxShape3D.new()
	shape.size = Vector3(info.w, 1.4, info.l)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.8
	solid.add_child(collider)
	add_child(solid)
	driver_door.position = Vector3(-info.w / 2 - 0.6, 0, -0.2)
	add_child(driver_door)
	engine.position.y = 0.7
	engine.max_distance = 35.0
	engine.unit_size = 5.0
	add_child(engine)


func length() -> float:
	return CarMesh.TYPES[type].l


func advance(new_speed: float, steer: float, delta: float) -> void:
	_brakes.visible = absf(new_speed) < absf(speed) - 0.5 * delta or absf(new_speed) < 0.2
	speed = new_speed
	_spin = fmod(_spin - speed * delta / 0.36, TAU)
	for i in 4:
		_wheels[i].rotation = Vector3(_spin, steer if i < 2 else 0.0, 0.0)
	engine.pitch_scale = 0.8 + absf(speed) * 0.09
