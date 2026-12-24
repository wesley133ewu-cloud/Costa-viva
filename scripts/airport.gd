extends Node3D
## What moves at the airport: passengers, staff, service carts and the arriving plane.

const City := preload("res://scripts/city.gd")
const Hero := preload("res://scripts/hero_model.gd")

const SEEN := 320.0
const COATS: Array[Color] = [Color(1, 0.6, 0.5), Color(0.55, 0.7, 1), Color(0.6, 0.9, 0.6), Color(0.95, 0.9, 0.6), Color(0.75, 0.75, 0.8)]

var player: Node3D
var plane := Node3D.new()
var _walkers: Array[Dictionary] = []
var _carts: Array[Node3D] = []
var _time := 0.0


func _ready() -> void:
	var built := Hero.build("")
	var c := City.TERMINAL
	# [from, to] for the walkers; staff stand still when both ends are equal.
	var routes := [[Vector3(-24, 0, -4), Vector3(22, 0, -6)], [Vector3(20, 0, 3), Vector3(-25, 0, 2)],
		[Vector3(-6, 0, 14), Vector3(-6, 0, -10)], [Vector3(4, 0, -12), Vector3(24, 0, -12)], [Vector3(20, 0, 14), Vector3(2, 0, 12)],
		[Vector3(-16, 0, -16.6), Vector3(-16, 0, -16.6)], [Vector3(-2, 0, -16.6), Vector3(-2, 0, -16.6)], [Vector3(27, 0, 7), Vector3(27, 0, 7)],
		[Vector3(46, 0, 14), Vector3(46, 0, 30)], [Vector3(52, 0, -10), Vector3(52, 0, -10)]]
	for i in routes.size():
		var model: Node3D = built.node if i == 0 else built.node.duplicate()
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.visibility_range_end = 90.0
			for surface in mesh.mesh.get_surface_count():
				var original := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
				if original:
					var coat: BaseMaterial3D = original.duplicate()
					coat.albedo_color = COATS[i % COATS.size()]
					mesh.set_surface_override_material(surface, coat)
		add_child(model)
		var animation: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
		var moving: bool = routes[i][0] != routes[i][1]
		animation.play(built.clips.walk if moving else built.clips.idle)
		animation.seek(i * 0.37)
		model.position = c + routes[i][0]
		model.rotation.y = -PI / 2.0
		_walkers.append({"node": model, "from": c + routes[i][0], "to": c + routes[i][1], "offset": i * 3.7})
	for i in 3:
		var cart := Node3D.new()
		_box(cart, Vector3(1.6, 0.7, 2.8), Vector3(0, 0.7, 0), Color("e0a51c"))
		_box(cart, Vector3(1.5, 0.9, 0.9), Vector3(0, 1.4, 0.7), Color("2b3038"))
		for x in [-0.8, 0.8]:
			for z in [-0.9, 0.9]:
				_box(cart, Vector3(0.3, 0.6, 0.6), Vector3(x, 0.3, z), Color("151515"))
		add_child(cart)
		_carts.append(cart)
	# The city builder draws no undersides, so the ceiling, its strips and the lamps live here.
	_box(self, Vector3(60, 0.1, 36), c + Vector3(0, 7.02, 0), Color("b9b6ad"))
	for x in [-20.0, -7.0, 7.0, 20.0]:
		for z in [-9.0, 9.0]:
			_box(self, Vector3(5, 0.06, 0.7), c + Vector3(x, 6.94, z), Color(1.0, 0.97, 0.88), true)
	for x in [-15.0, 15.0]:
		var lamp := OmniLight3D.new()
		lamp.position = c + Vector3(x, 5.6, 0)
		lamp.omni_range = 24.0
		lamp.light_energy = 2.2
		lamp.light_color = Color(1.0, 0.95, 0.85)
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 60.0
		add_child(lamp)
	_build_plane()
	park_plane()
	_move(0.0)


static func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	if glow:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = material
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.position = at
	parent.add_child(mesh)
	return mesh


