extends Node3D
## Costa Viva map: hills to the north, three neighborhoods on a street grid, beach to the south.
## Original PS2-era look: low-poly meshes, small painted textures, one mesh per texture per block.
## Deterministic (fixed seed), so the map is the same on every run.

const WATER := preload("res://shaders/water.gdshader")
const TEXTURES := "res://assets/textures/%s.png"

const BLOCKS := 12
const PITCH := 64.0
const ROAD := 14.0
const BLOCK := PITCH - ROAD
const HALF := BLOCKS * PITCH / 2.0
const CURB := 0.12
const SPAWN := Vector3(8.5, 0.2, 160.0)
const PARK := Vector2i(5, 8)
const GAS := Vector2i(3, 8)
const PARKING := Vector2i(3, 6)
const GARAGE := Vector2i(7, 8)
const GARAGE_CENTER := Vector3(96, 0, 160)
const POLICE := Vector2i(6, 8)
const HOSPITAL := Vector2i(4, 8)
## Where people are let out: in front of each door.
const POLICE_DOOR := Vector3(28.0, 0.2, 160.0)
const HOSPITAL_DOOR := Vector3(-91.0, 0.2, 160.0)
const CarModel := preload("res://scripts/car_model.gd")
const COURTS: Array[Vector2i] = [Vector2i(2, 9), Vector2i(8, 2)]
## Elevated highway along one avenue, high enough to walk and drive under.
const OVERPASS_X := 2.0 * PITCH
const OVERPASS_Y := 8.0
const HILL_END := HALF + 300.0
const HILL_STEP := 10.0
const STREAM_CHUNK_HALF := 36.0
## Park to the west, airport and harbor to the east.
const SIDE := 300.0
const EDGE := HALF + ROAD / 2.0
const RUNWAY_X := EDGE + 200.0
# Passenger terminal: 60 x 36 m, street door to the west, gate door to the east.
const TERMINAL := Vector3(EDGE + 110.0, 0, -EDGE / 2.0 - 130.0)
const PIER_X := -150.0

const PASTEL: Array[Color] = [Color("e8b48c"), Color("a9c6b4"), Color("ecd58e"), Color("c9a2a0"),
	Color("b7c4d6"), Color("e3dccb"), Color("d98f6a"), Color("9fb37e")]
const PAINT: Array[Color] = [Color("8d2f2a"), Color("2f4d7a"), Color("d8d4c8"), Color("2c2c30"),
	Color("c8922e"), Color("3f6b4a"), Color("6d5a86")]
const SHOPS: Array[String] = ["MERCADINHO FAROL", "LANCHES DO CAIS", "FARMÁCIA AURORA", "BAR SETE ONDAS",
	"PADARIA MARÉ ALTA", "OFICINA DO BETO", "SURF JANGADA", "LAVANDERIA SOL"]
const HOUSE_COLORS: Array[Color] = [Color("d9c3a0"), Color("c7b299"), Color("a99a82"), Color("b9a58c"),
	Color("cfae86"), Color("9aa08c"), Color("b98a6c"), Color("ded6c2")]
## Hills inside the city: center, and the three-by-three blocks each one replaces.
const CITY_HILLS: Array[Vector3] = [Vector3(-224, 0, -96), Vector3(224, 0, 160)]
const HILL_RADIUS := 94.0
const HILL_TOP := 22.0
const STADIUM := Vector3(256, 0, -128)
# Models by Quaternius and KayKit (CC0), see assets/models/*/LICENSE.txt.
const MODELS := "res://assets/models/"
const POOR_HOUSES: Array[String] = ["1Story", "1Story", "1Story", "1Story_GableRoof", "1Story_RoundRoof", "1Story_Sign", "2Story_Slim", "2Story_GableRoof"]
const HOUSES: Array[String] = ["1Story", "1Story", "1Story", "1Story_GableRoof", "1Story_GableRoof", "2Story", "2Story_Balcony", "2Story_Columns", "2Story_Sidehouse"]
# Cars by Kayque Rotondo (CC0).
const CARS: Array[String] = ["street_hatchback_bombom", "street_coupe_dengo", "street_wagon_rapadura",
	"street_hatchback_cocada", "street_hatchback_jujuba", "street_minivan_pudim", "rally_sedan_quindim",
	"rally_coupe_brasa", "rally_suv_pamonha", "rally_pickup_cuscuz"]
const CAR_RANGE := 120.0
const HOUSE_SCALE := 3.0
# Model material -> own texture, so walls and roofs are not flat colour.
const SKINS := {"Main": "stucco", "Dark": "roof", "Bricks": "brick"}
const BILLBOARDS: Array[String] = ["RÁDIO COSTA 98.3", "SUCOS DA ORLA", "MOTOS LADEIRA", "VISITE O FAROL"]

var stream_distance := 260.0
var _rng := RandomNumberGenerator.new()
var _solids := StaticBody3D.new()
var _materials := {}
var _surfaces := {}
var _chunk: Node3D
var _chunks: Array[Node3D] = []
var _xf := Transform3D.IDENTITY
var _stream_target: Node3D
var _stream_timer := 0.0
## Transform and size of every street house, for tests.
var houses: Array[Dictionary] = []
## Every parked car, so the player can take it: instance in the chunk's MultiMesh plus its collider.
var parked: Array[Dictionary] = []
## Shops by name, for the map.
var shops: Array[Dictionary] = []
# Tall original peak in the northern range, drivable (about 35 degrees at most).
const PEAK := Vector2(190.0, 215.0) # x, meters north of the grid
const PEAK_RADIUS := 170.0
const PEAK_HEIGHT := 70.0
var _parts := {}
# Plain models exist once in memory and are repeated per chunk with a MultiMesh.
var _shared := {}
var _instances := {}
var _last_frame := 0
var _textures := {}
var _cutouts := {}
# Anything shorter than this stops being drawn SMALL_RANGE meters away.
const SMALL_HEIGHT := 2.0
const SMALL_RANGE := 90.0
var _ground_faces := PackedVector3Array()
# Bumps as (x, z, radius), with their heights.
const BUMPS: Array[Vector3] = [Vector3(-24, -24, 150), Vector3(40, 56, 80), Vector3(-70, -110, 80)]
const BUMP_HEIGHTS: Array[float] = [8.0, 3.5, 3.0]
# Flat outside this: spawn to the south, highway to the north, city hill to the west, overpass to the east.
const RELIEF := Rect2(-128, -180, 232, 308)
const CELL := 2.0
const Countryside := preload("res://scripts/countryside.gd")
const WINDING := 7.0 # Meters a street can swing to each side.


static func district_name(z: float) -> String:
	if z < -HALF:
		return "Morro do Mirante"
	if z < -128.0:
		return "Vila da Ladeira"
	if z < 128.0:
		return "Centro"
	if z < HALF:
		return "Bairro Maré"
	return "Praia do Farol"


## Ground height north of the city: flat behind the last street, then rolling hills.
static func hill_height(x: float, z: float) -> float:
	var depth := -HALF - z
	var rolling := smoothstep(30.0, 240.0, depth) * (26.0 + 12.0 * sin(x * 0.011) + 7.0 * cos(x * 0.027 + depth * 0.019))
	var peak := Vector2(x - PEAK.x, depth - PEAK.y).length() / PEAK_RADIUS
	return rolling + (PEAK_HEIGHT * (0.5 + 0.5 * cos(PI * peak)) if peak < 1.0 else 0.0)


## Builds the city a little per frame, so phones keep responding. `progress` gets 0..1.
func build(progress: Callable) -> void:
	_rng.seed = 2026
	_build_ground()
	for i in BLOCKS:
		for j in BLOCKS:
			var center := Vector3(-HALF + PITCH * (i + 0.5), 0.0, -HALF + PITCH * (j + 0.5))
			if _replaced(center):
				continue
			_begin_chunk(center)
			_build_block(Vector2i(i, j), center)
			_end_chunk()
			await _breathe(progress, 0.75 * (i * BLOCKS + j) / (BLOCKS * BLOCKS))
	var steps: Array[Callable] = [_build_road_paint, _build_overpass, _build_highway,
		_build_city_hill.bind(0), _build_city_hill.bind(1), _build_stadium, _build_skyline, _build_beach,
		_build_hills, _build_west_park, _build_airport, _build_harbor, _build_pier, _build_mountains,
		_build_bounds, _build_ground_collider]
	var countryside := Countryside.new()
	countryside.city = self
	add_child(countryside)
	await countryside.build(progress)
	for n in steps.size():
		steps[n].call()
		await _breathe(progress, 0.75 + 0.25 * (n + 1) / steps.size())
	# Added last: a body already in the tree is rebuilt on every new shape.
	add_child(_solids)


func _breathe(progress: Callable, done: float) -> void:
	if Time.get_ticks_msec() - _last_frame < 50:
		return
	progress.call(done)
	await get_tree().process_frame
	_last_frame = Time.get_ticks_msec()


func configure_streaming(target: Node3D) -> void:
	_stream_target = target
	_update_streaming()


func _process(delta: float) -> void:
	_stream_timer += delta
	if _stream_timer >= 0.2:
		_stream_timer = 0.0
		_update_streaming()


func _update_streaming() -> void:
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(_stream_target) or camera == null:
		return
	for chunk in _chunks:
		var center: Vector3 = chunk.get_meta("center")
		chunk.visible = center.distance_to(camera.global_position) - STREAM_CHUNK_HALF < stream_distance


## 0 outside the old centre, 1 well inside it. Only there do the streets climb and wind.
static func _mask(x: float, z: float) -> float:
	var end := RELIEF.end
	return smoothstep(RELIEF.position.x, RELIEF.position.x + 56.0, x) * (1.0 - smoothstep(end.x - 56.0, end.x, x)) \
		* smoothstep(RELIEF.position.y, RELIEF.position.y + 56.0, z) * (1.0 - smoothstep(end.y - 56.0, end.y, z))


## Height of the streets. Takes grid coordinates, the ones before `bend`.
static func relief(x: float, z: float) -> float:
	var mask := _mask(x, z)
	if mask <= 0.0:
		return 0.0
	var height := 0.0
	for i in BUMPS.size():
		var d := Vector2(x - BUMPS[i].x, z - BUMPS[i].y).length() / BUMPS[i].z
		if d < 1.0:
			height += BUMP_HEIGHTS[i] * (0.5 + 0.5 * cos(PI * d))
	return height * mask


## Where a point of the straight grid ends up: the streets of the centre are bent sideways.
static func bend(at: Vector2) -> Vector2:
	var mask := _mask(at.x, at.y)
	return at + Vector2(sin(at.y * 0.047 + 0.6) + 0.35 * sin(at.y * 0.11),
		sin(at.x * 0.052 + 2.0) + 0.35 * sin(at.x * 0.123)) * WINDING * mask


## The grid point that `bend` moved to `at`.
static func unbend(at: Vector2) -> Vector2:
	var guess := at
	for i in 12:
		guess += (at - bend(guess)) * 0.7
	return guess


## A heading on the grid turned to follow the bent street. `across` takes the local x axis as the street.
static func turned(at: Vector3, yaw: float, across := false) -> float:
	var axis := Vector2(sin(yaw), cos(yaw))
	if across:
		axis = Vector2(cos(yaw), -sin(yaw))
	var here := Vector2(at.x, at.z)
	var bent := bend(here + axis * 3.0) - bend(here - axis * 3.0)
	return yaw + angle_difference(atan2(axis.x, axis.y), atan2(bent.x, bent.y))


static func _lifted(at: Vector3) -> Vector3:
	var moved := bend(Vector2(at.x, at.z))
	return Vector3(moved.x, at.y + relief(at.x, at.z), moved.y)


## A flat ground layer bent over the relief. `solid` also makes it walkable.
func _drape(key: String, rect: Rect2, y: float, color: Color, solid := false) -> void:
	var hilly := rect.intersects(RELIEF)
	var longest := maxf(rect.size.x, rect.size.y)
	if hilly and longest > CELL:
		var half := rect.size * (Vector2(0.5, 1.0) if rect.size.x >= rect.size.y else Vector2(1.0, 0.5))
		# Cut on the CELL grid so stacked layers bend at the same places.
		var axis := 0 if rect.size.x >= rect.size.y else 1
		var cut := snappedf(rect.position[axis] + rect.size[axis] / 2.0, CELL)
		if cut > rect.position[axis] + 0.01 and cut < rect.end[axis] - 0.01:
			half[axis] = cut - rect.position[axis]
		var other := Vector2(rect.position.x + (half.x if axis == 0 else 0.0), rect.position.y + (half.y if axis == 1 else 0.0))
		var rest := rect.size
		rest[axis] -= half[axis]
		_drape(key, Rect2(rect.position, half), y, color, solid)
		_drape(key, Rect2(other, rest), y, color, solid)
		return
	var a := rect.position
	var b := rect.end
	var corners := [Vector3(a.x, y, b.y), Vector3(a.x, y, a.y), Vector3(b.x, y, a.y), Vector3(b.x, y, b.y)]
	if hilly:
		corners = corners.map(_lifted)
	_quad(key, corners, Rect2(rect.position / 4.0, rect.size / 4.0), color, true)
	if solid and hilly:
		for i in [0, 1, 2, 0, 2, 3]:
			_ground_faces.append(corners[i])


