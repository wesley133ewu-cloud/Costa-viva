extends Node3D
## Jointed humanoid with procedural idle, walk, run and jump poses. Faces -Z.

@export var skin := Color(0.62, 0.43, 0.3)
@export var hair := Color(0.08, 0.05, 0.03)
@export var shirt := Color(0.85, 0.32, 0.2)
@export var pants := Color(0.12, 0.17, 0.27)
@export var shoes := Color(0.9, 0.9, 0.88)

var _phase := 0.0
var _body: Node3D
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []


func _ready() -> void:
	_body = _joint(self, Vector3.ZERO)
	_capsule(_body, 0.2, 0.68, Vector3(0, 1.22, 0), shirt, Vector3(1.1, 1.0, 0.72))
	_capsule(_body, 0.17, 0.36, Vector3(0, 0.93, 0), pants, Vector3(1.05, 1.0, 0.8))
	_capsule(_body, 0.06, 0.18, Vector3(0, 1.57, 0), skin)
	_capsule(_body, 0.135, 0.31, Vector3(0, 1.72, 0), skin)
	_capsule(_body, 0.145, 0.29, Vector3(0, 1.79, 0.025), hair, Vector3(1.0, 0.75, 1.0))
	for side in [-1.0, 1.0]:
		var hip := _joint(_body, Vector3(0.11 * side, 0.92, 0))
		_capsule(hip, 0.095, 0.5, Vector3(0, -0.22, 0), pants)
		var knee := _joint(hip, Vector3(0, -0.44, 0))
		_capsule(knee, 0.075, 0.48, Vector3(0, -0.21, 0), pants)
		_capsule(knee, 0.075, 0.27, Vector3(0, -0.425, -0.06), shoes, Vector3.ONE, PI / 2.0)
		_hips.append(hip)
		_knees.append(knee)

		var shoulder := _joint(_body, Vector3(0.29 * side, 1.45, 0))
		_capsule(shoulder, 0.07, 0.34, Vector3(0, -0.13, 0), shirt)
		var elbow := _joint(shoulder, Vector3(0, -0.29, 0))
		_capsule(elbow, 0.052, 0.32, Vector3(0, -0.13, 0), skin)
		_capsule(elbow, 0.048, 0.13, Vector3(0, -0.32, 0), skin)
		_shoulders.append(shoulder)
		_elbows.append(elbow)


func animate(speed: float, grounded: bool, delta: float) -> void:
	var gait := clampf(speed / 6.2, 0.0, 1.0)
	_phase = fmod(_phase + delta * (2.0 + speed * 1.5), TAU)
	var moving := clampf(speed / 1.0, 0.0, 1.0)
	var blend := 1.0 - exp(-18.0 * delta)
	for i in 2:
		var p := _phase + PI * i
		var hip := sin(p) * lerpf(0.45, 0.85, gait) * moving
		var knee := -maxf(0.0, cos(p)) * lerpf(0.7, 1.5, gait) * moving
		var arm := -sin(p) * lerpf(0.35, 0.8, gait) * moving
		var elbow := 0.15 + gait * 1.2
		if not grounded:
			hip = 0.6 if i == 0 else -0.15
			knee = -0.9
			arm = 0.5
		_hips[i].rotation.x = lerpf(_hips[i].rotation.x, hip, blend)
		_knees[i].rotation.x = lerpf(_knees[i].rotation.x, knee, blend)
		_shoulders[i].rotation.x = lerpf(_shoulders[i].rotation.x, arm, blend)
		_elbows[i].rotation.x = lerpf(_elbows[i].rotation.x, elbow, blend)
	var breathing := sin(Time.get_ticks_msec() * 0.002) * 0.006 * (1.0 - moving)
	_body.position.y = absf(cos(_phase)) * 0.06 * moving + breathing
	_body.rotation.x = -0.18 * gait


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	parent.add_child(joint)
	return joint


func _capsule(parent: Node3D, radius: float, height: float, at: Vector3, color: Color,
		stretch := Vector3.ONE, tilt := 0.0) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 4
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = Transform3D(Basis(Vector3.RIGHT, tilt).scaled(stretch), at)
	parent.add_child(instance)
