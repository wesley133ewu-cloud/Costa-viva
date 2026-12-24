extends Node3D
## The interior west of the city park: hills, river, waterfall, lake, forests and farms.
## Its own layout; the terrain is one height function shared by the mesh, the collision and the props.

const Roads := preload("res://scripts/roads.gd")

const CELL := 6.0
const EAST := -690.0 # Joins the city park here.
const WEST := -1290.0
const NORTH := -684.0
const SOUTH := 532.0 # Just past the world wall, so there is no gap to fall into.
const CHUNK := 96.0
const PLATEAU := 24.0
const CLIFF_Z := -220.0
const WATER_DROP := 1.2
const LAKE := Vector2(-1060, 40)
const LAKE_SIZE := Vector2(78, 56)
# Flat ground for the farms: centre and radius.
const FARMS: Array[Vector3] = [Vector3(-850, 70, 52), Vector3(-860, 250, 56), Vector3(-1190, -30, 50)]
const FARM_NAMES: Array[String] = ["Fazenda Boa Vista", "Sítio Três Irmãos", "Fazenda do Lago"]
# Dirt roads. The first point of the first one is on the city's western avenue.
const ROADS := [
	[Vector2(-384, -40), Vector2(-500, -40), Vector2(-690, -40), Vector2(-790, -40), Vector2(-895, -5), Vector2(-940, 90),
		Vector2(-960, 175), Vector2(-1010, 186), Vector2(-1100, 186), Vector2(-1150, 165), Vector2(-1215, 100), Vector2(-1225, 20)],
	[Vector2(-790, -40), Vector2(-800, -140), Vector2(-785, -250), Vector2(-800, -340), Vector2(-880, -370), Vector2(-960, -340),
		Vector2(-1000, -332), Vector2(-1110, -332), Vector2(-1180, -310), Vector2(-1220, -250)],
	[Vector2(-895, -5), Vector2(-800, 130), Vector2(-785, 250), Vector2(-800, 340), Vector2(-920, 350), Vector2(-960, 175)],
]
# Where a road crosses the river: z of the deck.
const BRIDGES: Array[float] = [186.0, -332.0]

var city: Node3D
var _rng := RandomNumberGenerator.new()
var _rotors: Array[Node3D] = []
var _noise := FastNoiseLite.new()
var _player_sound := AudioStreamPlayer.new()


static func river_x(z: float) -> float:
	return -1060.0 + 42.0 * sin(z * 0.011 + 0.4) + 16.0 * sin(z * 0.031)


static func _plateau(x: float, z: float) -> float:
	# A cliff in the west, a long drivable ramp in the east.
	var run := lerpf(14.0, 170.0, smoothstep(-960.0, -840.0, x))
	return PLATEAU * (1.0 - smoothstep(CLIFF_Z - run, CLIFF_Z, z)) * (1.0 - smoothstep(EAST - 50.0, EAST, x))


static func water_level(z: float) -> float:
	return _plateau(river_x(z), z) - WATER_DROP


## Ground height; 0 everywhere outside this region.
static func height(x: float, z: float) -> float:
	if x >= EAST or x < WEST:
		return 0.0
	var edge := 1.0 - smoothstep(EAST - 60.0, EAST, x)
	var h := (2.6 + 2.6 * sin(x * 0.023) * cos(z * 0.018) + 1.2 * sin((x + z) * 0.047)) * edge
	# Wild hills along the western rim.
	h += 20.0 * (1.0 - smoothstep(WEST, WEST + 110.0, x)) * (0.7 + 0.3 * sin(z * 0.02))
	for farm in FARMS:
		h *= smoothstep(farm.z, farm.z + 30.0, Vector2(x - farm.x, z - farm.y).length())
	for road in ROADS:
		for i in range(1, road.size()):
			var near := Geometry2D.get_closest_point_to_segment(Vector2(x, z), road[i - 1], road[i])
			h *= lerpf(0.25, 1.0, smoothstep(5.0, 20.0, near.distance_to(Vector2(x, z))))
	h += _plateau(x, z)
	# Both banks rise to meet the bridge decks, so wheels do not catch on their edge.
	for bridge in BRIDGES:
		var approach := (1.0 - smoothstep(4.0, 14.0, absf(z - bridge))) * (1.0 - smoothstep(34.0, 50.0, absf(x - river_x(bridge))))
		h = lerpf(h, _plateau(x, z) + 0.15, approach)
	var channel := smoothstep(7.0, 19.0, absf(x - river_x(z)))
	h = lerpf(water_level(z) - 1.6, h, channel)
	var lake := ((Vector2(x, z) - LAKE) / LAKE_SIZE).length()
	return lerpf(-4.0, h, smoothstep(0.82, 1.28, lake))