func _build_ground_collider() -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(_ground_faces)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	_solids.add_child(collider)


## Stone base under a building standing on a slope. `_xf` is the building.
func _foundation(size: Vector2) -> void:
	if _xf.origin.y > 0.5:
		_box("brick", Vector3(0, -3.0, 0), Vector3(size.x, 6.0, size.y), Color("b8ab97"), true)


## True for blocks covered by a hill or the stadium.
static func _replaced(center: Vector3) -> bool:
	for hill in CITY_HILLS:
		if absf(center.x - hill.x) <= PITCH and absf(center.z - hill.z) <= PITCH:
			return true
	return absf(center.x - STADIUM.x) < PITCH and absf(center.z - STADIUM.z) < PITCH


## Centre line of the curved elevated highway.
static func highway_z(x: float) -> float:
	return -232.0 + 28.0 * sin(x / 110.0)


static func city_hill_height(distance: float) -> float:
	return HILL_TOP * (1.0 - smoothstep(18.0, HILL_RADIUS, distance))


# --- Blocks -----------------------------------------------------------------

func _build_block(cell: Vector2i, center: Vector3) -> void:
	var half := BLOCK / 2.0
	var residential := cell.y >= 8 or cell.y <= 3
	var downtown := cell.x >= 4 and cell.x <= 7 and not residential
	var block := Rect2(center.x - half, center.z - half, BLOCK, BLOCK)
	if block.intersects(RELIEF):
		_drape("sidewalk", block, CURB, Color.WHITE, true)
		for n in int(BLOCK / CELL):
			var from := -half + n * CELL
			for side in [-half, half]:
				for edge in [[Vector3(from, 0, side), Vector3(from + CELL, 0, side)], [Vector3(side, 0, from), Vector3(side, 0, from + CELL)]]:
					var a := _lifted(center + edge[0])
					var b := _lifted(center + edge[1])
					_quad("stucco", [a, a + Vector3(0, CURB, 0), b + Vector3(0, CURB, 0), b], Rect2(0, 0, 0.5, 0.1), Color("b0a997"), true)
					_quad("stucco", [b, b + Vector3(0, CURB, 0), a + Vector3(0, CURB, 0), a], Rect2(0, 0, 0.5, 0.1), Color("b0a997"), true)
	else:
		_box("sidewalk", center + Vector3(0, CURB / 2, 0), Vector3(BLOCK, CURB, BLOCK), Color.WHITE, true)
	if cell == GARAGE:
		_build_garage(center)
		return
	if cell == POLICE:
		_build_station(center)
		return
	if cell == HOSPITAL:
		_build_hospital(center)
		return
	if residential:
		var yard := "grass"
		_floor(yard, center + Vector3(0, CURB + 0.01, 0), Vector2(BLOCK - 6, BLOCK - 6))
	_build_street_props(cell, center)
	if residential:
		for side in [-1.0, 1.0]:
			_floor("grass", center + Vector3(0, CURB + 0.008, side * (half - 1.6)), Vector2(BLOCK - 3, 1.1))
			_floor("grass", center + Vector3(side * (half - 1.6), CURB + 0.008, 0), Vector2(1.1, BLOCK - 5))

	if cell == PARK:
		_build_park(center)
	elif cell in COURTS:
		_build_court(center)
	elif cell == GAS:
		_build_gas_station(center)
	elif cell == PARKING:
		_floor("asphalt", center + Vector3(0, CURB + 0.02, 0), Vector2(BLOCK - 6, BLOCK - 6))
		for x in range(-18, 19, 6):
			for z in [-12.0, 0.0, 12.0]:
				if _rng.randf() < 0.6:
					_car(center + Vector3(x, CURB, z), 0.0)
	elif residential:
		for x in [-16.0, 0.0, 16.0]:
			for side in [-1.0, 1.0]:
				var at := center + Vector3(x + _rng.randf_range(-1.8, 1.8), CURB,
					13.0 * side + _rng.randf_range(-2.0, 2.0))
				var turn := (0.0 if side > 0 else PI) + _rng.randf_range(-0.2, 0.2)
				if absf(at.z - highway_z(at.x)) < 14.0:
					continue
				if _rng.randf() < 0.1:
					_empty_lot(at)
				else:
					_lot(at, turn, cell.y <= 3)
		_backyards(center)
	elif downtown:
		for x in [-20.0, 0.0, 20.0]:
			_tree(center + Vector3(x, CURB, 0))
			_prop("bench", center + Vector3(x, CURB, 2.0), 0.0, 4.7, true)
		for x in [-11.5, 11.5]:
			for z in [-11.5, 11.5]:
				_tower(center + Vector3(x, CURB, z))
	else:
		for x in [-11.5, 11.5]:
			for side in [-1.0, 1.0]:
				_shop(center + Vector3(x, CURB, 14.0 * side), 0.0 if side > 0 else PI)
		_build_billboard(center)


## Greenery and clutter between the two rows of houses.
func _backyards(center: Vector3) -> void:
	for x in [-20.0, -12.0, -4.0, 4.0, 12.0, 20.0]:
		var at := center + Vector3(x + _rng.randf_range(-2, 2), CURB, _rng.randf_range(-3, 3))
		if absf(at.z - highway_z(at.x)) < 9.0:
			continue
		var pick := _rng.randf()
		if pick < 0.55:
			_plant(at)
		elif pick < 0.8:
			var file := "psx/psx_bush.glb"
			_model(file, _lifted(at), _rng.randf_range(1.2, 2.0) / _load_model(file).box.size.y, {}, "tree")
		else:
			_prop(["box_A", "box_B", "trash_A", "trash_B", "dumpster"][_rng.randi() % 5], at, _rng.randf_range(0, TAU), 4.5)


## A house with yard, fence and sometimes a parked car. Faces local +z.
func _lot(at: Vector3, turn: float, poor: bool) -> void:
	_xf = Transform3D(Basis(Vector3.UP, turned(at, turn, true)), _lifted(at))
	var size := _house(poor)
	_foundation(size)
	houses.append({"at": _xf, "size": size})
	var front := size.y / 2.0 + 4.2
	for x in [-5.0, 5.0]:
		if _rng.randf() < 0.75:
			_panel("chain", _on_slope(Vector3(x, 0.6, front)), Vector2(5.0, 1.2), Color.WHITE)
	for x in [-6.0, -3.6, 3.8]:
		if _rng.randf() < 0.4:
			_cross("bush", _on_slope(Vector3(x, 0, front - _rng.randf_range(0.8, 2.6))), Vector2(1.6, 1.3))
	for x in [-7.0, -2.8, 3.0, 6.4]:
		if _rng.randf() < 0.45:
			var file: String = "psx/psx_%s.glb" % ["fern", "bush"][_rng.randi() % 2]
			var tall: float = _load_model(file).box.size.y
			_model(file, _on_slope(Vector3(x, 0, front - _rng.randf_range(0.6, 1.4))), _rng.randf_range(0.7, 1.1) / tall, {}, "tree")
	var yard := _xf
	yard.origin.y = at.y
	_xf = Transform3D.IDENTITY
	if _rng.randf() < 0.3:
		_plant(yard * Vector3(7.2, 0, -3.0))
	if _rng.randf() < 0.3:
		_car(yard * Vector3(-7.0, 0, 2.5), turn + _rng.randf_range(-0.15, 0.15))


## Moves a yard item (in `_xf` space) from the house floor down to the ground under it.
func _on_slope(local: Vector3) -> Vector3:
	var world := _xf * local
	var under := unbend(Vector2(world.x, world.z))
	var base := unbend(Vector2(_xf.origin.x, _xf.origin.z))
	return local + Vector3(0, relief(under.x, under.y) - relief(base.x, base.y), 0)


func _empty_lot(at: Vector3) -> void:
	_floor("dirt", at + Vector3(0, 0.03, 0), Vector2(13, 14))
	for i in 4:
		var spot := at + Vector3(_rng.randf_range(-5, 5), 0, _rng.randf_range(-5, 5))
		_cross_world("bush", _lifted(spot), Vector2(1.8, 1.4))
	if _rng.randf() < 0.6:
		_car(at, _rng.randf_range(0, TAU))
	_panel("chain", _lifted(at + Vector3(0, 0.8, -7)), Vector2(12, 1.6), Color.WHITE)


## Places a house model at `_xf` and returns its footprint (width, depth).
func _house(poor: bool) -> Vector2:
	var names := POOR_HOUSES if poor else HOUSES
	var color: Color = HOUSE_COLORS[_rng.randi() % HOUSE_COLORS.size()]
	var model := names[_rng.randi() % names.size()]
	var size := _building(model, HOUSE_SCALE, color)
	if model == "1Story":
		var top: float = _load_model("quaternius/1Story_Mat.glb").box.size.y * HOUSE_SCALE
		_hip(top - 0.35, size + Vector2(0.8, 0.8), 1.6, Color("9a6650") if _rng.randf() < 0.6 else Color("8a8078"))
	# The models only have windows on the front.
	for side in [-1.0, 1.0]:
		for z in [-size.y / 4.0, size.y / 4.0]:
			var at := Vector3(side * (size.x / 2.0 - 0.1), 2.1, z)
			_box("paint", at, Vector3(0.08, 1.3, 1.4), Color("e4dccb"))
			_box("paint", at + Vector3(side * 0.04, 0, 0), Vector3(0.04, 1.05, 1.15), Color("2b3640"))
	return size


func _building(model: String, size: float, color: Color) -> Vector2:
	var tints := {"Main": color, "Bricks": color.darkened(0.08), "Light": color.lightened(0.3),
		"Dark": Color("5b4a44")}
	var box := _model("quaternius/%s_Mat.glb" % model, Vector3.ZERO, size, tints)
	_collide(Vector3(0, box.y / 2.0, 0), box)
	return Vector2(box.x, box.z)


## Places a model in the current chunk, standing on `at` (in `_xf` space). Returns its size.
## Plain models are instanced; tinted ones (houses) are merged, so a chunk of them is few draws.
func _model(file: String, at: Vector3, size: float, tints := {}, key := "paint", stretch := 1.0) -> Vector3:
	var model := _load_model(file)
	var box: AABB = model.box
	var offset := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var scale := Vector3(size, size * stretch, size)
	var place := _xf * Transform3D(Basis().scaled(scale), at - offset * scale)
	if tints.is_empty():
		var id := file + key
		if not _shared.has(id):
			_share(id, model, size, key)
		if not _instances.has(id):
			_instances[id] = []
		var unit: float = 1.0 / _shared[id].scale
		_instances[id].append(place * Transform3D(Basis().scaled(Vector3.ONE * unit), Vector3.ZERO))
	else:
		_append(_surfaces, model, place, tints, key)
	return box.size * scale


func _share(id: String, model: Dictionary, size: float, key: String) -> void:
	var batches := {}
	# Built at its first size, so projected textures keep their real scale.
	_append(batches, model, Transform3D(Basis().scaled(Vector3.ONE * size), Vector3.ZERO), {}, key)
	var mesh := ArrayMesh.new()
	for batch in batches:
		_add_surface(mesh, batches[batch], batch)
	var far := CAR_RANGE if key == "car" else (SMALL_RANGE if model.box.size.y * size < SMALL_HEIGHT else 0.0)
	_shared[id] = {"mesh": mesh, "scale": size, "range": far}


