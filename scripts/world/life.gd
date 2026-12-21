extends Node3D
## Background life that costs a handful of draw calls: bird flocks and boats.

const Geo := preload("res://scripts/world/geo.gd")

var mats
var _flocks: Array[Node3D] = []
var _boats: Array[Node3D] = []
var _time := 0.0


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/bird.gdshader")
	var wings := Geo.new()
	for side in [-1.0, 1.0]:
		wings.tri(material, [Vector3(0, 0, -0.12), Vector3(side * 0.6, 0, 0.08), Vector3(0, 0, 0.14)],
			[Vector3.UP, Vector3.UP, Vector3.UP], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Color.WHITE)
	var bird := wings.mesh()
	for f in 4:
		var flock := Node3D.new()
		flock.position = Vector3(rng.randf_range(-80, 80), rng.randf_range(22, 40), rng.randf_range(-60, 130))
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = bird
		multi.instance_count = 9
		for i in 9:
			multi.set_instance_transform(i, Transform3D(Basis(), Vector3(18.0 + rng.randf_range(-4, 4), rng.randf_range(-2, 2), rng.randf_range(-5, 5))))
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		flock.add_child(node)
		add_child(flock)
		_flocks.append(flock)
	for n in 3:
		var hull := Geo.new()
		var paint: Color = [Color("d8432f"), Color("1f6fb0"), Color("e8a317")][n]
		hull.box(mats.gloss, Vector3(0, 0.45, 0), Vector3(2.4, 0.9, 7.0), paint)
		hull.tube(mats.gloss, Vector3(0, 0.45, -3.5), Vector3(0, 0.6, -5.0), 1.1, 0.05, paint, 4)
		hull.box(mats.plain, Vector3(0, 1.4, 1.2), Vector3(1.8, 1.1, 2.2), Color(0.95, 0.95, 0.92))
		hull.tube(mats.metal, Vector3(0, 0.9, -1.0), Vector3(0, 6.0, -1.0), 0.07, 0.05, Color(0.8, 0.8, 0.8), 6)
		var boat := Node3D.new()
		hull.commit(boat, false)
		boat.position = Vector3(-70 + n * 65, -0.1, 185 + (n % 2) * 25)
		add_child(boat)
		_boats.append(boat)


func _process(delta: float) -> void:
	_time += delta
	for i in _flocks.size():
		_flocks[i].rotation.y += delta * (0.22 + i * 0.05)
	for i in _boats.size():
		var boat := _boats[i]
		boat.position.x = wrapf(boat.position.x + delta * (1.0 + i * 0.4), -200.0, 200.0)
		boat.position.y = -0.1 + sin(_time * 1.3 + i) * 0.12
		boat.rotation = Vector3(0, -PI / 2, sin(_time + i * 2.0) * 0.04)