## A round fuselage airliner, nose towards +z, wheels touching y = 0.
func _build_plane() -> void:
	var white := Color("ecebe4")
	var teal := Color("2f6f73")
	for part in [[CylinderMesh.new(), Vector3(0, 3.6, 0), 1.9, 1.9, 22.0], [CylinderMesh.new(), Vector3(0, 3.6, 13.0), 0.3, 1.9, 4.0],
			[CylinderMesh.new(), Vector3(0, 3.9, -13.5), 1.9, 0.4, 5.0]]:
		var tube: CylinderMesh = part[0]
		tube.top_radius = part[2]
		tube.bottom_radius = part[3]
		tube.height = part[4]
		tube.radial_segments = 14
		var material := StandardMaterial3D.new()
		material.albedo_color = white
		material.roughness = 0.35
		tube.material = material
		var mesh := MeshInstance3D.new()
		mesh.mesh = tube
		mesh.position = part[1]
		mesh.rotation.x = PI / 2.0
		plane.add_child(mesh)
	for side in [-1.0, 1.0]:
		var wing := _box(plane, Vector3(13, 0.3, 3.6), Vector3(side * 7.6, 3.0, -0.6), white)
		wing.rotation.y = side * 0.32
		_box(plane, Vector3(5, 0.2, 1.8), Vector3(side * 3.4, 4.2, -13.8), white).rotation.y = side * 0.35
		_box(plane, Vector3(1.6, 1.6, 3.4), Vector3(side * 6.0, 2.0, 0.8), teal)
		_box(plane, Vector3(0.05, 0.45, 18), Vector3(side * 1.9, 4.1, 0), Color("22303c"))
		_box(plane, Vector3(0.06, 0.25, 22), Vector3(side * 1.91, 3.1, 0), teal)
		# Wing tip lights.
		_box(plane, Vector3(0.3, 0.3, 0.3), Vector3(side * 13.6, 3.2, -2.8), Color("e33") if side < 0 else Color("3e5"), true)
	_box(plane, Vector3(0.35, 5.2, 3.2), Vector3(0, 7.4, -14.0), teal).rotation.x = -0.35
	_box(plane, Vector3(2.4, 0.7, 0.8), Vector3(0, 4.5, 11.9), Color("22303c"))
	for at in [Vector2(0, 9.5), Vector2(-2.2, -1.5), Vector2(2.2, -1.5)]:
		_box(plane, Vector3(0.22, 1.9, 0.22), Vector3(at.x, 1.45, at.y), Color("7b8086"))
		_box(plane, Vector3(0.55, 1.0, 1.0), Vector3(at.x, 0.5, at.y), Color("17181a"))
	add_child(plane)


## At the gate, beside the terminal door.
func park_plane() -> void:
	plane.position = City.TERMINAL + Vector3(48, 0, 4)
	plane.rotation = Vector3(0, -PI / 2.0, 0)


func _process(delta: float) -> void:
	visible = player.position.distance_to(City.TERMINAL) < SEEN or get_viewport().get_camera_3d().global_position.distance_to(City.TERMINAL) < SEEN
	if visible:
		_move(delta)


func _move(delta: float) -> void:
	_time += delta
	for walker in _walkers:
		var span: float = walker.from.distance_to(walker.to)
		if span < 0.1:
			continue
		var travelled: float = fposmod((_time + walker.offset) * 1.2, span * 2.0)
		var node: Node3D = walker.node
		node.position = walker.from.lerp(walker.to, pingpong(travelled, span) / span)
		var way: Vector3 = (walker.to - walker.from) * (1.0 if travelled < span else -1.0)
		node.rotation.y = atan2(way.x, way.z)
	for i in _carts.size():
		var angle := _time * 0.14 + i * TAU / 3.0
		var centre := City.TERMINAL + Vector3(62, 0, 36)
		_carts[i].position = centre + Vector3(cos(angle) * 20.0, 0, sin(angle) * 11.0)
		_carts[i].rotation.y = atan2(-sin(angle) * 20.0, cos(angle) * 11.0)
