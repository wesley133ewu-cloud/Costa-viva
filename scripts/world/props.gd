extends RefCounted
## Street furniture, road markings, special blocks and planting.

const Buildings := preload("res://scripts/world/buildings.gd")

const CURB := 0.12
const DARK := Color(0.13, 0.14, 0.16)
const WHITE := Color(0.9, 0.9, 0.87)
const YELLOW := Color(0.95, 0.7, 0.08)

var city
var mats
var plants
var core
var detail
var rng: RandomNumberGenerator
var chunk: Node3D
var _planting := {}


func begin(core_geo, detail_geo, random: RandomNumberGenerator, parent: Node3D) -> void:
	core = core_geo
	detail = detail_geo
	rng = random
	chunk = parent


func plant(species: String, at: Vector3, size := 1.0) -> void:
	if not _planting.has(species):
		_planting[species] = []
	var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size * rng.randf_range(0.85, 1.15))
	_planting[species].append(Transform3D(basis, at))
	if species != "arbusto" and species != "grama":
		city.collider(Vector3(0.45, 3, 0.45), at + Vector3(0, 1.5, 0))


func flush_plants() -> void:
	for species in _planting:
		var meshes: Array = plants.species[species]
		for level in 2:
			if meshes[level] == null:
				continue
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = meshes[level]
			multi.instance_count = _planting[species].size()
			for n in multi.instance_count:
				multi.set_instance_transform(n, _planting[species][n])
			var node := MultiMeshInstance3D.new()
			node.multimesh = multi
			if species == "grama" or level == 1:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.set_meta("lod", "detail" if meshes[1] == null else ["near", "far"][level])
			chunk.add_child(node)
	_planting = {}


func street(center: Vector3, cell: Vector2i) -> void:
	for side in Buildings.sides(center, city.BLOCK, city.BLOCK):
		var out: Vector3 = side[0]
		var along: Vector3 = (side[2] - side[1]).normalized()
		var mid: Vector3 = (side[1] + side[2]) / 2 + Vector3(0, CURB, 0)
		var at := func(a: float, inset: float) -> Vector3:
			return mid + along * a - out * inset
		# Curb stone and gutter drains.
		core.box(mats.plain, mid - out * 0.12 - Vector3(0, 0.05, 0), along.abs() * city.BLOCK + out.abs() * 0.26 + Vector3(0, 0.11, 0), Color(0.62, 0.61, 0.58))
		for a in [-9.0, 9.0]:
			detail.box(mats.metal, mid + along * a + out * 0.35 - Vector3(0, CURB - 0.01, 0), along.abs() * 0.9 + out.abs() * 0.4 + Vector3(0, 0.02, 0), DARK)
		for a in [-12.0, 12.0]:
			_lamp(at.call(a, 0.6), out)
		var species: String = ["oiti", "ipe", "amendoeira", "oiti"][(cell.x + cell.y * 2) % 4]
		for a in [-6.0, 4.0]:
			var tree_at: Vector3 = at.call(a, 0.9)
			detail.box(mats.plain, tree_at + Vector3(0, 0.02, 0), Vector3(1.2, 0.04, 1.2), Color(0.24, 0.16, 0.1))
			plant(species, tree_at, 0.85)
		_hydrant(at.call(-9.0, 0.7))
		_bin(at.call(7.5, 0.7))
		detail.tube(mats.metal, at.call(14.5, 0.5), at.call(14.5, 0.5) + Vector3(0, 2.3, 0), 0.04, 0.04, DARK, 5)
		detail.tube(mats.plain, at.call(14.5, 0.47) + Vector3(0, 2.3, 0), at.call(14.5, 0.53) + Vector3(0, 2.3, 0), 0.34, 0.34, Color(0.75, 0.08, 0.06), 8, true)
		detail.tube(mats.metal, mid + out * 3.0 - Vector3(0, CURB, 0), mid + out * 3.0 - Vector3(0, CURB - 0.012, 0), 0.45, 0.45, Color(0.2, 0.19, 0.18), 12, true)
		if out == Vector3.RIGHT and cell.y % 2 == 0:
			_bus_stop(at.call(-1.0, 1.4), out, along)
		elif out == Vector3.BACK:
			_bench(at.call(-1.0, 1.3), out)
		_signal(at.call(17.4, 0.45), along)
		# Shopping streets get carts and café tables.
		if cell.y == 2 or cell.y == 3:
			if out == Vector3.FORWARD and cell.x % 2 == 0:
				_cart(at.call(0.0, 3.0), out, along)
			elif out == Vector3.BACK:
				for a in [-3.5, 3.5]:
					_table(at.call(a, 3.0))