func _append(batches: Dictionary, model: Dictionary, place: Transform3D, tints: Dictionary, key: String) -> void:
	var turn := Transform3D(place.basis.orthonormalized(), Vector3.ZERO)
	for part in model.parts:
		var skin: String = SKINS.get(part.name, "") if key == "paint" else ""
		var target := key if skin == "" else skin
		if key == "car" or key == "tree":
			# Textured parts keep their image; the rest is flat colour.
			target = "paint"
			if part.texture != null:
				target = "tex:" + part.texture.resource_path
				_textures[target] = part.texture
				_cutouts[target] = part.cutout
		var batch := _batch(batches, target)
		var first: int = batch.v.size()
		var points: PackedVector3Array = place * (part.vertices as PackedVector3Array)
		var normals: PackedVector3Array = turn * (part.normals as PackedVector3Array)
		var colors := PackedColorArray()
		colors.resize(points.size())
		colors.fill(tints.get(part.name, part.color))
		var uvs: PackedVector2Array = part.uvs.duplicate()
		uvs.resize(points.size())
		if skin != "":
			# Project along the face's main axis, repeating every 4 m.
			for i in points.size():
				var n := normals[i].abs()
				var point := points[i]
				uvs[i] = (Vector2(point.x, point.z) if n.y > 0.7 else Vector2(point.x if n.z > n.x else point.z, -point.y)) / 4.0
		batch.v.append_array(points)
		batch.n.append_array(normals)
		batch.c.append_array(colors)
		batch.uv.append_array(uvs)
		for i in part.indices:
			batch.i.push_back(first + i)


func _load_model(file: String) -> Dictionary:
	if _parts.has(file):
		return _parts[file]
	var scene: Node = (load(MODELS + file) as PackedScene).instantiate()
	var parts: Array[Dictionary] = []
	var box := AABB()
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		# Cabin and flat shadow of the cars are never seen.
		if node.name.begins_with("Interior") or node.name.begins_with("Shadow"):
			continue
		var xform: Transform3D = node.transform
		var parent: Node = node.get_parent()
		while parent != scene:
			if parent is Node3D:
				xform = parent.transform * xform
			parent = parent.get_parent()
		for i in node.mesh.get_surface_count():
			var arrays: Array = node.mesh.surface_get_arrays(i)
			var material: BaseMaterial3D = node.mesh.surface_get_material(i)
			var vertices: PackedVector3Array = xform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var normals: PackedVector3Array = Transform3D(xform.basis.orthonormalized(), Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			var uvs := PackedVector2Array()
			if arrays[Mesh.ARRAY_TEX_UV] != null:
				uvs = arrays[Mesh.ARRAY_TEX_UV]
			for v in vertices:
				box = AABB(v, Vector3.ZERO) if box.size == Vector3.ZERO and box.position == Vector3.ZERO else box.expand(v)
			parts.append({"name": material.resource_name, "color": material.albedo_color, "texture": material.albedo_texture,
				"cutout": material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED,
				"vertices": vertices,
				"normals": normals, "uvs": uvs, "indices": arrays[Mesh.ARRAY_INDEX]})
	scene.free()
	_parts[file] = {"parts": parts, "box": box}
	return _parts[file]





## Four-sided roof.
func _hip(base: float, size: Vector2, rise: float, color: Color) -> void:
	var x := size.x / 2.0
	var z := size.y / 2.0
	var a := Vector3(-x, base, z)
	var b := Vector3(x, base, z)
	var c := Vector3(x, base, -z)
	var d := Vector3(-x, base, -z)
	var left := Vector3(-x * 0.4, base + rise, 0)
	var right := Vector3(x * 0.4, base + rise, 0)
	var tiles := Rect2(0, 0, 3, 1.4)
	_quad("roof", [a, left, right, b], tiles, color)
	_quad("roof", [c, right, left, d], tiles, color)
	_quad("roof", [b, right, right, c], tiles, color)
	_quad("roof", [d, left, left, a], tiles, color)


func _shop(at: Vector3, turn: float) -> void:
	_xf = Transform3D(Basis(Vector3.UP, turned(at, turn, true)), _lifted(at))
	var color: Color = PASTEL[_rng.randi() % PASTEL.size()]
	var model: String = ["2Story_Wide", "2Story_Wide_2Doors"][_rng.randi() % 2]
	var size := _building(model, 4.0 if model == "2Story_Wide" else 3.0, color)
	_foundation(size)
	var awning: Color = PAINT[_rng.randi() % PAINT.size()]
	_box("paint", Vector3(0, 3.6, size.y / 2.0), Vector3(size.x * 0.9, 0.2, 1.2), awning)
	var board := _label(SHOPS[_rng.randi() % SHOPS.size()], Vector3(0, 4.1, size.y / 2.0 + 0.65), 0.011)
	# The map shows the name on the sign; the door is where interiors are entered.
	shops.append({"at": bend(Vector2(at.x, at.z)), "name": board.text, "sign": board,
		"door": _xf * Vector3(0, 0, size.y / 2.0 + 1.3), "out": _xf.basis.z})
	_xf = Transform3D.IDENTITY


func _tower(at: Vector3) -> void:
	_xf = Transform3D(Basis(Vector3.UP, turned(at, _rng.randi() % 4 * PI / 2.0)), _lifted(at))
	var color: Color = [Color("c9c2b2"), Color("a9b4bc"), Color("c79a78"), Color("8f9a92")][_rng.randi() % 4]
	var size := _building(["4Story", "4Story_Center", "6Story_Stack", "6Story_Stack"][_rng.randi() % 4], _rng.randf_range(4.5, 6.0), color)
	_foundation(size)
	_xf = Transform3D.IDENTITY


func _build_park(center: Vector3) -> void:
	_floor("grass", center + Vector3(0, CURB + 0.01, 0), Vector2(BLOCK - 6, BLOCK - 6))
	_floor("dirt", center + Vector3(0, CURB + 0.02, 0), Vector2(14, 14))
	for x in [-18.0, -10.0, 10.0, 18.0]:
		for z in [-18.0, -10.0, 10.0, 18.0]:
			if _rng.randf() < 0.6:
				_tree(center + Vector3(x, CURB, z))
	for x in [-6.0, 6.0]:
		var bench := center + Vector3(x, CURB, -9.0)
		_xf = Transform3D(Basis(), bench)
		var seat := _model("kaykit/bench.gltf", Vector3.ZERO, 4.7, {}, "kaykit")
		_collide(Vector3(0, seat.y / 2.0, 0), seat)
		_xf = Transform3D.IDENTITY
	_xf = Transform3D(Basis(), center)
	_label("PRAÇA MARÉ", Vector3(0, 3.0, -21.5), 0.012)
	_xf = Transform3D.IDENTITY


## A KayKit street object standing on the ground at `at`.
func _prop(model: String, at: Vector3, turn: float, size: float, solid := false) -> void:
	_xf = Transform3D(Basis(Vector3.UP, turned(at, turn)), _lifted(at))
	var box := _model("kaykit/%s.gltf" % model, Vector3.ZERO, size, {}, "kaykit")
	if solid:
		_collide(Vector3(0, box.y / 2.0, 0), Vector3(minf(box.x, 1.6), box.y, minf(box.z, 1.6)))
	_xf = Transform3D.IDENTITY


func _build_gas_station(center: Vector3) -> void:
	_floor("asphalt", center + Vector3(0, CURB + 0.02, 0), Vector2(BLOCK - 6, BLOCK - 6))
	_box("stucco", center + Vector3(0, 5.2, 6), Vector3(20, 0.6, 11), Color("e8e4d8"))
	_box("paint", center + Vector3(0, 4.85, 6), Vector3(20.2, 0.25, 11.2), Color("d0641e"))
	for x in [-8.0, 8.0]:
		_box("paint", center + Vector3(x, 2.5, 6), Vector3(0.4, 5, 0.4), Color("d8d4c8"), true)
	for x in [-4.0, 4.0]:
		_box("paint", center + Vector3(x, CURB + 0.85, 6), Vector3(0.9, 1.7, 0.6), Color("d0641e"), true)
	_shop(center + Vector3(0, CURB, -13), 0.0)
	_xf = Transform3D(Basis(), center)
	_label("POSTO MARÉ", Vector3(0, 5.2, 11.6), 0.015)
	_xf = Transform3D.IDENTITY


func _build_billboard(center: Vector3) -> void:
	if _rng.randf() > 0.7:
		return
	_xf = Transform3D(Basis(), center)
	for x in [-3.0, 3.0]:
		_box("paint", Vector3(x, 3.0, 0), Vector3(0.25, 6, 0.25), Color("4a463e"), false)
	_box("stucco", Vector3(0, 7.4, 0), Vector3(10, 3.4, 0.3), PAINT[_rng.randi() % PAINT.size()])
	var text := BILLBOARDS[_rng.randi() % BILLBOARDS.size()]
	_label(text, Vector3(0, 7.4, 0.18), 0.014)
	_xf = Transform3D.IDENTITY


func _build_street_props(cell: Vector2i, center: Vector3) -> void:
	var edge := BLOCK / 2.0 - 0.6
	var wood := Color("5a4330")
	# Power poles and wires along the west sidewalk.
	for z in [-16.0, 16.0]:
		var pole := _lifted(center + Vector3(-edge, 0, z))
		_box("fence", pole + Vector3(0, 4.5, 0), Vector3(0.28, 9, 0.28), wood, true)
		_box("fence", pole + Vector3(0, 8.6, 0), Vector3(1.8, 0.14, 0.14), wood)
	for x in [-0.7, 0.7]:
		for n in 8:
			var z := -PITCH / 2.0 + n * PITCH / 8.0
			_beam("paint", _lifted(center + Vector3(-edge + x, 8.7, z)),
				_lifted(center + Vector3(-edge + x, 8.7, z + PITCH / 8.0)), 0.04, Color("17171a"))
	_prop("streetlight", center + Vector3(edge, 0, 8), -PI / 2.0, 6.0, true)
	# Street furniture and junk.
	_prop("trafficlight_A", center + Vector3(edge, CURB, edge), PI, 6.0, true)
	_prop("firehydrant", center + Vector3(-edge + 0.4, CURB, _rng.randf_range(-12, 12)), 0.0, 5.0)
	for i in _rng.randi_range(2, 5):
		var model: String = ["trash_A", "trash_B", "box_A", "box_B", "bench"][_rng.randi() % 5]
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		_prop(model, center + Vector3(_rng.randf_range(-18, 18), CURB, side * (edge - 2.2)), 0.0 if side < 0 else PI, 4.7)
	for i in _rng.randi_range(1, 3):
		_car(Vector3(center.x + _rng.randf_range(-18, 18), 0, center.z + BLOCK / 2.0 + 1.3), PI / 2.0)
	var downtown := cell.y > 3 and cell.y < 8
	# Tall palms along the north and south sidewalks, broad trees behind them.
	for x in [-18.0, -6.0, 7.0, 19.0]:
		for side in [-1.0, 1.0]:
			if _rng.randf() < 0.45:
				_palm(center + Vector3(x, CURB, side * (edge - 0.7)))
	if not downtown:
		for x in [-8.0, 8.0]:
			if _rng.randf() < 0.6:
				_tree(center + Vector3(x, CURB, _rng.randf_range(-3, 3)))
	for z in [-22.0, -8.0, 2.0, 22.0]:
		if _rng.randf() < 0.75:
			var at := center + Vector3(edge - 0.6, 0, z)
			if downtown:
				_palm(at)
			else:
				_plant(at)
	if _rng.randf() < 0.3:
		_prop("dumpster", center + Vector3(edge - 1.4, CURB, -12), -PI / 2.0, 4.0, true)
	if _rng.randf() < 0.45:
		_car(Vector3(center.x + BLOCK / 2.0 + 1.3, 0, center.z + _rng.randf_range(-18, 18)), 0.0)


## Police station facing the spawn, with patrol cars out front.
func _build_station(center: Vector3) -> void:
	var y := CURB
	_floor("asphalt", center + Vector3(-13, y + 0.02, 0), Vector2(20, 44))
	_xf = Transform3D(Basis(Vector3.UP, -PI / 2), center + Vector3(4, y, 0))
	var front: float = _building("2Story_Wide_2Doors", 3.2, Color("c3d0dc")).y / 2.0
	var blue := Color("1c3f8f")
	_box("paint", Vector3(0, 3.6, front + 1.2), Vector3(9, 0.35, 2.6), blue)
	for x in [-4.2, 4.2]:
		_box("stucco", Vector3(x, 1.75, front + 2.3), Vector3(0.35, 3.5, 0.35), Color("e8e4d8"), true)
	_box("paint", Vector3(0, 6.3, front + 0.08), Vector3(13, 1.3, 0.12), blue)
	_label("DELEGACIA COSTA VIVA", Vector3(0, 6.3, front + 0.16), 0.014)
	for x in [-7.2, 7.2]:
		_box("lamp", Vector3(x, 4.2, front + 0.2), Vector3(0.35, 0.5, 0.25), Color("4f8fff"))
	_xf = Transform3D.IDENTITY
	for z in [-14.0, 14.0]:
		_service_car(center + Vector3(-13, y, z), -PI / 2, "rally_sedan_quindim", blue, "POLÍCIA")
	for z in [-21.0, 21.0]:
		_palm(center + Vector3(-22, y, z))


func _build_hospital(center: Vector3) -> void:
	var y := CURB
	_floor("asphalt", center + Vector3(13, y + 0.02, 0), Vector2(20, 44))
	_xf = Transform3D(Basis(Vector3.UP, PI / 2), center + Vector3(-6, y, 0))
	var front: float = _building("4Story_Center", 4.0, Color("ece9e2")).y / 2.0
	var red := Color("a82a24")
	_box("paint", Vector3(0, 3.4, front + 1.0), Vector3(8, 0.3, 2.2), red)
	_box("paint", Vector3(0, 4.6, front + 0.08), Vector3(9.4, 1.1, 0.14), red)
	_label("HOSPITAL COSTA VIVA", Vector3(0, 4.6, front + 0.18), 0.011)
	_box("paint", Vector3(0, 17.5, front + 0.12), Vector3(2.8, 0.9, 0.15), red)
	_box("paint", Vector3(0, 17.5, front + 0.13), Vector3(0.9, 2.8, 0.16), red)
	for side in [-1.0, 1.0]:
		_xf = Transform3D(Basis(Vector3.UP, PI / 2), center + Vector3(-7, y, side * 10.0))
		_building("2Story_Wide", 2.6, Color("dfe3e6"))
	_xf = Transform3D.IDENTITY
	_service_car(center + Vector3(13, y, -14), PI / 2, "rally_suv_pamonha", red, "AMBULÂNCIA")
	for z in [-21.0, 8.0, 21.0]:
		_palm(center + Vector3(22, y, z))


func _service_car(at: Vector3, yaw: float, car: String, band: Color, text: String) -> void:
	var node := CarModel.service(car, band, text)
	node.position = at
	node.rotation.y = yaw
	_chunk.add_child(node)
	var size: Vector3 = node.get_meta("size")
	_add_collider(Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, size.y / 2.0, 0)), size)


