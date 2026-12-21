extends RefCounted
## Merges many shapes into one mesh with one surface per material, keeping draw calls low.

var _surfaces := {}


func is_empty() -> bool:
	return _surfaces.is_empty()


func _surface(material: Material) -> Array:
	if not _surfaces.has(material):
		_surfaces[material] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedColorArray()]
	return _surfaces[material]


func tri(material: Material, p: Array, n: Array, uv: Array, color: Color, uv2 := Vector2.ZERO) -> void:
	var s := _surface(material)
	for i in 3:
		s[0].append(p[i])
		s[1].append(n[i])
		s[2].append(uv[i])
		s[3].append(uv2)
		s[4].append(color)


## Corners counter-clockwise seen from the front; a-b is the bottom edge. UVs are in meters.
func quad(material: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color := Color.WHITE,
		uv2 := Vector2.ZERO, v0 := 0.0, normal := Vector3.ZERO) -> void:
	var n := normal if normal != Vector3.ZERO else (b - a).cross(d - a).normalized()
	var w := a.distance_to(b)
	var h := a.distance_to(d)
	var uva := Vector2(0, v0)
	var uvb := Vector2(w, v0)
	var uvc := Vector2(w, v0 + h)
	var uvd := Vector2(0, v0 + h)
	tri(material, [a, c, b], [n, n, n], [uva, uvc, uvb], color, uv2)
	tri(material, [a, d, c], [n, n, n], [uva, uvd, uvc], color, uv2)


## Leaf or decal card with 0..1 UVs.
func card(material: Material, center: Vector3, right: Vector3, up: Vector3, normal: Vector3, color: Color) -> void:
	var a := center - right - up
	var b := center + right - up
	var c := center + right + up
	var d := center - right + up
	tri(material, [a, c, b], [normal, normal, normal], [Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)], color)
	tri(material, [a, d, c], [normal, normal, normal], [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)], color)


func box(material: Material, center: Vector3, size: Vector3, color := Color.WHITE, basis := Basis.IDENTITY) -> void:
	var h := size / 2.0
	var p: Array[Vector3] = []
	for y in [-h.y, h.y]:
		for corner in [Vector2(-h.x, h.z), Vector2(h.x, h.z), Vector2(h.x, -h.z), Vector2(-h.x, -h.z)]:
			p.append(center + basis * Vector3(corner.x, y, corner.y))
	for i in 4:
		var j := (i + 1) % 4
		quad(material, p[i], p[j], p[j + 4], p[i + 4], color)
	quad(material, p[4], p[5], p[6], p[7], color)
	quad(material, p[3], p[2], p[1], p[0], color)


## Tapered tube from p0 to p1.
func tube(material: Material, p0: Vector3, p1: Vector3, r0: float, r1: float, color: Color, sides := 8, caps := false) -> void:
	var axis := (p1 - p0).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var v := axis.cross(u)
	for i in sides:
		var a0 := u * cos(TAU * i / sides) + v * sin(TAU * i / sides)
		var a1 := u * cos(TAU * (i + 1) / sides) + v * sin(TAU * (i + 1) / sides)
		var q: Array[Vector3] = [p0 + a0 * r0, p0 + a1 * r0, p1 + a1 * r1, p1 + a0 * r1]
		var uv := [Vector2(i, 0), Vector2(i + 1, 0), Vector2(i + 1, 1), Vector2(i, 1)]
		tri(material, [q[0], q[2], q[1]], [a0, a1, a1], [uv[0], uv[2], uv[1]], color)
		tri(material, [q[0], q[3], q[2]], [a0, a0, a1], [uv[0], uv[3], uv[2]], color)
		if caps:
			tri(material, [p1, q[2], q[3]], [axis, axis, axis], uv.slice(0, 3), color)
			tri(material, [p0, q[0], q[1]], [-axis, -axis, -axis], uv.slice(0, 3), color)


func mesh() -> ArrayMesh:
	var result := ArrayMesh.new()
	for material in _surfaces:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var s: Array = _surfaces[material]
		arrays[Mesh.ARRAY_VERTEX] = s[0]
		arrays[Mesh.ARRAY_NORMAL] = s[1]
		arrays[Mesh.ARRAY_TEX_UV] = s[2]
		arrays[Mesh.ARRAY_TEX_UV2] = s[3]
		arrays[Mesh.ARRAY_COLOR] = s[4]
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(result.get_surface_count() - 1, material)
	return result


func commit(parent: Node3D, shadows := true, visible_until := 0.0) -> MeshInstance3D:
	if is_empty():
		return null
	var instance := MeshInstance3D.new()
	instance.mesh = mesh()
	if not shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = visible_until
	parent.add_child(instance)
	return instance