func _lamp(base: Vector3, out: Vector3) -> void:
	core.tube(mats.metal, base, base + Vector3(0, 5.4, 0), 0.11, 0.07, DARK, 6)
	var tip := base + Vector3(0, 5.7, 0) + out * 1.3
	detail.tube(mats.metal, base + Vector3(0, 5.3, 0), tip, 0.05, 0.05, DARK, 5)
	core.box(mats.metal, tip, out.abs() * 0.6 + Vector3(0.28, 0.14, 0.28), DARK)
	core.box(mats.lamp, tip - Vector3(0, 0.09, 0), out.abs() * 0.4 + Vector3(0.2, 0.05, 0.2), WHITE)
	city.lamps.append(tip - Vector3(0, 0.3, 0))
	city.collider(Vector3(0.22, 5, 0.22), base + Vector3(0, 2.5, 0))


## One head per corner, facing the traffic that drives along -`toward`.
func _signal(base: Vector3, toward: Vector3) -> void:
	var axis := 0 if absf(toward.z) > 0.5 else 1
	core.tube(mats.metal, base, base + Vector3(0, 3.9, 0), 0.08, 0.08, DARK, 6)
	var head := base + Vector3(0, 3.6, 0)
	core.box(mats.metal, head, Vector3(0.34, 0.95, 0.34), DARK)
	for lens in 3:
		var at := head + Vector3(0, 0.28 - lens * 0.28, 0)
		for face in [toward, -toward]:
			core.box(mats.signals[axis][lens], at + face * 0.18, face.abs() * 0.03 + Vector3(0.18, 0.18, 0.18) * (Vector3.ONE - face.abs()), WHITE)


func _hydrant(at: Vector3) -> void:
	var red := Color(0.75, 0.1, 0.07)
	detail.tube(mats.gloss, at, at + Vector3(0, 0.55, 0), 0.16, 0.14, red, 8)
	detail.tube(mats.gloss, at + Vector3(0, 0.55, 0), at + Vector3(0, 0.7, 0), 0.19, 0.05, red, 8, true)
	detail.tube(mats.gloss, at + Vector3(-0.23, 0.35, 0), at + Vector3(0.23, 0.35, 0), 0.07, 0.07, red, 6, true)
	city.collider(Vector3(0.35, 0.7, 0.35), at + Vector3(0, 0.35, 0))


func _bin(at: Vector3) -> void:
	var color: Color = [Color(0.1, 0.4, 0.22), Color(0.14, 0.3, 0.55)][rng.randi() % 2]
	detail.tube(mats.gloss, at + Vector3(0, 0.1, 0), at + Vector3(0, 0.95, 0), 0.24, 0.3, color, 10)
	detail.tube(mats.metal, at + Vector3(0, 0.95, 0), at + Vector3(0, 1.08, 0), 0.34, 0.1, DARK, 10, true)
	city.collider(Vector3(0.55, 1, 0.55), at + Vector3(0, 0.5, 0))


func _bench(at: Vector3, out: Vector3) -> void:
	var along := out.cross(Vector3.UP).abs()
	var wood := Color(0.5, 0.3, 0.15)
	for i in 3:
		detail.box(mats.plain, at + Vector3(0, 0.45, 0) + out * (i * 0.17 - 0.17), along * 1.9 + out.abs() * 0.13 + Vector3(0, 0.05, 0), wood)
		detail.box(mats.plain, at + Vector3(0, 0.62 + i * 0.16, 0) - out * 0.3, along * 1.9 + out.abs() * 0.04 + Vector3(0, 0.11, 0), wood)
	for a in [-0.8, 0.8]:
		detail.box(mats.metal, at + along * a + Vector3(0, 0.22, 0), along * 0.07 + out.abs() * 0.5 + Vector3(0, 0.44, 0), DARK)
	city.collider(along * 1.9 + out.abs() * 0.6 + Vector3(0, 0.9, 0), at + Vector3(0, 0.45, 0))
	city.seats.append([Vector3(at.x, CURB, at.z) + out * 0.12, out])