static func in_garage(at: Vector3) -> bool:
	return absf(at.x - GARAGE_CENTER.x) < 20.0 and absf(at.z - GARAGE_CENTER.z) < 18.0


## Open-fronted workshop facing the avenue to the west, with room to drive in.
func _build_garage(center: Vector3) -> void:
	var y := CURB
	_floor("asphalt", center + Vector3(0, y + 0.02, 0), Vector2(BLOCK - 2, BLOCK - 2), Color(1.1, 1.1, 1.1))
	var wall := Color("c8b59a")
	_box("brick", center + Vector3(18, y + 3.5, 0), Vector3(0.6, 7, 34), Color.WHITE, true)
	for z in [-17.0, 17.0]:
		_box("stucco", center + Vector3(6, y + 3.5, z), Vector3(24, 7, 0.6), wall, true)
	_box("roof", center + Vector3(6, y + 7.3, 0), Vector3(25, 0.5, 35.5), Color("7a6a5c"))
	_box("paint", center + Vector3(-6, y + 6.6, 0), Vector3(0.5, 1.8, 35), Color("20242c"))
	for z in [-17.0, -6.0, 6.0, 17.0]:
		_box("paint", center + Vector3(-6, y + 3.0, z), Vector3(0.45, 6, 0.45), Color("ee8a2e"), true)
	_xf = Transform3D(Basis(Vector3.UP, -PI / 2), center + Vector3(-6.4, y, 0))
	_label("OFICINA COSTA TUNING", Vector3(0, 6.6, 0), 0.02)
	_xf = Transform3D.IDENTITY
	# Ceiling lamps.
	for z in [-11.0, 0.0, 11.0]:
		for x in [0.0, 10.0]:
			_box("paint", center + Vector3(x, y + 6.95, z), Vector3(4, 0.12, 0.5), Color(2.2, 2.1, 1.8))
	# Two lifts along the back wall, one holding a car.
	for z in [-11.0, 11.0]:
		var height := 1.9 if z < 0.0 else 0.25
		for dz in [-1.7, 1.7]:
			_box("paint", center + Vector3(13, y + 1.7, z + dz), Vector3(0.35, 3.4, 0.35), Color("c4302b"), true)
			_box("paint", center + Vector3(13, y + height, z + dz * 0.55), Vector3(3.6, 0.14, 0.5), Color("3b3d40"))
	_xf = Transform3D(Basis(Vector3.UP, -PI / 2), center + Vector3(13, y + 2.0, -11))
	_model(_car_file(CARS[1]), Vector3.ZERO, 1.0, {}, "car")
	_xf = Transform3D.IDENTITY
	# Paint booth in the corner, tool chests and tyres.
	for z in [-3.0, 3.0]:
		_box("paint", center + Vector3(15, y + 1.8, z), Vector3(5.5, 3.6, 0.15), Color("dfe6ea"), true)
	_box("paint", center + Vector3(15, y + 3.7, 0), Vector3(5.5, 0.12, 6.2), Color("dfe6ea"))
	for i in 5:
		_box("paint", center + Vector3(16.8, y + 0.5, -8.0 + i * 0.9) if i < 3 else center + Vector3(3 + i, y + 0.5, 16.0),
			Vector3(0.8, 1.0, 0.8), PAINT[i % PAINT.size()], true)
	for i in 4:
		for level in 3:
			_box("paint", center + Vector3(-2 + i * 1.1, y + 0.16 + level * 0.3, -16.0), Vector3(0.8, 0.26, 0.8), Color("15151a"))
	# Parking bays out front.
	for z in range(-18, 19, 6):
		_floor("paint", center + Vector3(-18, y + 0.04, z), Vector2(6, 0.14), Color("e8e4d4"))


func _build_court(center: Vector3) -> void:
	_floor("sidewalk", center + Vector3(0, CURB + 0.02, 0), Vector2(34, 22), Color("d8b48a"))
	var line := Color("e8e4d4")
	for z in [-10.0, 10.0]:
		_floor("paint", center + Vector3(0, CURB + 0.03, z), Vector2(32, 0.15), line)
	for x in [-16.0, 0.0, 16.0]:
		_floor("paint", center + Vector3(x, CURB + 0.03, 0), Vector2(0.15, 20), line)
	for side in [-1.0, 1.0]:
		var pole: Vector3 = center + Vector3(17.0 * side, CURB, 0)
		_box("paint", pole + Vector3(0, 1.6, 0), Vector3(0.18, 3.2, 0.18), Color("3b3d40"), true)
		_box("stucco", pole + Vector3(-0.5 * side, 3.3, 0), Vector3(0.12, 1.1, 1.8), Color.WHITE)
		_box("paint", pole + Vector3(-0.9 * side, 3.0, 0), Vector3(0.7, 0.06, 0.5), Color("d0641e"))
	for x in range(-18, 19, 6):
		_palm(center + Vector3(x, CURB, -19))
		_panel("fence", center + Vector3(x, 1.2, 19), Vector2(6, 2.4), Color.WHITE)


func _build_overpass() -> void:
	var concrete := Color("b9b2a2")
	for n in BLOCKS:
		var z := -HALF + PITCH * (n + 0.5)
		_begin_chunk(Vector3(OVERPASS_X, 0, z))
		var top := OVERPASS_Y + 0.5
		if n == 0:
			_road(Vector3(OVERPASS_X, 0.05, z - PITCH / 2.0), Vector3(OVERPASS_X, top, z + PITCH / 2.0), 10.0)
		elif n == BLOCKS - 1:
			_road(Vector3(OVERPASS_X, top, z - PITCH / 2.0), Vector3(OVERPASS_X, 0.05, z + PITCH / 2.0), 10.0)
		else:
			_road(Vector3(OVERPASS_X, top, z - PITCH / 2.0), Vector3(OVERPASS_X, top, z + PITCH / 2.0), 10.0)
			for x in [-6.2, 6.2]:
				_box("stucco", Vector3(OVERPASS_X + x, OVERPASS_Y / 2.0, z), Vector3(1.0, OVERPASS_Y, 1.6), concrete, true)
			_box("stucco", Vector3(OVERPASS_X, OVERPASS_Y - 0.6, z), Vector3(13.4, 0.6, 1.8), concrete.darkened(0.1))
		_end_chunk()


## Curved elevated highway across the north side, with a ramp at each end.
func _build_highway() -> void:
	var height := func(x: float) -> float:
		return 0.05 + 12.0 * clampf((HALF - absf(x)) / 110.0, 0.0, 1.0)
	_begin_chunk(Vector3.ZERO, false)
	var step := 16.0
	for n in int(HALF * 2.0 / step):
		var x := -HALF + n * step
		var next := x + step
		_road(Vector3(x, height.call(x), highway_z(x)), Vector3(next, height.call(next), highway_z(next)), 11.0)
		var y: float = height.call(x)
		if n % 2 == 0 and y > 4.0:
			_box("stucco", Vector3(x, (y - 0.6) / 2.0, highway_z(x)), Vector3(1.4, y - 0.6, 1.4), Color("aea796"), true)
	_end_chunk()


## Asphalt slab between two points, with side walls and guard rails.
func _road(from: Vector3, to: Vector3, width: float) -> void:
	var along := to - from
	var side := along.cross(Vector3.UP).normalized() * width / 2.0
	var down := Vector3(0, -0.6, 0)
	var concrete := Color("b0a997")
	var length := along.length()
	_quad("asphalt", [from - side, to - side, to + side, from + side], Rect2(0, 0, width / 4.0, length / 4.0), Color.WHITE, true)
	_quad("stucco", [to - side + down, to - side, from - side, from - side + down], Rect2(0, 0, length / 4.0, 0.3), concrete, true)
	_quad("stucco", [from + side + down, from + side, to + side, to + side + down], Rect2(0, 0, length / 4.0, 0.3), concrete, true)
	_quad("stucco", [from + side + down, to + side + down, to - side + down, from - side + down], Rect2(0, 0, 1, 1), concrete.darkened(0.35), true)
	_beam("paint", (from + to) / 2.0 - along * 0.2 + Vector3(0, 0.02, 0), (from + to) / 2.0 + along * 0.2 + Vector3(0, 0.02, 0), 0.14, Color("d9a62a"))
	var basis := Basis.looking_at(along.normalized())
	var middle := (from + to) / 2.0
	_add_collider(Transform3D(basis, middle - basis.y * 0.3), Vector3(width, 0.6, length + 0.3))
	for sign_x in [-1.0, 1.0]:
		var edge: Vector3 = side * sign_x
		_beam("stucco", from + edge + Vector3(0, 0.8, 0), to + edge + Vector3(0, 0.8, 0), 0.25, concrete)
		_add_collider(Transform3D(basis, middle + edge + basis.y * 0.45), Vector3(0.25, 0.9, length))