static func in_water(x: float, z: float) -> bool:
	return absf(x - river_x(z)) < 14.0 or ((Vector2(x, z) - LAKE) / LAKE_SIZE).length() < 1.15


static func road_distance(at: Vector2) -> float:
	var best := INF
	for road in ROADS:
		for i in range(1, road.size()):
			best = minf(best, Geometry2D.get_closest_point_to_segment(at, road[i - 1], road[i]).distance_to(at))
	return best


static func _on_farm(at: Vector2, margin := 0.0) -> bool:
	return FARMS.any(func(farm): return at.distance_to(Vector2(farm.x, farm.y)) < farm.z + margin)


static func on_ground(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, height(x, z) + up, z)


func build(progress: Callable) -> void:
	_rng.seed = 77
	_noise.seed = 5
	_noise.frequency = 0.011
	var columns := ceili((EAST - WEST) / CHUNK)
	var rows := ceili((SOUTH - NORTH) / CHUNK)
	for i in columns:
		for j in rows:
			var from := Vector2(WEST + i * CHUNK, NORTH + j * CHUNK)
			var rect := Rect2(from, Vector2(minf(CHUNK, EAST - from.x), minf(CHUNK, SOUTH - from.y)))
			var middle := rect.get_center()
			city._begin_chunk(Vector3(middle.x, height(middle.x, middle.y), middle.y))
			_terrain(rect)
			_wild(rect)
			city._end_chunk()
			await city._breathe(progress, 0.75)
	_roads()
	_water()
	city._begin_chunk(Vector3.ZERO, false)
	for i in FARMS.size():
		_farm(i)
	_bridges()
	_landmarks()
	city._end_chunk()
	_sounds()


func _color(x: float, z: float, h: float, slope: float) -> Color:
	if h < water_level(z) + 0.6 and in_water(x, z):
		return Color(1.25, 1.1, 0.8)
	if slope > 0.75:
		return Color(0.62, 0.58, 0.55)
	if road_distance(Vector2(x, z)) < 5.0:
		return Color(1.05, 0.82, 0.55)
	var shade := _noise.get_noise_2d(x * 3.0, z * 3.0)
	return Color(0.66, 0.74, 0.55).lerp(Color(0.9, 0.86, 0.6), clampf(shade * 1.6, 0.0, 1.0)).darkened(clampf(-shade * 0.5, 0.0, 0.25))


func _terrain(rect: Rect2) -> void:
	var batch: Dictionary = city._batch(city._surfaces, "grass")
	var across := ceili(rect.size.x / CELL)
	var down := ceili(rect.size.y / CELL)
	var first: int = batch.v.size()
	for j in down + 1:
		for i in across + 1:
			var x := rect.position.x + minf(i * CELL, rect.size.x)
			var z := rect.position.y + minf(j * CELL, rect.size.y)
			var h := height(x, z)
			var dx := height(x + 2.0, z) - height(x - 2.0, z)
			var dz := height(x, z + 2.0) - height(x, z - 2.0)
			batch.v.append(Vector3(x, h, z))
			batch.n.append(Vector3(-dx, 4.0, -dz).normalized())
			batch.c.append(_color(x, z, h, Vector2(dx, dz).length() / 4.0))
			batch.uv.append(Vector2(x, z) / 9.0)
	for j in down:
		for i in across:
			var a := first + j * (across + 1) + i
			var b := a + across + 1
			for index in [a, a + 1, b + 1, a, b + 1, b]:
				batch.i.append(index)
				city._ground_faces.append(batch.v[index])


