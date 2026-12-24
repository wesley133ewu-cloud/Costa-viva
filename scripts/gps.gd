extends Node3D
## The chosen destination, its route along the streets and the line drawn on the road.

const City := preload("res://scripts/city.gd")
const Roads := preload("res://scripts/roads.gd")
const Countryside := preload("res://scripts/countryside.gd")

const COLOR := Color("c65cf0")
const ARRIVAL := 9.0

var player: Node3D
var active := false
var target := Vector2.ZERO
var label := ""
var route := PackedVector2Array()
var distance := 0.0
var _line := MeshInstance3D.new()
var _marker := MeshInstance3D.new()
var _wait := 0.0


func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = COLOR
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line.material_override = material
	add_child(_line)
	var beam := CylinderMesh.new()
	beam.top_radius = 0.6
	beam.bottom_radius = 0.6
	beam.height = 40.0
	var glow: StandardMaterial3D = material.duplicate()
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(COLOR, 0.45)
	beam.material = glow
	_marker.mesh = beam
	add_child(_marker)
	cancel()


func set_target(at: Vector2, name_text: String) -> void:
	active = true
	target = at
	label = name_text
	var grid := City.unbend(at)
	_marker.position = Vector3(at.x, City.relief(grid.x, grid.y) + Countryside.height(at.x, at.y) + 20.0, at.y)
	_marker.visible = true
	update()


func cancel() -> void:
	active = false
	route = PackedVector2Array()
	_line.mesh = null
	_marker.visible = false


func update() -> void:
	if not active:
		return
	var here := Vector2(player.position.x, player.position.z)
	if here.distance_to(target) < ARRIVAL:
		cancel()
		return
	route = Roads.bent(Roads.route(City.unbend(here), City.unbend(target)))
	distance = Roads.length(route)
	_line.mesh = _ribbon()


## A flat strip over the first stretch of the route, following the relief.
func _ribbon() -> ArrayMesh:
	var points := PackedVector3Array()
	var drawn := 0.0
	for i in range(1, route.size()):
		var a := route[i - 1]
		var b := route[i]
		var side := (b - a).orthogonal().normalized() * 0.3
		var steps := ceili(a.distance_to(b) / 4.0)
		for n in steps:
			var p := a.lerp(b, float(n) / steps)
			var q := a.lerp(b, float(n + 1) / steps)
			for v in [p - side, q - side, q + side, p - side, q + side, p + side]:
				var grid := City.unbend(v)
				points.append(Vector3(v.x, City.relief(grid.x, grid.y) + Countryside.height(v.x, v.y) + 0.2, v.y))
			drawn += p.distance_to(q)
		if drawn > 220.0:
			break
	var mesh := ArrayMesh.new()
	if not points.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _process(delta: float) -> void:
	_wait += delta
	if _wait >= 0.5:
		_wait = 0.0
		update()