## A green hill in the middle of the streets, with a spiral road, houses and a landmark.
func _build_city_hill(index: int) -> void:
	var center := CITY_HILLS[index]
	_begin_chunk(center, false)
	var rings := 16
	var parts := 48
	var faces := PackedVector3Array()
	var point := func(ring: int, part: int) -> Vector3:
		var distance := HILL_RADIUS * ring / rings
		var angle := TAU * (part % parts) / parts
		return center + Vector3(cos(angle) * distance, city_hill_height(distance) + 0.03, sin(angle) * distance)
	for ring in rings:
		for part in parts:
			var corners := [point.call(ring + 1, part + 1), point.call(ring, part + 1), point.call(ring, part), point.call(ring + 1, part)]
			var tint := Color(0.74, 0.76, 0.62).lerp(Color(0.92, 0.78, 0.6), float(rings - ring) / rings * 0.6)
			var uv := Rect2(Vector2(part * 1.5, ring * 1.0), Vector2(1.5, 1.0))
			_quad("grass", corners, uv, tint, true)
			for i in [0, 1, 2, 0, 2, 3]:
				faces.append(corners[i])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	var collider := CollisionShape3D.new()
	collider.shape = shape
	_solids.add_child(collider)

	# Spiral road to the top.
	var path: Array[Vector3] = []
	for n in 121:
		var t := n / 120.0
		var distance := lerpf(HILL_RADIUS, 13.0, t)
		var angle := index * PI + t * TAU * 1.4
		path.append(center + Vector3(cos(angle) * distance, city_hill_height(distance) + 0.3, sin(angle) * distance))
	for n in path.size() - 1:
		var side_a := (path[n + 1] - path[n]).cross(Vector3.UP).normalized() * 3.2
		var after := path[mini(n + 2, path.size() - 1)]
		var side_b := side_a if after == path[n + 1] else (after - path[n + 1]).cross(Vector3.UP).normalized() * 3.2
		_quad("asphalt", [path[n] - side_a, path[n + 1] - side_b, path[n + 1] + side_b, path[n] + side_a], Rect2(0, 0, 1.6, 1.2), Color.WHITE, true)

	var placed: Array[Vector3] = []
	for attempt in 500:
		if placed.size() >= 18:
			break
		var angle := _rng.randf_range(0, TAU)
		var distance := _rng.randf_range(24.0, 84.0)
		var at := center + Vector3(cos(angle) * distance, city_hill_height(distance), sin(angle) * distance)
		var near := func(q: Vector3) -> bool: return Vector2(q.x - at.x, q.z - at.z).length() < 11.0
		if path.any(near) or placed.any(near):
			continue
		placed.append(at)
		_box("brick", at + Vector3(0, -2.5, 0), Vector3(10, 5.4, 9), Color.WHITE, true)
		_xf = Transform3D(Basis(Vector3.UP, atan2(cos(angle), sin(angle)) + _rng.randf_range(-0.4, 0.4)), at + Vector3(0, 0.2, 0))
		_house(true)
		_xf = Transform3D.IDENTITY
	for i in 45:
		var angle := _rng.randf_range(0, TAU)
		var distance := _rng.randf_range(20.0, 90.0)
		var at := center + Vector3(cos(angle) * distance, city_hill_height(distance), sin(angle) * distance)
		var near := func(q: Vector3) -> bool: return Vector2(q.x - at.x, q.z - at.z).length() < 7.0
		if not path.any(near) and not placed.any(near):
			_plant(at)
	# The corners outside the round hill.
	for x in [-76.0, 76.0]:
		for z in [-76.0, 76.0]:
			var at: Vector3 = center + Vector3(x, 0, z)
			_floor("dirt", at + Vector3(0, 0.02, 0), Vector2(30, 30))
			_xf = Transform3D(Basis(Vector3.UP, _rng.randf_range(0, TAU)), at)
			_house(true)
			_xf = Transform3D.IDENTITY
			_plant(at + Vector3(10, 0, 9))

	var top := center + Vector3(0, HILL_TOP, 0)
	if index == 0:
		_lighthouse(top)
	else:
		_water_tower(top)
	_end_chunk()


func _lighthouse(at: Vector3) -> void:
	for n in 7:
		var colour := Color("c4483a") if n % 2 == 0 else Color("ece6d8")
		_box("stucco", at + Vector3(0, 2.0 + n * 4.0, 0), Vector3(6.0 - n * 0.45, 4.0, 6.0 - n * 0.45), colour, true)
	_box("lamp", at + Vector3(0, 29.5, 0), Vector3(2.6, 2.6, 2.6), Color("ffe6a8"))
	_box("paint", at + Vector3(0, 31.4, 0), Vector3(3.8, 0.9, 3.8), Color("37434a"))
	_xf = Transform3D(Basis(), at)
	_label("FAROL DO CRUZEIRO", Vector3(0, 3.0, 3.2), 0.012)
	_xf = Transform3D.IDENTITY


func _water_tower(at: Vector3) -> void:
	for x in [-3.0, 3.0]:
		for z in [-3.0, 3.0]:
			_beam("paint", at + Vector3(x * 1.3, 0, z * 1.3), at + Vector3(x, 14, z), 0.45, Color("7a7468"))
	for turn in [0.0, PI / 4]:
		_xf = Transform3D(Basis(Vector3.UP, turn), at)
		_box("stucco", Vector3(0, 17.5, 0), Vector3(8, 7, 8), Color("d8b070"))
		_hip(21.0, Vector2(8.6, 8.6), 2.6, Color("8f5442"))
		_xf = Transform3D.IDENTITY
	_xf = Transform3D(Basis(), at)
	_label("COLINA DA CAIXA", Vector3(0, 17.5, 6.0), 0.016)
	_xf = Transform3D.IDENTITY


func _build_stadium() -> void:
	_begin_chunk(STADIUM, false)
	_floor("sidewalk", STADIUM + Vector3(0, 0.03, 0), Vector2(128, 128))
	_disc("grass", STADIUM + Vector3(0, 0.06, 0), Vector2(32, 24), Color(0.7, 0.85, 0.6))
	for n in 28:
		# Two gates stay open.
		if n % 14 == 0:
			continue
		var angle := n * TAU / 28.0
		var out := Vector3(cos(angle) * 46.0, 0, sin(angle) * 36.0)
		var normal := Vector3(cos(angle) / 46.0, 0, sin(angle) / 36.0).normalized()
		_xf = Transform3D(Basis(Vector3.UP, atan2(normal.x, normal.z)), STADIUM + out)
		var length := 10.6
		_box("stucco", Vector3(0, 7, 2), Vector3(length, 14, 1.5), Color("d6cdb8"), true)
		for step in 4:
			_box("paint", Vector3(0, 2.0 + step * 3.0, -step * -1.6 - 4.0), Vector3(length - 1.0 - (3 - step), 0.8, 1.6), PAINT[(n / 4) % PAINT.size()].lightened(0.2))
		_box("paint", Vector3(0, 14.4, 0), Vector3(length, 0.5, 5), Color("7c7f84"))
		_xf = Transform3D.IDENTITY
	_xf = Transform3D(Basis(), STADIUM)
	_label("ARENA MARÉ", Vector3(0, 11.0, 39.0), 0.04)
	_xf = Transform3D.IDENTITY
	_end_chunk()


## Landmark towers, always drawn so the skyline shows from the beach and the hills.
func _build_skyline() -> void:
	_begin_chunk(Vector3.ZERO, false)
	# Torre do Farol: twisting square tiers with a glowing lantern on top.
	var at := _lifted(Vector3(-32, CURB, -32))
	_xf = Transform3D(Basis(), at)
	_foundation(Vector2(22, 22))
	var y := 0.0
	var turn := 0.0
	for tier in [[22.0, 38.4], [20.0, 25.6], [17.0, 22.4], [14.0, 19.2], [11.0, 9.6]]:
		_xf = Transform3D(Basis(Vector3.UP, turn), at + Vector3(0, y, 0))
		var width: float = tier[0]
		for side in [0.0, PI / 2, PI, -PI / 2]:
			_wall("wall_office", side, width / 2.0, width, 0.0, tier[1], Color("d9b49a"), 4.0)
		_floor("roof", Vector3(0, tier[1], 0), Vector2(width, width))
		_box("stucco", Vector3(0, tier[1], 0), Vector3(width + 0.8, 0.7, width + 0.8), Color("3f7a66"))
		y += tier[1]
		turn += PI / 10.0
	_xf = Transform3D.IDENTITY
	_box("lamp", at + Vector3(0, y + 2.5, 0), Vector3(5, 4, 5), Color("ffe2a0"))
	_box("paint", at + Vector3(0, y + 5.0, 0), Vector3(7, 1, 7), Color("3f7a66"))
	_collide_world(at + Vector3(0, 35, 0), Vector3(22, 70, 22))
	for data in [[Vector3(32, CURB, -32), 92.0, Color("8fb4c4")], [Vector3(32, CURB, 32), 78.0, Color("b8c4c8")],
			[Vector3(-32, CURB, 32), 64.0, Color("d2b898")]]:
		_xf = Transform3D(Basis(), _lifted(data[0]))
		_foundation(Vector2(18, 18))
		var height: float = data[1]
		for side in [0.0, PI / 2, PI, -PI / 2]:
			_wall("wall_office", side, 9.0, 18.0, 0.0, height, data[2], 4.0)
			_wall("wall_office", side, 6.0, 12.0, height, 9.6, data[2], 4.0)
		_floor("roof", Vector3(0, height, 0), Vector2(18, 18))
		_floor("roof", Vector3(0, height + 9.6, 0), Vector2(12, 12))
		_collide(Vector3(0, height / 2.0, 0), Vector3(18, height, 18))
	_xf = Transform3D.IDENTITY
	_end_chunk()


# --- Props ------------------------------------------------------------------

# Trees by Gravy Assets (CC0), modelled in meters.
func _palm(base: Vector3) -> void:
	_nature("palm", base, _rng.randf_range(1.0, 1.35))


func _tree(base: Vector3) -> void:
	var pick := _rng.randf()
	var model := "oak" if pick < 0.6 else ("oak_large" if pick < 0.9 else "cherry_blossom")
	_nature(model, base, _rng.randf_range(0.9, 1.25))


func _nature(model: String, base: Vector3, size: float) -> void:
	var previous := _xf
	_xf = Transform3D(Basis(Vector3.UP, _rng.randf_range(0, TAU)), _lifted(base))
	_model("psx/psx_%s.glb" % model, Vector3.ZERO, size, {}, "tree")
	_collide(Vector3(0, 1.5, 0), Vector3(0.4, 3, 0.4))
	_xf = previous


func _pine(base: Vector3) -> void:
	_nature(["pine", "spruce", "poplar"][_rng.randi() % 3], base, _rng.randf_range(0.9, 1.3))


## A random street or yard tree.
func _plant(at: Vector3) -> void:
	var pick := _rng.randf()
	if pick < 0.45:
		_palm(at)
	elif pick < 0.85:
		_tree(at)
	else:
		_pine(at)


func _car(at: Vector3, turn: float) -> void:
	var previous := _xf
	# Tilt with the street.
	var grid := Basis(Vector3.UP, turn)
	var heading := Basis(Vector3.UP, turned(at, turn))
	var front := at + grid.z * 1.5
	var back := at - grid.z * 1.5
	var pitch := atan2(relief(front.x, front.z) - relief(back.x, back.z), 3.0)
	_xf = Transform3D(heading * Basis(Vector3.RIGHT, -pitch), _lifted(at))
	var car: String = CARS[_rng.randi() % CARS.size()]
	var size := _model(_car_file(car), Vector3.ZERO, 1.0, {}, "car")
	_collide(Vector3(0, size.y / 2.0, 0), size)
	var id := _car_file(car) + "car"
	parked.append({"car": car, "id": id, "chunk": _chunk, "index": _instances[id].size() - 1,
		"at": _xf, "solid": _solids.get_child(-1)})
	_xf = previous


static func _car_file(car: String) -> String:
	return "rally/%s.glb" % car


## The merged mesh of one car model, shared with the traffic.
func car_mesh(car: String) -> ArrayMesh:
	var id := _car_file(car) + "car"
	if not _shared.has(id):
		_share(id, _load_model(_car_file(car)), 1.0, "car")
	return _shared[id].mesh


## The same car split for close range: {body, axles: [{mesh, at}]}, so the wheels can turn.
func car_split(car: String) -> Dictionary:
	var file := _car_file(car)
	var model := _load_model(file)
	if model.has("split"):
		return model.split
	var groups: Array[Array] = [[], [], []] # Body, front wheels, rear wheels.
	var middle: float = model.box.get_center().z
	for part: Dictionary in model.parts:
		var group := 0
		if part.name == "Wheel":
			var z := 0.0
			for point: Vector3 in part.vertices:
				z += point.z
			group = 1 if z / part.vertices.size() > middle else 2
		groups[group].append(part)
	var split := {"body": null, "axles": []}
	for group in 3:
		var parts: Array = groups[group]
		if parts.is_empty():
			continue
		var at := Vector3.ZERO
		if group > 0:
			# Both wheels of an axle turn around the same line, so one mesh serves the pair.
			var box := AABB(parts[0].vertices[0], Vector3.ZERO)
			for part: Dictionary in parts:
				for point: Vector3 in part.vertices:
					box = box.expand(point)
			at = box.get_center()
			parts = parts.map(func(p):
				var moved: Dictionary = p.duplicate()
				moved.vertices = Transform3D(Basis(), -at) * (p.vertices as PackedVector3Array)
				return moved)
		var id := "%ssplit%d" % [file, group]
		_share(id, {"parts": parts, "box": model.box}, 1.0, "car")
		if group == 0:
			split.body = _shared[id].mesh
		else:
			split.axles.append({"mesh": _shared[id].mesh, "at": at})
	model.split = split
	return split


# --- Ground, beach, hills ---------------------------------------------------