## Forest, undergrowth, boulders and fallen logs, denser or thinner by noise.
func _wild(rect: Rect2) -> void:
	var spacing := 11.0
	for j in int(rect.size.y / spacing):
		for i in int(rect.size.x / spacing):
			var x := rect.position.x + i * spacing + _rng.randf_range(0, 8)
			var z := rect.position.y + j * spacing + _rng.randf_range(0, 8)
			var at := Vector2(x, z)
			var pick := _rng.randf()
			if in_water(x, z) or road_distance(at) < 8.0 or _on_farm(at, 6.0) or x > EAST - 4.0:
				continue
			var density := _noise.get_noise_2d(x, z)
			var base := on_ground(x, z, -0.15)
			if density > -0.08:
				if pick < 0.8:
					var kind: String = ["pine", "spruce", "pine", "spruce"][_rng.randi() % 4]
					# Broadleaf woods in the lowlands near the water.
					if height(x, z) < 10.0 and absf(x - river_x(z)) < 70.0:
						kind = ["oak", "oak_large", "poplar"][_rng.randi() % 3]
					city._nature(kind, base, _rng.randf_range(0.8, 1.7))
				elif pick < 0.92:
					city._nature("fern", base, _rng.randf_range(0.8, 1.6))
			elif pick < 0.07:
				city._nature(["oak", "oak_large", "cherry_blossom"][_rng.randi() % 3], base, _rng.randf_range(0.8, 1.2))
			elif pick < 0.16:
				city._nature(["bush", "fern"][_rng.randi() % 2], base, _rng.randf_range(0.6, 1.3))
			elif pick < 0.19:
				_boulder(base, _rng.randf_range(0.5, 2.4))
			elif pick < 0.2:
				var turn := _rng.randf_range(0, TAU)
				var log_end := Vector3(cos(turn), 0, sin(turn)) * 3.0
				city._beam("fence", on_ground(x, z, 0.3), on_ground(x + log_end.x, z + log_end.z, 0.3), 0.55, Color("6a4c34"))


## A lumpy low-poly rock.
func _boulder(at: Vector3, size: float) -> void:
	var rings := []
	for level in [[0.0, 1.0], [0.55, 0.8]]:
		var ring := []
		for n in 6:
			var angle := n * TAU / 6.0
			var reach: float = size * level[1] * _rng.randf_range(0.7, 1.3)
			ring.append(at + Vector3(cos(angle) * reach, size * level[0] * _rng.randf_range(0.8, 1.2), sin(angle) * reach))
		rings.append(ring)
	var top := at + Vector3(0, size * 0.95, 0)
	for n in 6:
		var m := (n + 1) % 6
		var tint := Color(0.85, 0.82, 0.76).darkened(_rng.randf_range(0.0, 0.3))
		city._quad("rock", [rings[0][m], rings[1][m], rings[1][n], rings[0][n]], Rect2(0, 0, 1, 1), tint)
		city._quad("rock", [rings[1][m], top, rings[1][n], rings[1][n]], Rect2(0, 0, 1, 1), tint.lightened(0.1))
	if size > 1.2:
		city._collide_world(at + Vector3(0, size * 0.4, 0), Vector3(size * 1.4, size * 0.8, size * 1.4))


func _roads() -> void:
	city._begin_chunk(Vector3.ZERO, false)
	for road in ROADS:
		for i in range(1, road.size()):
			var a: Vector2 = road[i - 1]
			var b: Vector2 = road[i]
			var steps := ceili(a.distance_to(b) / 5.0)
			var side := (b - a).orthogonal().normalized() * 3.2
			for n in steps:
				var p := a.lerp(b, float(n) / steps)
				var q := a.lerp(b, float(n + 1) / steps)
				var middle := (p + q) / 2.0
				# The bridges carry the road over the water.
				if in_water(middle.x, middle.y) and middle.x < EAST:
					continue
				var corners := [p - side, q - side, q + side, p + side].map(func(v): return on_ground(v.x, v.y, 0.1))
				city._quad("dirt", corners, Rect2(0, 0, 1, 1), Color(1.45, 1.3, 1.05), true)
	city._end_chunk()


