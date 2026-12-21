extends RefCounted
## Builds car bodies from side profiles. Front is -Z. Meshes are cached and shared.

const Geo := preload("res://scripts/world/geo.gd")

## length, width, belt height, roof height, windshield base/top, rear window top/base (z).
const TYPES := [
	{"l": 4.5, "w": 1.85, "belt": 0.92, "roof": 1.45, "cab": [-0.95, -0.25, 0.85, 1.55]},  # sedan
	{"l": 4.0, "w": 1.8, "belt": 0.95, "roof": 1.55, "cab": [-0.85, -0.2, 1.35, 1.85]},  # hatch
	{"l": 4.6, "w": 1.98, "belt": 1.1, "roof": 1.85, "cab": [-0.95, -0.4, 1.85, 2.18]},  # SUV
	{"l": 5.1, "w": 1.95, "belt": 1.08, "roof": 1.8, "cab": [-1.25, -0.7, 0.45, 0.6]},  # pickup
	{"l": 4.8, "w": 1.98, "belt": 1.15, "roof": 2.15, "cab": [-1.9, -1.35, 2.2, 2.3]},  # van
]
const COLORS := [Color("c9ced4"), Color("1c1f24"), Color("a3141c"), Color("14508c"), Color("e8e6df"), Color("d9a514"), Color("2c6b52"), Color("5d6166")]
const TRIM := Color(0.06, 0.06, 0.07)

static var _cache := {}


static func wheel_positions(type: int) -> Array:
	var t: Dictionary = TYPES[type]
	var x: float = t.w / 2 - 0.12
	var z: float = t.l / 2 - 0.82
	return [Vector3(-x, 0.36, -z), Vector3(x, 0.36, -z), Vector3(-x, 0.36, z), Vector3(x, 0.36, z)]