func _build_ground() -> void:
	var size := HALF * 2.0 + ROAD
	_begin_chunk(Vector3.ZERO, false)
	_drape("asphalt", Rect2(-size / 2.0, -size / 2.0, size, size), 0.0, Color.WHITE, true)
	_floor("dirt", Vector3(0, -0.05, 0), Vector2(size + 700, size))
	_end_chunk()
	_collide_world(Vector3(0, -0.5, 0), Vector3(size, 1, size))


func _build_road_paint() -> void:
	_begin_chunk(Vector3.ZERO, false)
	var yellow := Color("d9a62a")
	var white := Color("c8c6bc")
	for k in BLOCKS + 1:
		var road := -HALF + k * PITCH
		for b in BLOCKS:
			var mid := -HALF + PITCH * (b + 0.5)
			for s in range(-20, 21, 5):
				for gap in [-0.18, 0.18]:
					_floor("paint", Vector3(road + gap, 0.012, mid + s), Vector2(0.12, 5.0), yellow)
					_floor("paint", Vector3(mid + s, 0.012, road + gap), Vector2(5.0, 0.12), yellow)
			for end in [-BLOCK / 2.0 + 1.5, BLOCK / 2.0 - 1.5]:
				for s in range(-5, 6, 2):
					_floor("paint", Vector3(road + s, 0.014, mid + end), Vector2(0.7, 2.4), white)
					_floor("paint", Vector3(mid + end, 0.014, road + s), Vector2(2.4, 0.7), white)
	_end_chunk()


func _build_beach() -> void:
	var shore := HALF + ROAD / 2.0
	_begin_chunk(Vector3.ZERO, false)
	var full := (EDGE + SIDE) * 2.0
	_box("sidewalk", Vector3(0, CURB / 2, shore + 4), Vector3(full, CURB, 8), Color.WHITE, true)
	_floor("sand", Vector3(0, 0.0, shore + 24), Vector2(full, 32))
	_collide_world(Vector3(0, -0.5, shore + 20), Vector3(full, 1, 40))
	_seabed(shore, full)
	_end_chunk()
	_sea(Vector3(0, -0.02, shore + 244.0), Vector2(HALF * 2 + 700, 400), shore + 44.0)
	for x in range(-int(HALF) + 16, int(HALF), 32):
		_begin_chunk(Vector3(x, 0, shore + 20))
		_palm(Vector3(x, CURB, shore + 6))
		var cloth: Color = PAINT[_rng.randi() % PAINT.size()].lightened(0.25)
		var at := Vector3(x + _rng.randf_range(4, 22), 0, shore + _rng.randf_range(16, 32))
		_box("paint", at + Vector3(0, 1.05, 0), Vector3(0.08, 2.1, 0.08), Color.WHITE)
		_box("paint", at + Vector3(0, 2.15, 0), Vector3(2.4, 0.12, 2.4), cloth)
		_floor("paint", at + Vector3(1.6, 0.03, 0), Vector2(0.9, 1.9), cloth.lightened(0.3))
		_end_chunk()


## The bottom slopes from the sand to swimming depth; a line of buoys marks how far one may go.
func _seabed(shore: float, width: float) -> void:
	var half := width / 2.0
	for band in [[shore + 40.0, 0.0, shore + 60.0, -3.0], [shore + 60.0, -3.0, shore + 142.0, -3.0]]:
		var a := Vector3(-half, band[1], band[0])
		var b := Vector3(half, band[1], band[0])
		var c := Vector3(half, band[3], band[2])
		var d := Vector3(-half, band[3], band[2])
		_quad("sand", [d, a, b, c], Rect2(0, 0, width / 6.0, 3), Color(0.55, 0.6, 0.55))
		_ground_faces.append_array(PackedVector3Array([a, b, c, a, c, d]))
	for x in range(-int(half), int(half), 14):
		_box("paint", Vector3(x, 0.15, shore + 136.0), Vector3(0.7, 0.7, 0.7), Color("e0452a"))


## Height of the terrain mesh (flat triangles between grid points).
func _ground(x: float, z: float) -> float:
	var u := (x + HALF) / HILL_STEP
	var v := (-HALF - ROAD / 2.0 - z) / HILL_STEP
	var x0 := -HALF + floorf(u) * HILL_STEP
	var z0 := -HALF - ROAD / 2.0 - floorf(v) * HILL_STEP
	var fu := u - floorf(u)
	var fv := v - floorf(v)
	var a := hill_height(x0, z0)
	var right := hill_height(x0 + HILL_STEP, z0)
	var far := hill_height(x0, z0 - HILL_STEP)
	if fu + fv <= 1.0:
		return a + (right - a) * fu + (far - a) * fv
	var corner := hill_height(x0 + HILL_STEP, z0 - HILL_STEP)
	return corner + (far - corner) * (1.0 - fu) + (right - corner) * (1.0 - fv)


static func _hill_road(z: float) -> float:
	return 90.0 * sin((-HALF - z) * 0.02)


func _build_hills() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start := -HALF - ROAD / 2.0
	var columns := int(HALF * 2.0 / HILL_STEP) + 1
	var rows := int((HILL_END + start) / HILL_STEP) + 1
	for row in rows + 1:
		var z := start - row * HILL_STEP
		for column in columns + 1:
			var x := -HALF + column * HILL_STEP
			var height := hill_height(x, z)
			surface.set_color(Color(0.72, 0.74, 0.66).lerp(Color(1.0, 0.76, 0.54), clampf(height / 45.0, 0.0, 1.0)))
			surface.set_uv(Vector2(x, z) / 8.0)
			surface.add_vertex(Vector3(x, height, z))
	for row in rows:
		for column in columns:
			var a := row * (columns + 1) + column
			var b := a + columns + 1
			for index in [a, b, a + 1, a + 1, b, b + 1]:
				surface.add_index(index)
	surface.generate_normals()
	surface.set_material(_material("grass"))
	var mesh := surface.commit()
	var terrain := MeshInstance3D.new()
	terrain.mesh = mesh
	add_child(terrain)
	var collider := CollisionShape3D.new()
	collider.shape = mesh.create_trimesh_shape()
	_solids.add_child(collider)

	# Winding dirt-and-asphalt road up to the lookout.
	_begin_chunk(Vector3.ZERO, false)
	var z := start
	while z > -HILL_END + 20.0:
		var next := z - 3.0
		var points := []
		for p in [[-5.0, z], [-5.0, next], [5.0, next], [5.0, z]]:
			var x: float = _hill_road(p[1]) + p[0]
			points.append(Vector3(x, _ground(x, p[1]) + 0.12, p[1]))
		_quad("asphalt", points, Rect2(0, 0, 2.5, 0.75), Color.WHITE)
		z = next
	_end_chunk()

	for i in 70:
		var at := Vector3(_rng.randf_range(-HALF + 20, HALF - 20), 0, _rng.randf_range(-HILL_END + 20, -HALF - 60))
		var clear := absf(at.x - _hill_road(at.z)) > 18.0 and Vector2(at.x, at.z + HALF + 110.0).length() > 28.0
		if not clear:
			continue
		at.y = _ground(at.x, at.z)
		_begin_chunk(at)
		if i % 3 == 0:
			_tree(at)
		else:
			# A tall base keeps houses from floating on the slope.
			_box("brick", at + Vector3(0, -2.0, 0), Vector3(10, 4.4, 8), Color.WHITE, true)
			_xf = Transform3D(Basis(), at + Vector3(0, 0.2, 0))
			_house(true)
			_xf = Transform3D.IDENTITY
		_end_chunk()
	_begin_chunk(Vector3(20, 0, -HALF - 150))
	_xf = Transform3D(Basis(), Vector3(16, _ground(16, -HALF - 120), -HALF - 120))
	_label("MIRANTE DA LADEIRA", Vector3(0, 4.0, 0), 0.02)
	_xf = Transform3D.IDENTITY
	_end_chunk()


## Flat ground with collision for the areas outside the street grid.
func _land(key: String, center: Vector3, size: Vector2, color := Color.WHITE) -> void:
	_floor(key, center, size, color)
	_collide_world(center + Vector3(0, -0.5, 0), Vector3(size.x, 1, size.y))


func _build_west_park() -> void:
	var x := -EDGE - SIDE / 2.0
	_begin_chunk(Vector3.ZERO, false)
	_land("grass", Vector3(x, 0, 0), Vector2(SIDE, EDGE * 2.0), Color(0.72, 0.74, 0.66))
	_floor("dirt", Vector3(-EDGE - 12, 0.02, 0), Vector2(5, EDGE * 2.0))
	# Lake with a sandy rim; walls keep the player out of the water.
	var lake := Vector3(-EDGE - 150, 0, 40)
	_disc("sand", lake + Vector3(0, 0.02, 0), Vector2(70, 52), Color.WHITE)
	_disc("paint", lake + Vector3(0, 0.05, 0), Vector2(62, 45), Color("2a5866"))
	for n in 40:
		var from := Vector3(cos(n * TAU / 40.0) * 62.0, 1, sin(n * TAU / 40.0) * 45.0)
		var to := Vector3(cos((n + 1) * TAU / 40.0) * 62.0, 1, sin((n + 1) * TAU / 40.0) * 45.0)
		var middle := (from + to) / 2.0
		# The two ends of the footbridge stay open.
		if absf(middle.z) < 5.0:
			continue
		var along := to - from
		_add_collider(Transform3D(Basis(Vector3.UP, atan2(-along.z, along.x)), lake + middle), Vector3(along.length() + 0.4, 2, 0.6))
	_box("sidewalk", lake + Vector3(0, 0.15, 0), Vector3(126, 0.2, 8), Color("d8ccb0"), true)
	for side in [-4.0, 4.0]:
		_box("stucco", lake + Vector3(0, 0.75, side), Vector3(124, 1.0, 0.35), Color("e0d6bc"), true)
	_xf = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-EDGE - 30, 0, 40))
	_label("PARQUE DAS ARAUCÁRIAS", Vector3(0, 3.0, 0), 0.02)
	_xf = Transform3D.IDENTITY
	_end_chunk()
	for i in 520:
		var at := Vector3(_rng.randf_range(-EDGE - SIDE + 6, -EDGE - 20), 0, _rng.randf_range(-EDGE + 6, EDGE - 6))
		if absf(at.z + 40.0) < 8.0 or (absf(at.x - lake.x) < 68.0 and absf(at.z - lake.z) < 52.0):
			continue
		_begin_chunk(at)
		if i % 3 == 0:
			_tree(at)
		elif i % 11 == 0:
			_tree(at)
		else:
			_pine(at)
		_end_chunk()


func _build_airport() -> void:
	var x := EDGE + SIDE / 2.0
	var mid := -EDGE / 2.0
	_begin_chunk(Vector3.ZERO, false)
	_land("grass", Vector3(x, 0, mid), Vector2(SIDE, EDGE), Color(0.72, 0.74, 0.66))
	_floor("asphalt", Vector3(EDGE + 150, 0.01, mid), Vector2(200, EDGE - 40), Color(1.15, 1.12, 1.05))
	var runway := EDGE + 200.0
	_floor("asphalt", Vector3(runway, 0.02, mid), Vector2(46, EDGE - 30), Color(0.6, 0.6, 0.62))
	for n in range(-9, 10):
		_floor("paint", Vector3(runway, 0.04, mid + n * 18.0), Vector2(0.9, 9), Color("dcdad0"))
	# Control tower and hangars.
	var tower := Vector3(EDGE + 40, 0, mid - 60)
	_box("stucco", tower + Vector3(0, 13, 0), Vector3(6, 26, 6), Color("c9b89c"), true)
	_box("wall_office", tower + Vector3(0, 28, 0), Vector3(10, 4, 10), Color.WHITE)
	_box("paint", tower + Vector3(0, 30.4, 0), Vector3(11, 0.8, 11), Color("5a5048"))
	for n in 3:
		var at := Vector3(EDGE + 60, 0, mid + n * 50.0)
		_box("stucco", at + Vector3(0, 5, 0), Vector3(36, 10, 34), Color("d2cab6"), true)
		_box("roof", at + Vector3(0, 10.4, 0), Vector3(37, 0.8, 35), Color("8a8478"))
		_box("paint", at + Vector3(18.1, 3.5, 0), Vector3(0.1, 7, 22), Color("4a4e54"))
	for at in [Vector3(EDGE + 130, 0, mid - 40), Vector3(EDGE + 135, 0, mid + 45)]:
		_plane(at)
	_xf = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(EDGE + 6, 0, mid + 20))
	_label("AEROPORTO DE COASTLINE", Vector3(0, 4.0, 0), 0.022)
	_xf = Transform3D.IDENTITY
	_build_terminal()
	_end_chunk()