func _bus_stop(at: Vector3, out: Vector3, along: Vector3) -> void:
	core.box(mats.metal, at + Vector3(0, 2.55, 0), along.abs() * 3.6 + out.abs() * 1.7 + Vector3(0, 0.12, 0), Color(0.1, 0.35, 0.55))
	for a in [-1.7, 1.7]:
		core.tube(mats.metal, at + along * a - out * 0.7, at + along * a - out * 0.7 + Vector3(0, 2.5, 0), 0.05, 0.05, DARK, 6)
	detail.box(mats.glass, at - out * 0.72 + Vector3(0, 1.4, 0), along.abs() * 3.3 + out.abs() * 0.04 + Vector3(0, 1.7, 0), Color(0.6, 0.75, 0.8, 0.3))
	detail.box(mats.gloss, at - out * 0.5 + Vector3(0, 0.5, 0), along.abs() * 2.4 + out.abs() * 0.35 + Vector3(0, 0.08, 0), Color(0.6, 0.62, 0.65))
	city.collider(along.abs() * 3.6 + out.abs() * 0.15 + Vector3(0, 2.5, 0), at - out * 0.72 + Vector3(0, 1.25, 0))
	city.bus_stops.append([at + out * 0.3, out])


func _cart(at: Vector3, out: Vector3, along: Vector3) -> void:
	var cloth: Color = [Color("d93a2b"), Color("1d8a6e"), Color("e8a317")][rng.randi() % 3]
	detail.box(mats.gloss, at + Vector3(0, 0.75, 0), along.abs() * 1.5 + out.abs() * 0.7 + Vector3(0, 0.6, 0), cloth)
	for a in [-0.55, 0.55]:
		detail.tube(mats.plain, at + along * a - out * 0.4 + Vector3(0, 0.3, 0), at + along * a + out * 0.4 + Vector3(0, 0.3, 0), 0.3, 0.3, DARK, 10, true)
		detail.tube(mats.metal, at + along * a + Vector3(0, 1.0, 0), at + along * a + Vector3(0, 2.1, 0), 0.025, 0.025, WHITE, 5)
	for i in 6:
		detail.box(mats.plain, at + along * (i * 0.32 - 0.8) + Vector3(0, 2.14, 0), along.abs() * 0.32 + out.abs() * 1.1 + Vector3(0, 0.07, 0), cloth if i % 2 == 0 else WHITE)
	for i in 5:
		detail.tube(mats.gloss, at + along * (i * 0.25 - 0.5) + Vector3(0, 1.05, 0), at + along * (i * 0.25 - 0.5) + Vector3(0, 1.25, 0), 0.07, 0.05, Color(0.95, 0.6, 0.1), 6, true)
	city.collider(along.abs() * 1.5 + out.abs() * 0.7 + Vector3(0, 1.1, 0), at + Vector3(0, 0.55, 0))
	city.vendor_spots.append([at - out * 0.75, out])


func _table(at: Vector3) -> void:
	var cloth: Color = [Color("e0483a"), Color("2d7fc1"), Color("f2b01e"), Color("2f8f5b")][rng.randi() % 4]
	detail.tube(mats.metal, at, at + Vector3(0, 2.2, 0), 0.03, 0.03, WHITE, 5)
	detail.tube(mats.plain, at + Vector3(0, 0.72, 0), at + Vector3(0, 0.76, 0), 0.45, 0.45, WHITE, 10, true)
	detail.tube(mats.plain, at + Vector3(0, 2.05, 0), at + Vector3(0, 2.45, 0), 1.1, 0.03, cloth, 10, true)
	for a in [-0.7, 0.7]:
		detail.box(mats.plain, at + Vector3(a, 0.45, 0), Vector3(0.4, 0.06, 0.4), cloth.darkened(0.2))
		detail.box(mats.plain, at + Vector3(a * 1.27, 0.7, 0), Vector3(0.06, 0.55, 0.4), cloth.darkened(0.2))
		detail.tube(mats.metal, at + Vector3(a, 0, 0), at + Vector3(a, 0.45, 0), 0.03, 0.03, DARK, 4)
	city.collider(Vector3(1.9, 0.8, 0.9), at + Vector3(0, 0.4, 0))