func _water() -> void:
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = "shader_type spatial;
render_mode cull_disabled;
void fragment() {
	// COLOR.r marks the steep stretches: white, fast streaks there.
	float fall = COLOR.r;
	float wave = sin(UV.y * 3.0 - TIME * (2.0 + fall * 9.0) + sin(UV.x * 5.0)) * sin(UV.x * 17.0 + UV.y);
	vec3 calm = vec3(0.07, 0.24, 0.3) + wave * 0.025;
	ALBEDO = mix(calm, vec3(0.75, 0.85, 0.88) + wave * 0.2, fall);
	ROUGHNESS = 0.15 + fall * 0.6;
}"
	material.shader = shader
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := NORTH
	while z < SOUTH:
		var next := minf(z + 3.0, SOUTH)
		var steep := clampf(absf(water_level(z) - water_level(next)) / 2.0, 0.0, 1.0)
		var quad := [Vector3(river_x(z) - 14, water_level(z), z), Vector3(river_x(z) + 14, water_level(z), z),
			Vector3(river_x(next) + 14, water_level(next), next), Vector3(river_x(next) - 14, water_level(next), next)]
		var uvs := [Vector2(0, z / 6.0), Vector2(1, z / 6.0), Vector2(1, next / 6.0), Vector2(0, next / 6.0)]
		for index in [0, 1, 2, 0, 2, 3]:
			surface.set_color(Color(steep, 0, 0))
			surface.set_normal(Vector3.UP)
			surface.set_uv(uvs[index])
			surface.add_vertex(quad[index])
		z = next
	for n in 32:
		for point in [Vector2.ZERO, Vector2.from_angle(n * TAU / 32.0), Vector2.from_angle((n + 1) * TAU / 32.0)]:
			surface.set_color(Color.BLACK)
			surface.set_normal(Vector3.UP)
			surface.set_uv(point * 4.0)
			var at: Vector2 = LAKE + point * LAKE_SIZE * 1.08
			surface.add_vertex(Vector3(at.x, -WATER_DROP - 0.03, at.y))
	var instance := MeshInstance3D.new()
	instance.mesh = surface.commit()
	instance.material_override = material
	add_child(instance)
	# Spray at the foot of the falls.
	var spray := CPUParticles3D.new()
	var drop := QuadMesh.new()
	drop.size = Vector2(1.6, 1.6)
	var mist := StandardMaterial3D.new()
	mist.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.albedo_color = Color(0.92, 0.96, 1.0, 0.28)
	drop.material = mist
	spray.mesh = drop
	spray.amount = 36
	spray.lifetime = 1.4
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(10, 0.5, 3)
	spray.direction = Vector3.UP
	spray.spread = 35.0
	spray.initial_velocity_min = 3.0
	spray.initial_velocity_max = 7.0
	spray.position = Vector3(river_x(CLIFF_Z), -0.6, CLIFF_Z + 2.0)
	spray.visibility_range_end = 220.0
	add_child(spray)