func _build_terminal() -> void:
	var c := TERMINAL
	var wall := Color("d9d2c2")
	var trim := Color("2f6f73")
	_floor("sidewalk", c + Vector3(0, 0.05, 0), Vector2(60, 36), Color(1.25, 1.22, 1.18))
	for z in [-18.0, 18.0]:
		_box("stucco", c + Vector3(0, 3.5, z), Vector3(60, 7, 0.5), wall, true)
	# West and east walls, each with a wide door in the middle.
	for x in [-30.0, 30.0]:
		for z in [-11.5, 11.5]:
			_box("wall_office", c + Vector3(x, 3.5, z), Vector3(0.5, 7, 13), Color.WHITE, true)
		_box("paint", c + Vector3(x, 5.6, 0), Vector3(0.6, 2.8, 10), trim)
	_box("roof", c + Vector3(0, 7.3, 0), Vector3(62, 0.5, 38), Color("9a958a"))
	for x in [-20.0, -7.0, 7.0, 20.0]:
		for z in [-9.0, 9.0]:
			_box("paint", c + Vector3(x, 6.95, z), Vector3(5, 0.12, 0.7), Color(2.3, 2.3, 2.1))
	# Check-in counters, waiting seats, plants and the flight boards.
	for x in [-16.0, -9.0, -2.0]:
		_box("paint", c + Vector3(x, 0.6, -15.5), Vector3(4, 1.2, 1.2), trim, true)
	for x in [-14.0, -9.0, 9.0, 14.0]:
		for n in 5:
			var at := c + Vector3(x, 0, 6.0 + n * 1.1)
			_box("paint", at + Vector3(0, 0.45, 0), Vector3(0.9, 0.14, 0.8), Color("30343c"))
			_box("paint", at + Vector3(signf(x) * 0.45, 0.85, 0), Vector3(0.12, 0.8, 0.8), Color("30343c"))
		_collide_world(c + Vector3(x, 0.45, 8.2), Vector3(1.0, 0.9, 5.4))
	for at in [Vector3(-26, 0, -15), Vector3(-26, 0, 15), Vector3(26, 0, 15), Vector3(26, 0, -15)]:
		_box("brick", c + at + Vector3(0, 0.4, 0), Vector3(1, 0.8, 1), Color.WHITE, true)
		_nature("palm", c + at + Vector3(0, 0.8, 0), 0.5)
	for side in [-1.0, 1.0]:
		_box("paint", c + Vector3(8 * side, 4.3, -17.6), Vector3(11, 3.2, 0.15), Color("0d1420"))
		_xf = Transform3D(Basis(), c + Vector3(8 * side, 0, -17.45))
		var rows := ["CHEGADAS        PORTÃO", "PORTO NOVO   18:40   2", "SERRA AZUL   19:05   1", "ILHA GRANDE  19:30   3"] if side < 0 \
			else ["PARTIDAS        PORTÃO", "BAÍA CLARA   20:10   1", "PORTO NOVO   21:00   2", "VALE VERDE   21:45   3"]
		for i in rows.size():
			_label(rows[i], Vector3(0, 5.4 - i * 0.65, 0), 0.0065)
		_xf = Transform3D.IDENTITY
	_xf = Transform3D(Basis(Vector3.UP, -PI / 2), c + Vector3(29.6, 0, 0))
	_label("PORTÃO 2 - DESEMBARQUE", Vector3(0, 4.9, 0), 0.012)
	_xf = Transform3D(Basis(Vector3.UP, PI / 2), c + Vector3(-29.6, 0, 0))
	_label("SAÍDA - TÁXI E ESTACIONAMENTO", Vector3(0, 4.9, 0), 0.01)
	_xf = Transform3D(Basis(Vector3.UP, -PI / 2), c + Vector3(-30.4, 0, 0))
	_label("TERMINAL COASTLINE", Vector3(0, 5.8, 0), 0.016)
	_xf = Transform3D.IDENTITY
	# Cars to leave the airport with.
	for z in [-9.0, -3.0, 9.0]:
		_car(c + Vector3(-42, 0, z), PI / 2.0)


func _plane(at: Vector3) -> void:
	var white := Color("e4e2da")
	_box("paint", at + Vector3(0, 3, 0), Vector3(3.2, 3.2, 24), white, true)
	_box("paint", at + Vector3(0, 3.4, 12.6), Vector3(2.0, 2.0, 2.0), Color("33414e"))
	_box("paint", at + Vector3(0, 2.4, 0), Vector3(26, 0.35, 4), white)
	_box("paint", at + Vector3(0, 3.6, -11), Vector3(9, 0.25, 2.2), white)
	_box("paint", at + Vector3(0, 6.2, -11), Vector3(0.3, 4, 2.6), Color("2f7a5a"))
	for x in [-6.0, 6.0]:
		_box("paint", at + Vector3(x, 1.7, 1), Vector3(1.5, 1.5, 3), Color("8a8e92"))
	for x in [-1.8, 1.8, 0.0]:
		var z := 9.0 if x == 0.0 else -1.0
		_box("paint", at + Vector3(x, 0.8, z), Vector3(0.5, 1.6, 0.9), Color("202124"))


func _build_harbor() -> void:
	var x := EDGE + SIDE / 2.0
	_begin_chunk(Vector3.ZERO, false)
	_land("asphalt", Vector3(x, 0, EDGE / 2.0), Vector2(SIDE, EDGE), Color(0.85, 0.85, 0.85))
	for i in 46:
		var at := Vector3(EDGE + 30 + (i % 8) * 28.0 + _rng.randf_range(-3, 3), 0, 40 + (i / 8) * 46.0)
		for level in _rng.randi_range(1, 3):
			_box("stucco", at + Vector3(0, 1.3 + level * 2.6, 0), Vector3(12, 2.5, 3), PAINT[_rng.randi() % PAINT.size()], level == 0)
	var yellow := Color("d8a12a")
	var quay := EDGE + SIDE
	for z in [80.0, 180.0, 280.0]:
		for dx in [-22.0, -6.0]:
			for dz in [-7.0, 7.0]:
				_beam("paint", Vector3(quay + dx, 0, z + dz), Vector3(quay + dx, 24, z + dz), 0.8, yellow)
		_beam("paint", Vector3(quay - 24, 24, z), Vector3(quay + 30, 24, z), 2.0, yellow)
		_beam("paint", Vector3(quay - 14, 24, z), Vector3(quay - 14, 34, z), 0.8, yellow)
		_beam("paint", Vector3(quay - 14, 34, z), Vector3(quay + 28, 25, z), 0.25, yellow)
	# Cargo ship.
	var ship := Vector3(quay + 26, 0, 130)
	_box("paint", ship + Vector3(0, 2, 0), Vector3(18, 5, 80), Color("7a2a24"))
	_box("paint", ship + Vector3(0, 4.8, 0), Vector3(18.4, 0.6, 80.4), Color("2a2c30"))
	_box("stucco", ship + Vector3(0, 10, -30), Vector3(14, 10, 10), Color("e4e0d4"))
	for n in 14:
		_box("stucco", ship + Vector3(_rng.randf_range(-5, 5), 6.4, -16.0 + n * 3.8), Vector3(6, 2.5, 3), PAINT[_rng.randi() % PAINT.size()])
	# Suspension bridge over the bay.
	var red := Color("b0553c")
	var deck := 16.0
	var z := EDGE + 90.0
	_box("asphalt", Vector3(EDGE + 190, deck, z), Vector3(520, 1.4, 12), Color.WHITE)
	for tower in [EDGE + 70, EDGE + 310]:
		for side in [-7.0, 7.0]:
			_beam("paint", Vector3(tower, -1, z + side), Vector3(tower, 62, z + side), 2.6, red)
		for height in [30.0, 46.0, 60.0]:
			_beam("paint", Vector3(tower, height, z - 7), Vector3(tower, height, z + 7), 1.6, red)
	for side in [-6.5, 6.5]:
		var previous := Vector3(EDGE - 70, deck, z + side)
		for n in range(1, 27):
			var px := EDGE - 70 + n * 20.0
			var span := (px - (EDGE + 70)) / 240.0
			var height: float
			if span < 0.0:
				height = lerpf(62.0, deck, -span * 240.0 / 140.0)
			elif span > 1.0:
				height = lerpf(62.0, deck, (span - 1.0) * 240.0 / 140.0)
			else:
				height = deck + 4.0 + 42.0 * pow(span * 2.0 - 1.0, 2.0)
			var next := Vector3(px, height, z + side)
			_beam("paint", previous, next, 0.45, red)
			_beam("paint", Vector3(px, deck, z + side), next, 0.15, red)
			previous = next
	_end_chunk()
	_sea(Vector3(EDGE + SIDE + 300, -0.02, 0), Vector2(600, 1400), -100000.0)


func _build_pier() -> void:
	var start := EDGE + 34.0
	var end := EDGE + 130.0
	var wood := Color("c8a880")
	_begin_chunk(Vector3.ZERO, false)
	_box("fence", Vector3(PIER_X, 0.06, (start + end) / 2.0), Vector3(14, 0.12, end - start), wood, true)
	for z in range(int(start) + 8, int(end), 10):
		for side in [-6.0, 6.0]:
			_box("fence", Vector3(PIER_X + side, -0.8, z), Vector3(0.7, 1.7, 0.7), Color("5c4632"))
	for side in [-7.0, 7.0]:
		_box("fence", Vector3(PIER_X + side, 1.0, (start + end) / 2.0), Vector3(0.15, 0.15, end - start), wood)
		_collide_world(Vector3(PIER_X + side, 1, (start + 10 + end) / 2.0), Vector3(0.3, 2, end - start - 10))
	_collide_world(Vector3(PIER_X, 1, end + 0.5), Vector3(14, 2, 1))
	# Ferris wheel.
	var hub := Vector3(PIER_X, 17, end - 14)
	var previous := hub + Vector3(14, 0, 0)
	for n in range(1, 17):
		var next := hub + Vector3(cos(n * TAU / 16.0), sin(n * TAU / 16.0), 0) * 14.0
		_beam("paint", previous, next, 0.4, Color("e8e4d8"))
		_beam("paint", hub, next, 0.14, Color("b8b8b0"))
		_box("paint", next + Vector3(0, -0.9, 0), Vector3(1.8, 1.5, 1.8), PAINT[n % PAINT.size()].lightened(0.2))
		previous = next
	for side in [-6.0, 6.0]:
		_beam("paint", Vector3(PIER_X + side, 0, hub.z - 2), hub, 0.6, Color("3f7a66"))
	_xf = Transform3D(Basis(Vector3.UP, PI), Vector3(PIER_X, 0, start + 6))
	_label("PÍER DO FAROL", Vector3(0, 4.0, 0), 0.02)
	_xf = Transform3D.IDENTITY
	_end_chunk()


## Distant rocky ridges and the radio mast; scenery only.
func _build_mountains() -> void:
	_begin_chunk(Vector3.ZERO, false)
	var peaks := []
	for i in 9:
		peaks.append(Vector3(-800.0 + i * 190.0 + _rng.randf_range(-50, 50), _rng.randf_range(70, 150), -HILL_END - 150.0))
	for i in 5:
		peaks.append(Vector3(Countryside.WEST - 170.0, _rng.randf_range(60, 130), -500.0 + i * 220.0))
	for peak: Vector3 in peaks:
		var radius := peak.y * 1.6
		var rings: Array = [[], [], []]
		for n in 11:
			var angle := n * TAU / 11.0
			var around := Vector3(cos(angle), 0, sin(angle))
			var centre := Vector3(peak.x, 0, peak.z)
			rings[0].append(centre + around * radius * _rng.randf_range(0.8, 1.25) + Vector3(0, -1, 0))
			rings[1].append(centre + around * radius * _rng.randf_range(0.35, 0.7) + Vector3(0, peak.y * _rng.randf_range(0.3, 0.7), 0))
			rings[2].append(centre + around * radius * _rng.randf_range(0.05, 0.22) + Vector3(0, peak.y * _rng.randf_range(0.75, 1.05), 0))
		var top := Vector3(peak.x, peak.y, peak.z)
		for n in 11:
			var m := (n + 1) % 11
			for level in 3:
				var above_m: Vector3 = top if level == 2 else rings[level + 1][m]
				var above_n: Vector3 = top if level == 2 else rings[level + 1][n]
				var tint := Color(0.7, 0.78, 0.55) if level == 0 else Color.WHITE.darkened(_rng.randf_range(0.05, 0.4))
				_quad("rock", [rings[level][m], above_m, above_n, rings[level][n]], Rect2(0, 0, radius / 60.0, 2), tint)
	# Backdrop ground around the countryside, which has its own terrain (and dips below this).
	for rect in [Rect2(Countryside.EAST, -1900, 800.0 - Countryside.EAST, 2400),
			Rect2(-1700, -1900, Countryside.EAST + 1700, 1900 + Countryside.NORTH),
			Rect2(-1700, Countryside.NORTH, Countryside.WEST + 1700, 500 - Countryside.NORTH)]:
		var middle: Vector2 = rect.get_center()
		_floor("grass", Vector3(middle.x, -0.3, middle.y), rect.size, Color(0.55, 0.58, 0.45))
	var mast := Vector3(-120, _ground(-120, -HILL_END + 60), -HILL_END + 60)
	for n in 8:
		var colour := Color("c8402c") if n % 2 == 0 else Color("e8e4dc")
		_beam("paint", mast + Vector3(0, n * 6.0, 0), mast + Vector3(0, (n + 1) * 6.0, 0), 1.6 - n * 0.17, colour)
	_end_chunk()