static func body(mats, type: int, color_index: int) -> ArrayMesh:
	var key := "%d_%d" % [type, color_index]
	if _cache.has(key):
		return _cache[key]
	var t: Dictionary = TYPES[type]
	var paint: Color = COLORS[color_index]
	var geo := Geo.new()
	var half: float = t.l / 2
	var w: float = t.w / 2
	var belt: float = t.belt
	var arch: float = half - 0.82

	# Lower body: side profile with wheel arches, extruded across the width.
	var profile := PackedVector2Array([Vector2(-half, 0.45), Vector2(-half + 0.05, 0.72), Vector2(-half + 0.25, 0.82),
		Vector2(t.cab[0], belt), Vector2(half - 0.12, belt), Vector2(half, 0.75), Vector2(half, 0.4)])
	for center in [arch, -arch]:
		profile.append(Vector2(center + 0.48, 0.32))
		for i in 7:
			var a := PI * i / 6.0
			profile.append(Vector2(center + cos(a) * 0.43, 0.36 + sin(a) * 0.43))
		profile.append(Vector2(center - 0.48, 0.32))
	profile.append(Vector2(-half, 0.34))
	var indices := Geometry2D.triangulate_polygon(profile)
	for side in [-1.0, 1.0]:
		var n := Vector3(side, 0, 0)
		for i in range(0, indices.size(), 3):
			var p: Array = []
			for k in 3:
				var q := profile[indices[i + k]]
				p.append(Vector3(side * w, q.y, q.x))
			if (p[2] - p[0]).cross(p[1] - p[0]).dot(n) < 0.0:
				p = [p[0], p[2], p[1]]
			geo.tri(mats.gloss, p, [n, n, n], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], paint)
	for i in profile.size():
		var a := profile[i]
		var b := profile[(i + 1) % profile.size()]
		var color := paint if minf(a.y, b.y) > 0.6 else TRIM
		var p0 := Vector3(-w, a.y, a.x)
		var p1 := Vector3(w, a.y, a.x)
		var p2 := Vector3(w, b.y, b.x)
		var p3 := Vector3(-w, b.y, b.x)
		# Outward is away from the middle of the body.
		var mid := (p0 + p2) / 2.0
		if (p1 - p0).cross(p3 - p0).dot(mid - Vector3(0, 0.6, mid.z * 0.7)) > 0.0:
			geo.quad(mats.gloss, p0, p1, p2, p3, color)
		else:
			geo.quad(mats.gloss, p1, p0, p3, p2, color)

	# Cabin: glass on all sides, painted roof and pillars.
	var lo := w - 0.08
	var hi := w - 0.24
	var roof: float = t.roof
	var bf := [Vector3(-lo, belt, t.cab[0]), Vector3(lo, belt, t.cab[0]), Vector3(lo, belt, t.cab[3]), Vector3(-lo, belt, t.cab[3])]
	var tf := [Vector3(-hi, roof, t.cab[1]), Vector3(hi, roof, t.cab[1]), Vector3(hi, roof, t.cab[2]), Vector3(-hi, roof, t.cab[2])]
	var tint := Color(0.16, 0.24, 0.3, 0.5)
	geo.quad(mats.glass, bf[1], bf[0], tf[0], tf[1], tint)
	geo.quad(mats.glass, bf[3], bf[2], tf[2], tf[3], tint)
	geo.quad(mats.glass, bf[2], bf[1], tf[1], tf[2], tint)
	geo.quad(mats.glass, bf[0], bf[3], tf[3], tf[0], tint)
	geo.box(mats.gloss, Vector3(0, roof + 0.03, (t.cab[1] + t.cab[2]) / 2), Vector3(hi * 2 + 0.06, 0.08, t.cab[2] - t.cab[1] + 0.06), paint)
	for i in 4:
		geo.tube(mats.gloss, bf[i], tf[i], 0.045, 0.045, paint, 5)
	var pillar: float = (t.cab[1] + t.cab[2]) / 2
	for side in [-1.0, 1.0]:
		geo.tube(mats.gloss, Vector3(side * lo, belt, pillar), Vector3(side * hi, roof, pillar), 0.05, 0.05, TRIM, 5)
		# Door seams, handles, mirrors.
		for z in [t.cab[0] + 0.1, pillar, t.cab[3] - 0.25]:
			geo.box(mats.plain, Vector3(side * (w + 0.003), (belt + 0.5) / 2, z), Vector3(0.008, belt - 0.5, 0.018), TRIM)
		for z in [pillar - 0.2, t.cab[3] - 0.5]:
			geo.box(mats.metal, Vector3(side * (w + 0.015), belt - 0.14, z), Vector3(0.03, 0.04, 0.17), Color(0.75, 0.77, 0.8))
		geo.box(mats.gloss, Vector3(side * (w + 0.12), belt + 0.1, t.cab[0] + 0.15), Vector3(0.22, 0.14, 0.1), paint)
		geo.box(mats.headlight, Vector3(side * (w - 0.32), 0.66, -half - 0.015), Vector3(0.38, 0.13, 0.05))
		geo.box(mats.taillight, Vector3(side * (w - 0.26), 0.68, half + 0.015), Vector3(0.34, 0.14, 0.05))
		# Simplified interior.
		geo.box(mats.plain, Vector3(side * 0.42, belt - 0.02, pillar - 0.05), Vector3(0.5, 0.12, 0.45), TRIM)
		geo.box(mats.plain, Vector3(side * 0.42, belt + 0.22, pillar + 0.18), Vector3(0.45, 0.5, 0.12), Color(0.2, 0.17, 0.15))
	geo.box(mats.plain, Vector3(0, belt, t.cab[0] + 0.2), Vector3(lo * 1.9, 0.08, 0.3), TRIM)
	geo.tube(mats.plain, Vector3(-0.42, belt + 0.12, t.cab[0] + 0.42), Vector3(-0.42, belt + 0.14, t.cab[0] + 0.45), 0.17, 0.17, TRIM, 10, true)
	geo.box(mats.plain, Vector3(0, 0.55, -half - 0.01), Vector3(0.9, 0.2, 0.04), TRIM)
	for z in [-half - 0.035, half + 0.035]:
		geo.box(mats.plain, Vector3(0, 0.5, z), Vector3(0.42, 0.13, 0.02), Color(0.85, 0.85, 0.85))
	_cache[key] = geo.mesh()
	return _cache[key]


static func wheel(mats) -> ArrayMesh:
	if _cache.has("wheel"):
		return _cache["wheel"]
	var geo := Geo.new()
	geo.tube(mats.plain, Vector3(-0.13, 0, 0), Vector3(0.13, 0, 0), 0.36, 0.36, TRIM, 14)
	for side in [-1.0, 1.0]:
		geo.tube(mats.plain, Vector3(side * 0.13, 0, 0), Vector3(side * 0.131, 0, 0), 0.36, 0.36, TRIM, 14, true)
		geo.tube(mats.metal, Vector3(side * 0.12, 0, 0), Vector3(side * 0.14, 0, 0), 0.23, 0.23, Color(0.25, 0.26, 0.28), 12, true)
		for i in 5:
			geo.box(mats.metal, Vector3(side * 0.15, 0, 0), Vector3(0.02, 0.42, 0.055), Color(0.8, 0.82, 0.85), Basis(Vector3.RIGHT, PI * i / 5.0))
	_cache["wheel"] = geo.mesh()
	return _cache["wheel"]


static func parked(mats, type: int, color_index: int) -> MeshInstance3D:
	var car := MeshInstance3D.new()
	car.mesh = body(mats, type, color_index)
	for at in wheel_positions(type):
		var node := MeshInstance3D.new()
		node.mesh = wheel(mats)
		node.position = at
		node.visibility_range_end = 60.0
		car.add_child(node)
	return car