func road_paint(center: Vector3, cell: Vector2i) -> void:
	var half: float = city.PITCH / 2
	var roads: Array = [[Vector3(-half, 0, 0), Vector3.BACK], [Vector3(0, 0, -half), Vector3.RIGHT]]
	if cell.x == city.BLOCKS - 1:
		roads.append([Vector3(half, 0, 0), Vector3.BACK])
	if cell.y == city.BLOCKS - 1:
		roads.append([Vector3(0, 0, half), Vector3.RIGHT])
	for road in roads:
		var mid: Vector3 = center + road[0] + Vector3(0, 0.008, 0)
		var along: Vector3 = road[1]
		var side := along.cross(Vector3.UP)
		var flat := func(a: float, s: float, length: float, width: float, color: Color) -> void:
			core.box(mats.plain, mid + along * a + side * s, along.abs() * length + side.abs() * width + Vector3(0, 0.006, 0), color)
		for s in [-0.14, 0.14]:
			flat.call(0.0, s, 27.0, 0.12, YELLOW)
		for end in [-1.0, 1.0]:
			for s in range(-5, 6):
				flat.call(end * 16.2, float(s), 2.6, 0.5, WHITE)
			# Stop line on the lane that arrives at this end.
			flat.call(end * 13.9, -end * 3.0, 0.35, 5.6, WHITE)
		for a in range(-10, 11, 5):
			for s in [-5.6, 5.6]:
				flat.call(float(a), s, 2.6, 0.1, WHITE)


func park(center: Vector3) -> void:
	core.box(mats.grass, center + Vector3(0, CURB + 0.01, 0), Vector3(31, 0.02, 31))
	core.box(mats.sidewalk, center + Vector3(0, CURB + 0.02, 0), Vector3(31, 0.02, 3), Color(1, 0.86, 0.68))
	core.box(mats.sidewalk, center + Vector3(0, CURB + 0.025, 0), Vector3(3, 0.02, 31), Color(1, 0.86, 0.68))
	core.tube(mats.plain, center + Vector3(0, CURB, 0), center + Vector3(0, CURB + 0.6, 0), 3.2, 3.2, Color(0.75, 0.72, 0.66), 16)
	core.tube(mats.gloss, center + Vector3(0, CURB + 0.45, 0), center + Vector3(0, CURB + 0.46, 0), 3.0, 3.0, Color(0.1, 0.45, 0.6), 16, true)
	core.tube(mats.plain, center, center + Vector3(0, 2.2, 0), 0.35, 0.2, Color(0.8, 0.78, 0.72), 8, true)
	city.collider(Vector3(6, 1, 6), center + Vector3(0, 0.5, 0))
	for x in [-11.0, -6.5, 6.5, 11.0]:
		for z in [-11.0, -6.5, 6.5, 11.0]:
			var at: Vector3 = center + Vector3(x + rng.randf_range(-1, 1), CURB, z + rng.randf_range(-1, 1))
			plant(["oiti", "ipe", "amendoeira", "palmeira"][rng.randi() % 4], at)
			plant("arbusto", at + Vector3(rng.randf_range(-2, 2), 0, 1.8))
	for i in 420:
		var at: Vector3 = center + Vector3(rng.randf_range(-15, 15), CURB, rng.randf_range(-15, 15))
		if absf(at.x - center.x) > 2.0 and absf(at.z - center.z) > 2.0:
			plant("grama", at)
	for x in [-9.0, -5.0, 5.0, 9.0]:
		_bench(center + Vector3(x, CURB, -2.2), Vector3.BACK)
	city.bird_spots.append(center + Vector3(-8, 4, -8))
	city.bird_spots.append(center + Vector3(8, 4, 8))