func _sea(at: Vector3, size: Vector2, shore: float) -> void:
	var sea := PlaneMesh.new()
	sea.size = size
	var water := ShaderMaterial.new()
	water.shader = WATER
	water.set_shader_parameter("shore", shore)
	sea.material = water
	var instance := MeshInstance3D.new()
	instance.mesh = sea
	instance.position = at
	add_child(instance)


func _build_bounds() -> void:
	var south := EDGE + 140.0
	var west: float = Countryside.WEST
	var east := EDGE + SIDE
	var deep := HILL_END + south
	for x in [west - 0.5, east + 0.5]:
		_collide_world(Vector3(x, 70, (south - HILL_END) / 2.0), Vector3(1, 140, deep))
	_collide_world(Vector3((west + east) / 2.0, 70, -HILL_END - 0.5), Vector3(east - west, 140, 1))
	_collide_world(Vector3((west + east) / 2.0, 10, south), Vector3(east - west, 40, 1))
	# Nothing lies north of the park.
	_collide_world(Vector3((Countryside.EAST - HALF) / 2.0, 70, -EDGE - 0.5), Vector3(-HALF - Countryside.EAST, 140, 1))
	# The hills stop at the city's width; keep the player from stepping off their sides.
	for x in [-HALF - 1.0, HALF + HILL_STEP + 1.0]:
		_collide_world(Vector3(x, 70, -(HILL_END + EDGE) / 2.0), Vector3(1, 140, HILL_END - EDGE))


# --- Mesh building ----------------------------------------------------------

func _begin_chunk(center: Vector3, streamed := true) -> void:
	_chunk = Node3D.new()
	_chunk.set_meta("center", center)
	add_child(_chunk)
	if streamed:
		_chunks.append(_chunk)
	_surfaces = {}
	_instances = {}


func _end_chunk() -> void:
	for key in _surfaces:
		var mesh := ArrayMesh.new()
		_add_surface(mesh, _surfaces[key], key)
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		_chunk.add_child(instance)
	var center: Vector3 = _chunk.get_meta("center")
	for id in _instances:
		var shared: Dictionary = _shared[id]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = shared.mesh
		multimesh.instance_count = _instances[id].size()
		for i in multimesh.instance_count:
			var at: Transform3D = _instances[id][i]
			at.origin -= center
			multimesh.set_instance_transform(i, at)
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.position = center
		instance.set_meta("model", id)
		if _chunk in _chunks:
			instance.visibility_range_end = shared.range
		_chunk.add_child(instance)
	_surfaces = {}
	_instances = {}


## Indexed vertex lists waiting to become one mesh surface.
func _batch(batches: Dictionary, key: String) -> Dictionary:
	if not batches.has(key):
		batches[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(),
			"uv": PackedVector2Array(), "i": PackedInt32Array()}
	return batches[key]


func _add_surface(mesh: ArrayMesh, batch: Dictionary, key: String) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = batch.v
	arrays[Mesh.ARRAY_NORMAL] = batch.n
	arrays[Mesh.ARRAY_COLOR] = batch.c
	arrays[Mesh.ARRAY_TEX_UV] = batch.uv
	arrays[Mesh.ARRAY_INDEX] = batch.i
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, _material(key))


func _material(key: String) -> StandardMaterial3D:
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		if key.begins_with("tex:"):
			material.albedo_texture = _textures[key]
		elif key == "kaykit":
			material.albedo_texture = load(MODELS + "kaykit/citybits_texture.png")
		elif key != "paint" and key != "lamp":
			material.albedo_texture = load(TEXTURES % key)
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 1.0
		material.metallic_specular = 0.15
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if key in ["frond", "leaves", "pine", "blossom", "bush", "chain"]:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		if key in ["frond", "leaves", "fence", "pine", "blossom", "bush", "chain", "rock"]:
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		if key == "lamp":
			material.emission_enabled = true
			material.emission = Color(1.0, 0.7, 0.35)
			material.emission_energy_multiplier = 0.6
		# Leaf cards are holes plus two sides.
		if _cutouts.get(key, false):
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[key] = material
	return _materials[key]


## Corners go bottom-left, top-left, top-right, bottom-right, seen from the visible side.
## `world` skips the current building transform.
func _quad(key: String, corners: Array, uv: Rect2, color: Color, world := false) -> void:
	var batch := _batch(_surfaces, key)
	var points := corners if world else corners.map(func(p): return _xf * p)
	var normal: Vector3 = (points[3] - points[0]).cross(points[1] - points[0]).normalized()
	var uvs := [Vector2(uv.position.x, uv.end.y), uv.position, Vector2(uv.end.x, uv.position.y), uv.end]
	var first: int = batch.v.size()
	for i in 4:
		batch.v.push_back(points[i])
		batch.n.push_back(normal)
		batch.c.push_back(color)
		batch.uv.push_back(uvs[i])
	for i in [0, 1, 2, 0, 2, 3]:
		batch.i.push_back(first + i)


## Horizontal rectangle facing up, with the texture repeating every 4 m.
func _floor(key: String, at: Vector3, size: Vector2, color := Color.WHITE) -> void:
	var rect := Rect2(at.x - size.x / 2.0, at.z - size.y / 2.0, size.x, size.y)
	if _xf == Transform3D.IDENTITY and at.y < 0.5 and rect.intersects(RELIEF):
		_drape(key, rect, at.y, color)
		return
	var x := size.x / 2.0
	var z := size.y / 2.0
	_quad(key, [at + Vector3(-x, 0, z), at + Vector3(-x, 0, -z), at + Vector3(x, 0, -z), at + Vector3(x, 0, z)],
		Rect2(Vector2.ZERO, size / 4.0), color)


## One upright wall piece from `left` to `right` showing exactly one texture tile.
func _segment(key: String, left: Vector3, right: Vector3, height: float, color: Color) -> void:
	var up := Vector3(0, height, 0)
	_quad(key, [left, left + up, right + up, right], Rect2(0, 0, 1, 1), color)


## Wall turned by `side` around the building center, `out` meters from it, split into tiles.
func _wall(key: String, side: float, out: float, width: float, base: float, height: float,
		color: Color, tile: float) -> void:
	var basis := Basis(Vector3.UP, side)
	var columns := maxf(1.0, roundf(width / tile))
	var rows := maxf(1.0, roundf(height / 3.2))
	var left := basis * Vector3(-width / 2.0, base, out)
	var right := basis * Vector3(width / 2.0, base, out)
	var up := Vector3(0, height, 0)
	_quad(key, [left, left + up, right + up, right], Rect2(0, 0, columns, rows), color)


func _gable(base: float, size: Vector2, rise: float, roof: Color, wall: Color) -> void:
	var x := size.x / 2.0
	var z := size.y / 2.0
	var y := Vector3(0, base, 0)
	var ridge := y + Vector3(0, rise, 0)
	var tiles := Rect2(0, 0, size.x / 3.0, 1.6)
	_quad("roof", [y + Vector3(-x, 0, z), ridge + Vector3(-x, 0, 0), ridge + Vector3(x, 0, 0), y + Vector3(x, 0, z)], tiles, roof)
	_quad("roof", [y + Vector3(x, 0, -z), ridge + Vector3(x, 0, 0), ridge + Vector3(-x, 0, 0), y + Vector3(-x, 0, -z)], tiles, roof)
	# Triangular ends, written as quads with a repeated top corner.
	var inner := x - 0.4
	_quad("stucco", [y + Vector3(inner, 0, z), ridge + Vector3(inner, 0, 0), ridge + Vector3(inner, 0, 0), y + Vector3(inner, 0, -z)], Rect2(0, 0, 2, 1), wall)
	_quad("stucco", [y + Vector3(-inner, 0, -z), ridge + Vector3(-inner, 0, 0), ridge + Vector3(-inner, 0, 0), y + Vector3(-inner, 0, z)], Rect2(0, 0, 2, 1), wall)


## Square post between two points.
func _beam(key: String, from: Vector3, to: Vector3, thick: float, color: Color) -> void:
	var along := (to - from).normalized()
	var a := along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.UP).normalized() * thick / 2.0
	var b := along.cross(a)
	var ring := [a, b, -a, -b]
	for i in 4:
		var u: Vector3 = ring[i] + ring[(i + 3) % 4]
		var v: Vector3 = ring[(i + 1) % 4] + ring[i]
		u *= 0.72
		v *= 0.72
		_quad(key, [from + v, to + v, to + u, from + u], Rect2(0, 0, 1, (to - from).length() / 2.0), color)


## Two crossed cutout planes standing on `base`.
func _cross(key: String, base: Vector3, size: Vector2) -> void:
	_cross_world(key, _xf * base, size)


func _cross_world(key: String, base: Vector3, size: Vector2) -> void:
	var up := Vector3(0, size.y, 0)
	for turn in [0.0, PI / 2]:
		var side := Vector3(size.x / 2.0, 0, 0).rotated(Vector3.UP, turn)
		_quad(key, [base - side, base - side + up, base + side + up, base + side], Rect2(0, 0, 1, 1), Color.WHITE, true)


## Flat ellipse facing up.
func _disc(key: String, at: Vector3, radius: Vector2, color: Color) -> void:
	for n in 40:
		var a := Vector3(cos(n * TAU / 40.0) * radius.x, 0, sin(n * TAU / 40.0) * radius.y)
		var b := Vector3(cos((n + 1) * TAU / 40.0) * radius.x, 0, sin((n + 1) * TAU / 40.0) * radius.y)
		_quad(key, [at, at + a, at + b, at], Rect2(0, 0, radius.x / 8.0, radius.y / 8.0), color)


## Vertical flat panel facing local +z.
func _panel(key: String, at: Vector3, size: Vector2, color: Color) -> void:
	var x := Vector3(size.x / 2.0, 0, 0)
	var y := Vector3(0, size.y / 2.0, 0)
	_quad(key, [at - x - y, at - x + y, at + x + y, at + x - y], Rect2(0, 0, size.x / 2.0, 1), color)


func _box(key: String, at: Vector3, size: Vector3, color: Color, solid := false) -> void:
	var h := size / 2.0
	for side in [0.0, PI / 2, PI, -PI / 2]:
		var basis := Basis(Vector3.UP, side)
		var width := size.x if absf(sin(side)) < 0.5 else size.z
		var out := h.z if absf(sin(side)) < 0.5 else h.x
		var left := at + basis * Vector3(-width / 2.0, -h.y, out)
		var right := at + basis * Vector3(width / 2.0, -h.y, out)
		var up := Vector3(0, size.y, 0)
		_quad(key, [left, left + up, right + up, right], Rect2(0, 0, width / 4.0, size.y / 4.0), color)
	_floor(key, at + Vector3(0, h.y, 0), Vector2(size.x, size.z), color)
	if solid:
		_collide(at, size)


## Collision box in the current building's space.
func _collide(at: Vector3, size: Vector3) -> void:
	_add_collider(_xf * Transform3D(Basis(), at), size)


func _collide_world(at: Vector3, size: Vector3) -> void:
	_add_collider(Transform3D(Basis(), at), size)


func _add_collider(xform: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = xform
	_solids.add_child(collider)


func _label(text: String, at: Vector3, pixel: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 72
	label.pixel_size = pixel
	label.outline_size = 20
	label.modulate = Color(1.0, 0.93, 0.75)
	label.double_sided = false
	label.transform = _xf * Transform3D(Basis(), at)
	_chunk.add_child(label)
	return label