func _farm(index: int) -> void:
	var farm: Vector3 = FARMS[index]
	var c := Vector3(farm.x, 0, farm.y)
	var wood := Color("8a6a4a")
	# Farmhouse.
	city._xf = Transform3D(Basis(Vector3.UP, index * 1.9), c + Vector3(-18, 0, -20))
	city._house(index == 1)
	city._xf = Transform3D.IDENTITY
	# Barn with a pitched roof.
	city._xf = Transform3D(Basis(), c + Vector3(16, 0, -22))
	var red: Color = [Color("8e2f26"), Color("3f5a6e"), Color("7a5a34")][index]
	city._box("stucco", Vector3(0, 3.5, 0), Vector3(16, 7, 11), red, true)
	city._gable(7.0, Vector2(16.6, 12), 3.6, Color("8a8478"), red)
	city._box("paint", Vector3(0, 2.4, 5.55), Vector3(5, 4.8, 0.1), Color("3a2a20"))
	city._label(FARM_NAMES[index].to_upper(), Vector3(0, 6.0, 5.7), 0.009)
	city._xf = Transform3D.IDENTITY
	_silo(c + Vector3(30, 0, -20))
	city._car(c + Vector3(0, 0, -12), PI / 2.0 + index)
	_windmill(c + Vector3(-34, 0, -6))
	# Fence with a gate on the south side.
	var half := farm.z - 6.0
	for n in int(half * 2.0 / 4.0):
		var t := -half + n * 4.0
		for line in [[Vector3(t, 0, -half), Vector3(t + 4, 0, -half)], [Vector3(t, 0, half), Vector3(t + 4, 0, half)],
				[Vector3(-half, 0, t), Vector3(-half, 0, t + 4)], [Vector3(half, 0, t), Vector3(half, 0, t + 4)]]:
			var a: Vector3 = c + line[0]
			var b: Vector3 = c + line[1]
			# Gaps where someone drives in.
			if road_distance(Vector2(a.x, a.z)) < 7.0 or (line[0].z == half and absf(t) < 7.0):
				continue
			city._box("fence", on_ground(a.x, a.z, 0.6), Vector3(0.2, 1.2, 0.2), wood)
			for y in [0.55, 1.0]:
				city._beam("fence", on_ground(a.x, a.z, y), on_ground(b.x, b.z, y), 0.1, wood)
	_field(Rect2(c.x - 30, c.z + 4, 26, 30), index)
	_field(Rect2(c.x + 4, c.z + 4, 26, 30), index + 1)
	# Hay bales and a tractor.
	for n in 6:
		var at := c + Vector3(8.0 + (n % 3) * 2.2, 0.8 + (1.5 if n > 2 else 0.0), -8.0)
		city._box("paint", at, Vector3(2.0, 1.5, 1.5), Color("d8b24a"), n < 3)
	_tractor(c + Vector3(-8, 0, -6), [Color("2f7a3a"), Color("c4352a"), Color("2f5fa8")][index])


## Three kinds of crop: tall leaves, round heads and golden rows.
func _field(rect: Rect2, kind: int) -> void:
	city._floor("dirt", Vector3(rect.get_center().x, 0.03, rect.get_center().y), rect.size, Color(0.8, 0.62, 0.45))
	for row in int(rect.size.x / 3.0):
		var x := rect.position.x + 1.5 + row * 3.0
		if kind % 3 == 2:
			city._box("paint", Vector3(x, 0.45, rect.get_center().y), Vector3(1.1, 0.8, rect.size.y - 2), Color("cfa93e"))
			continue
		for n in int(rect.size.y / 2.5):
			var at := Vector3(x, 0, rect.position.y + 1.5 + n * 2.5)
			city._model("psx/psx_%s.glb" % ("fern" if kind % 3 == 0 else "bush"), at, 1.5 if kind % 3 == 0 else 0.55, {}, "tree")


