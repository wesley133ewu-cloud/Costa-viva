extends RefCounted
## Tree and shrub meshes: trunk, branches and leaf cards. Built once, instanced many times.

const Geo := preload("res://scripts/world/geo.gd")
const BARK := Color(0.27, 0.2, 0.14)

## name -> [near mesh, far mesh]
var species := {}
var _materials
var _rng := RandomNumberGenerator.new()


func _init(materials) -> void:
	_materials = materials
	_rng.seed = 7
	species["oiti"] = _tree(2.4, Vector3(2.1, 1.6, 2.1), Color(0.3, 0.5, 0.2), 0.17)
	species["ipe"] = _tree(3.3, Vector3(1.9, 1.5, 1.9), Color(1.0, 0.78, 0.1), 0.14)
	species["amendoeira"] = _tree(3.0, Vector3(2.7, 1.0, 2.7), Color(0.38, 0.55, 0.18), 0.2)
	species["arbusto"] = [_cloud(Vector3(0, 0.4, 0), Vector3(0.65, 0.45, 0.65), 26, 0.3, Color(0.25, 0.45, 0.18)).mesh(), null]
	species["grama"] = [_tuft(), null]
	species["palmeira"] = [_palm(16), _palm(6)]


func _cloud(center: Vector3, radius: Vector3, cards: int, size: float, color: Color, geo = null) -> Geo:
	if geo == null:
		geo = Geo.new()
	for i in cards:
		var dir := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
		var at := center + dir * radius * _rng.randf_range(0.45, 1.0)
		var right := Vector3(_rng.randfn(), _rng.randfn() * 0.5, _rng.randfn()).normalized()
		var up := right.cross(dir).normalized()
		if up == Vector3.ZERO:
			up = Vector3.UP
		# Darker inside and underneath gives the canopy volume.
		var shade := clampf(0.75 + dir.y * 0.3, 0.45, 1.05) * _rng.randf_range(0.85, 1.1)
		geo.card(_materials.leaves, at, right * size, up * size, (dir + Vector3.UP * 0.6).normalized(), color * Color(shade, shade, shade))
	return geo


func _tree(height: float, crown: Vector3, color: Color, trunk: float) -> Array:
	var near := Geo.new()
	var fork := Vector3(0, height * 0.75, 0)
	var center := Vector3(0, height + crown.y * 0.55, 0)
	near.tube(_materials.plain, Vector3.ZERO, fork, trunk * 1.3, trunk * 0.8, BARK)
	for i in 5:
		var angle := TAU * i / 5.0 + _rng.randf()
		var mid := fork + Vector3(cos(angle) * crown.x * 0.3, crown.y * _rng.randf_range(0.3, 0.7), sin(angle) * crown.z * 0.3)
		var tip := mid + Vector3(cos(angle) * crown.x * 0.35, crown.y * _rng.randf_range(0.2, 0.6), sin(angle) * crown.z * 0.35)
		near.tube(_materials.plain, fork, mid, trunk * 0.55, trunk * 0.3, BARK, 6)
		near.tube(_materials.plain, mid, tip, trunk * 0.3, trunk * 0.1, BARK, 5)
		_cloud(tip, crown * 0.42, 14, 0.42, color, near)
	_cloud(center, crown, 60, 0.5, color, near)
	var far := _cloud(center, crown * 0.9, 16, 1.1, color)
	far.tube(_materials.plain, Vector3.ZERO, fork, trunk * 1.2, trunk * 0.8, BARK, 4)
	return [near.mesh(), far.mesh()]


func _tuft() -> ArrayMesh:
	var geo := Geo.new()
	for i in 3:
		var right := Vector3.RIGHT.rotated(Vector3.UP, PI * i / 3.0)
		geo.card(_materials.leaves, Vector3(0, 0.12, 0), right * 0.3, Vector3(0, 0.16, 0), Vector3.UP, Color(0.33, 0.52, 0.18))
	return geo.mesh()


func _palm(fronds: int) -> ArrayMesh:
	var geo := Geo.new()
	var base := Vector3.ZERO
	for i in 5:
		var next := base + Vector3(0.05 * i, 1.2, 0)
		geo.tube(_materials.plain, base, next, 0.24 - i * 0.02, 0.2 - i * 0.02, Color(0.42, 0.33, 0.23), 7)
		base = next
	for k in fronds:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / fronds + (k % 2) * 0.15)
		var side := out.cross(Vector3.UP)
		var previous := base
		var rise := 0.5 + (k % 3) * 0.3
		for s in 4:
			var next := base + out * (s + 1) * 0.7 + Vector3.UP * (rise * (s + 1) - 0.24 * (s + 1) * (s + 1))
			var width := 0.5 * (1.0 - s * 0.2)
			geo.card(_materials.leaves, (previous + next) / 2.0, side * width, (next - previous) * 0.62, Vector3.UP, Color(0.22, 0.52, 0.16))
			previous = next
	return geo.mesh()
