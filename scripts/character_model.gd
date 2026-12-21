extends Node3D
## Personagem urbano low-poly estilo PS1, com jaqueta e animações procedurais.

@export var skin := Color(0.57, 0.38, 0.27)
@export var hair := Color(0.035, 0.03, 0.028)
@export var shirt := Color(0.045, 0.055, 0.075)
@export var pants := Color(0.12, 0.2, 0.31)
@export var shoes := Color(0.82, 0.83, 0.8)

var _phase := 0.0
var _body: Node3D
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []


func _ready() -> void:
	_body = _joint(self, Vector3.ZERO)
	# Tronco em camadas para dar volume de roupa, cintura e gola.
	_capsule(_body, 0.235, 0.72, Vector3(0, 1.28, 0), shirt, Vector3(1.18, 1.0, 0.78))
	# Jaqueta aberta, com painéis frontais, gola, zíper e bolsos.
	_box(_body, Vector3(0.115, 0.57, 0.045), Vector3(-0.067, 1.28, -0.205), Color(0.075, 0.085, 0.105))
	_box(_body, Vector3(0.115, 0.57, 0.045), Vector3(0.067, 1.28, -0.205), Color(0.075, 0.085, 0.105))
	_box(_body, Vector3(0.012, 0.48, 0.012), Vector3(0, 1.29, -0.233), Color(0.48, 0.46, 0.39))
	_box(_body, Vector3(0.13, 0.07, 0.07), Vector3(-0.075, 1.62, -0.13), Color(0.11, 0.12, 0.14))
	_box(_body, Vector3(0.13, 0.07, 0.07), Vector3(0.075, 1.62, -0.13), Color(0.11, 0.12, 0.14))
	_box(_body, Vector3(0.09, 0.09, 0.018), Vector3(-0.13, 1.18, -0.237), Color(0.12, 0.13, 0.15))
	_box(_body, Vector3(0.09, 0.09, 0.018), Vector3(0.13, 1.18, -0.237), Color(0.12, 0.13, 0.15))
	_capsule(_body, 0.18, 0.34, Vector3(0, 0.91, 0), pants, Vector3(1.08, 1.0, 0.82))
	_capsule(_body, 0.07, 0.15, Vector3(0, 1.63, -0.015), Color(0.16, 0.17, 0.18))
	_capsule(_body, 0.14, 0.3, Vector3(0, 1.76, 0), skin)
	# Cabelo curto com volume superior e laterais.
	_sphere(_body, Vector3(0, 1.91, 0.025), Vector3(0.15, 0.12, 0.15), hair)
	_sphere(_body, Vector3(0, 1.82, 0.105), Vector3(0.145, 0.075, 0.07), hair)
	# Olhos, sobrancelhas, nariz e orelhas voltados para a frente (-Z).
	for side in [-1.0, 1.0]:
		_sphere(_body, Vector3(side * 0.055, 1.78, -0.128), Vector3(0.018, 0.022, 0.012), Color(0.035, 0.03, 0.025))
		_box(_body, Vector3(0.045, 0.012, 0.018), Vector3(side * 0.055, 1.815, -0.13), hair)
		_sphere(_body, Vector3(side * 0.145, 1.76, 0), Vector3(0.035, 0.055, 0.035), skin)
	_sphere(_body, Vector3(0, 1.72, -0.145), Vector3(0.025, 0.04, 0.035), skin)
	# Barra discreta do cinto e costuras laterais.
	_box(_body, Vector3(0.34, 0.045, 0.2), Vector3(0, 1.0, -0.005), Color(0.055, 0.06, 0.065))
	_box(_body, Vector3(0.065, 0.055, 0.018), Vector3(0, 1.0, -0.112), Color(0.55, 0.48, 0.31))

	for side in [-1.0, 1.0]:
		var hip := _joint(_body, Vector3(0.115 * side, 0.91, 0))
		_capsule(hip, 0.105, 0.52, Vector3(0, -0.22, 0), pants, Vector3(1.0, 1.0, 0.95))
		var knee := _joint(hip, Vector3(0, -0.44, 0))
		_capsule(knee, 0.082, 0.48, Vector3(0, -0.21, 0), pants)
		_capsule(knee, 0.08, 0.27, Vector3(0, -0.425, -0.065), shoes, Vector3(1.0, 0.72, 1.2), PI / 2.0)
		_box(knee, Vector3(0.17, 0.055, 0.31), Vector3(0, -0.49, -0.08), Color(0.12, 0.13, 0.14))
		_hips.append(hip)
		_knees.append(knee)

		var shoulder := _joint(_body, Vector3(0.3 * side, 1.48, 0))
		_capsule(shoulder, 0.085, 0.38, Vector3(0, -0.14, 0), shirt)
		var elbow := _joint(shoulder, Vector3(0, -0.31, 0))
		_capsule(elbow, 0.06, 0.34, Vector3(0, -0.14, 0), skin)
		_capsule(elbow, 0.052, 0.13, Vector3(0, -0.32, -0.01), skin)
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
	mesh.radial_segments = 10
	mesh.rings = 4
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = Transform3D(Basis(Vector3.RIGHT, tilt).scaled(stretch), at)
	parent.add_child(instance)


func _sphere(parent: Node3D, at: Vector3, scale: Vector3, color: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.scale = scale
	parent.add_child(instance)


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