func _mesh_node(mesh: Mesh, at: Vector3, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.visibility_range_end = 420.0
	parent.add_child(instance)
	return instance


func _silo(at: Vector3) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 3.0
	tube.bottom_radius = 3.0
	tube.height = 13.0
	tube.radial_segments = 14
	_mesh_node(tube, at + Vector3(0, 6.5, 0), Color("c9c4b6"))
	var cap := SphereMesh.new()
	cap.radius = 3.0
	cap.height = 3.0
	cap.is_hemisphere = true
	_mesh_node(cap, at + Vector3(0, 13, 0), Color("8a8f96"))
	city._collide_world(at + Vector3(0, 6.5, 0), Vector3(5, 13, 5))


func _windmill(at: Vector3) -> void:
	var metal := Color("8b8f92")
	for x in [-1.6, 1.6]:
		for z in [-1.6, 1.6]:
			city._beam("paint", at + Vector3(x, 0, z), at + Vector3(x * 0.2, 11, z * 0.2), 0.18, metal)
	city._collide_world(at + Vector3(0, 2, 0), Vector3(3.4, 4, 3.4))
	var rotor := Node3D.new()
	rotor.position = at + Vector3(0, 11, 0.7)
	add_child(rotor)
	for n in 10:
		var blade := BoxMesh.new()
		blade.size = Vector3(0.7, 2.6, 0.08)
		var arm := Node3D.new()
		arm.rotation.z = n * TAU / 10.0
		rotor.add_child(arm)
		_mesh_node(blade, Vector3(0, 1.8, 0), Color("d8d4c8"), arm)
	_rotors.append(rotor)


func _tractor(at: Vector3, color: Color) -> void:
	city._box("paint", at + Vector3(0, 1.1, 0), Vector3(1.4, 0.8, 3.0), color, true)
	city._box("paint", at + Vector3(0, 2.0, -0.7), Vector3(1.4, 1.1, 1.3), Color("2b3038"))
	city._box("paint", at + Vector3(0, 2.6, -0.7), Vector3(1.6, 0.12, 1.5), color)
	for side in [-1.0, 1.0]:
		for wheel in [[-0.8, 0.85], [1.1, 0.5]]:
			var tyre := CylinderMesh.new()
			tyre.top_radius = wheel[1]
			tyre.bottom_radius = wheel[1]
			tyre.height = 0.45
			_mesh_node(tyre, at + Vector3(side * 0.95, wheel[1], wheel[0]), Color("17171a")).rotation.z = PI / 2.0


func _bridges() -> void:
	var wood := Color("7a5a3c")
	for z in BRIDGES:
		var x := river_x(z)
		var deck := _plateau(x, z) + 0.25
		var half := 30.0
		# The road meets the deck at each bank.
		city._box("fence", Vector3(x, deck - 0.2, z), Vector3(half * 2.0, 0.4, 8), wood, true)
		for side in [-3.9, 3.9]:
			city._box("fence", Vector3(x, deck + 1.0, z + side), Vector3(half * 2.0, 0.18, 0.18), wood)
			city._collide_world(Vector3(x, deck + 0.6, z + side), Vector3(half * 2.0, 1.2, 0.3))
			for n in 13:
				var post := x - half + n * 5.0
				city._box("fence", Vector3(post, deck + 0.5, z + side), Vector3(0.25, 1.1, 0.25), wood)
		for dx in [-10.0, 10.0]:
			city._box("brick", Vector3(x + dx, deck - 2.4, z), Vector3(1.6, 4.0, 7), Color("9a938a"))


func _landmarks() -> void:
	var wood := Color("6e5138")
	# Lake dock.
	var dock := Vector3(LAKE.x + LAKE_SIZE.x + 6, -0.55, LAKE.y)
	city._box("fence", dock + Vector3(-12, 0, 0), Vector3(30, 0.3, 4), wood, true)
	for n in 6:
		city._box("fence", dock + Vector3(-25 + n * 5.0, -1.2, 2), Vector3(0.35, 3, 0.35), wood)
	# Cabins hidden in the woods, one of them falling apart, and a campsite.
	for i in 3:
		var spot: Vector2 = [Vector2(-1130, 100), Vector2(-920, -130), Vector2(-1190, -430)][i]
		city._xf = Transform3D(Basis(Vector3.UP, 0.8 + i * 2.1), on_ground(spot.x, spot.y))
		var color := Color("7d5c40") if i < 2 else Color("5b5348")
		city._box("fence", Vector3(0, 1.6, 0), Vector3(7, 3.2, 5), color, true)
		city._box("brick", Vector3(0, -1.5, 0), Vector3(7, 3, 5), Color("8a8378"))
		city._gable(3.2, Vector2(7.6, 5.8), 2.0 if i < 2 else 1.1, Color("5a3a2c"), color)
		city._box("paint", Vector3(0, 1.1, 2.55), Vector3(1.2, 2.2, 0.1), Color("2a1c14"))
		city._xf = Transform3D.IDENTITY
	var camp := Vector2(-960, 40)
	for i in 3:
		city._xf = Transform3D(Basis(Vector3.UP, i * TAU / 3.0), on_ground(camp.x, camp.y))
		city._gable(0.0, Vector2(2.6, 2.4), 1.7, [Color("c4572a"), Color("2f6f73"), Color("8a7a30")][i], Color("8a7a5a"))
		city._xf = Transform3D.IDENTITY
		var turn := i * TAU / 3.0
		city._beam("fence", on_ground(camp.x + cos(turn) * 4.0, camp.y + sin(turn) * 4.0, 0.3),
			on_ground(camp.x + cos(turn + 0.8) * 4.0, camp.y + sin(turn + 0.8) * 4.0, 0.3), 0.45, wood)
	city._box("lamp", on_ground(camp.x, camp.y, 0.25), Vector3(0.8, 0.5, 0.8), Color("ff8a2a"))
	# Lookout over the falls.
	var edge := Vector2(river_x(CLIFF_Z) + 34.0, CLIFF_Z - 18.0)
	var floor_y := height(edge.x, edge.y)
	city._box("fence", Vector3(edge.x, floor_y - 0.1, edge.y), Vector3(12, 0.5, 9), wood, true)
	for x in [-6.0, 6.0]:
		city._box("fence", Vector3(edge.x + x, floor_y + 0.7, edge.y), Vector3(0.2, 1.2, 9), wood, true)
	city._box("fence", Vector3(edge.x, floor_y + 0.7, edge.y + 4.5), Vector3(12, 1.2, 0.2), wood, true)
	city._xf = Transform3D(Basis(), Vector3(edge.x, floor_y, edge.y))
	city._label("MIRANTE DA CACHOEIRA", Vector3(0, 1.7, -4.6), 0.01)
	city._xf = Transform3D(Basis(Vector3.UP, PI / 2.0), on_ground(EAST + 8.0, -50.0))
	city._label("INTERIOR - FAZENDAS E CACHOEIRA", Vector3(0, 3.0, 0), 0.016)
	city._xf = Transform3D.IDENTITY


## Waterfall roar in place, birds and wind while the listener is in the country.
func _sounds() -> void:
	var rate := 11025
	for kind in 2:
		var count := rate * (3 if kind == 0 else 9)
		var data := PackedByteArray()
		data.resize(count * 2)
		var low := 0.0
		for i in count:
			var t := float(i) / rate
			low = lerpf(low, _rng.randf_range(-1.0, 1.0), 0.35 if kind == 0 else 0.03)
			var sample := low * (16000.0 if kind == 0 else 5000.0)
			if kind == 1:
				for start in [1.0, 1.18, 1.36, 4.5, 4.75, 7.2]:
					var age: float = t - start
					if age > 0.0 and age < 0.12:
						sample += sin(TAU * (2600.0 * age + 5000.0 * age * age)) * sin(PI * age / 0.12) * 2500.0
			data.encode_s16(i * 2, clampi(int(sample), -32000, 32000))
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = rate
		stream.data = data
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
		if kind == 0:
			var roar := AudioStreamPlayer3D.new()
			roar.bus = "SFX"
			roar.stream = stream
			roar.unit_size = 14.0
			roar.max_distance = 220.0
			roar.position = Vector3(river_x(CLIFF_Z), 4, CLIFF_Z)
			roar.autoplay = true
			add_child(roar)
		else:
			_player_sound.bus = "SFX"
			_player_sound.stream = stream
			add_child(_player_sound)


func _process(delta: float) -> void:
	for rotor in _rotors:
		rotor.rotation.z += delta * 1.4
	var camera := get_viewport().get_camera_3d()
	var outside: bool = camera != null and camera.global_position.x < EAST + 60.0
	if outside != _player_sound.playing and _player_sound.stream:
		_player_sound.playing = outside
