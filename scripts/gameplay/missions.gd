extends Node3D
## Endless deliveries: reach the beacon, get paid, get the next address.

var city
var player
var config
var target := Vector3.ZERO
var _beacon := MeshInstance3D.new()
var _sound := AudioStreamPlayer.new()
var _reward := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.2
	mesh.bottom_radius = 1.2
	mesh.height = 14.0
	mesh.cap_top = false
	mesh.cap_bottom = false
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(1.0, 0.75, 0.1, 0.28)
	mesh.material = material
	_beacon.mesh = mesh
	add_child(_beacon)
	_sound.stream = load("res://assets/audio/cash.wav")
	add_child(_sound)


func distance() -> float:
	return Vector2(target.x - player.position.x, target.z - player.position.z).length()


func next() -> void:
	var far: Array = city.doors.filter(func(d: Vector3) -> bool:
		var away := d.distance_to(player.position)
		return away > 45.0 and away < 170.0)
	if far.is_empty():
		return
	target = far[_rng.randi() % far.size()]
	_reward = 20 + int(distance() * 0.6)
	_beacon.position = target + Vector3(0, 7, 0)


func _process(_delta: float) -> void:
	if target == Vector3.ZERO:
		if city.is_loaded:
			next()
	elif distance() < (7.0 if player.vehicle else 2.2):
		config.set_value("money", config.money + _reward)
		_sound.play()
		next()