func gas_station(center: Vector3) -> void:
	var white := Color(0.93, 0.93, 0.9)
	var orange := Color(0.95, 0.45, 0.05)
	core.box(mats.plain, center + Vector3(0, 5.3, 4), Vector3(20, 0.6, 12), white)
	core.box(mats.gloss, center + Vector3(0, 4.95, 4), Vector3(20.2, 0.2, 12.2), orange)
	for x in [-8.0, 8.0]:
		core.box(mats.metal, center + Vector3(x, 2.5, 4), Vector3(0.4, 5, 0.4), white)
		city.collider(Vector3(0.4, 5, 0.4), center + Vector3(x, 2.5, 4))
	for x in [-4.0, 4.0]:
		core.box(mats.plain, center + Vector3(x, CURB + 0.1, 4), Vector3(4, 0.2, 1.4), Color(0.55, 0.55, 0.55))
		core.box(mats.gloss, center + Vector3(x, CURB + 1.05, 4), Vector3(0.9, 1.7, 0.6), orange)
		detail.box(mats.gloss, center + Vector3(x, CURB + 1.45, 4), Vector3(0.6, 0.45, 0.66), DARK)
		core.box(mats.lamp, center + Vector3(x, 4.82, 4), Vector3(1.4, 0.05, 0.7), white)
		city.collider(Vector3(0.9, 1.7, 0.6), center + Vector3(x, CURB + 1.05, 4))
	var shop := Buildings.new()
	shop.core = core
	shop.detail = detail
	shop.mats = mats
	shop.rng = rng
	shop.root = chunk
	shop.doors = city.doors
	var base := center + Vector3(0, CURB, -10)
	shop._walls("shop", base, 16, 7, 0.0, 3.4, Color("d8d2c4"), 0.85, 2.6)
	shop._slab(base, 16.4, 7.4, 3.4, 0.35, orange)
	shop._door(base + Vector3(0, 0, 3.5), Vector3.BACK, Vector3.RIGHT)
	shop._sign("Posto Maré", base + Vector3(0, 4.3, 3.6), Vector3.BACK)
	city.collider(Vector3(16, 4, 7), base + Vector3(0, 2, 0))
	city.building_rects.append(Rect2(base.x - 8, base.z - 3.5, 16, 7))


func parking_lot(center: Vector3) -> void:
	core.box(mats.asphalt, center + Vector3(0, CURB + 0.01, 0), Vector3(29, 0.02, 29), Color(0.55, 0.55, 0.58))
	for z in [-9.5, 9.5]:
		for n in 10:
			var x := -13.0 + n * 2.9
			core.box(mats.plain, center + Vector3(x - 1.45, CURB + 0.03, z), Vector3(0.1, 0.004, 5), WHITE)
			if n < 9 and rng.randf() < 0.65:
				city.parking_spots.append([center + Vector3(x, CURB, z), 0.0 if z > 0 else PI, rng.randi() % 5, rng.randi() % 8])
	for x in [-14.0, 0.0, 14.0]:
		_lamp(center + Vector3(x, CURB, 0), Vector3.BACK)
		plant("ipe", center + Vector3(x + 3, CURB, 0))


func garden(base: Vector3, w: float, d: float, street: Array) -> void:
	for side in Buildings.sides(base, w, d):
		if side[0] not in street:
			continue
		for t in [0.08, 0.2, 0.8, 0.92]:
			plant("arbusto", side[1].lerp(side[2], t) + side[0] * 0.6, 0.8)


func beach() -> void:
	var z: float = city.HALF
	for x in range(-114, 115, 12):
		plant("palmeira", Vector3(x, CURB, z + 6.5))
	for x in range(-105, 106, 15):
		var at := Vector3(x + rng.randf_range(-3, 3), 0, rng.randf_range(z + 12, z + 24))
		var cloth: Color = [Color("e0483a"), Color("2d7fc1"), Color("f2b01e")][rng.randi() % 3]
		core.tube(mats.metal, at, at + Vector3(0, 2.1, 0), 0.04, 0.04, WHITE, 5)
		core.tube(mats.plain, at + Vector3(0, 1.95, 0), at + Vector3(0, 2.4, 0), 1.5, 0.04, cloth, 12, true)
		core.box(mats.plain, at + Vector3(1.3, 0.02, 0), Vector3(0.9, 0.03, 1.9), cloth.lightened(0.3))
	for x in range(-108, 109, 24):
		_bench(Vector3(x, CURB, z + 2.0), Vector3.BACK)
	city.crowd_spots.append(Vector3(0, 1.5, z + 16))
