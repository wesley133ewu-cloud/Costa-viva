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
const GAS := Vector2i(7, 7)
const PARKING := Vector2i(3, 6)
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
const PIER_X := -150.0

const PASTEL: Array[Color] = [Color("e8b48c"), Color("a9c6b4"), Color("ecd58e"), Color("c9a2a0"),
	Color("b7c4d6"), Color("e3dccb"), Color("d98f6a"), Color("9fb37e")]
const PAINT: Array[Color] = [Color("8d2f2a"), Color("2f4d7a"), Color("d8d4c8"), Color("2c2c30"),
	Color("c8922e"), Color("3f6b4a"), Color("6d5a86")]
const SHOPS: Array[String] = ["MERCADINHO FAROL", "LANCHES DO CAIS", "FARMÁCIA AURORA", "BAR SETE ONDAS",
	"PADARIA MARÉ ALTA", "OFICINA DO BETO", "SURF JANGADA", "LAVANDERIA SOL"]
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
	return smoothstep(30.0, 240.0, depth) * (26.0 + 12.0 * sin(x * 0.011) + 7.0 * cos(x * 0.027 + depth * 0.019))


func _ready() -> void:
	_rng.seed = 2026
	add_child(_solids)
	_build_ground()
	for i in BLOCKS:
		for j in BLOCKS:
			var center := Vector3(-HALF + PITCH * (i + 0.5), 0.0, -HALF + PITCH * (j + 0.5))
			_begin_chunk(center)
			_build_block(Vector2i(i, j), center)
			_end_chunk()
	_build_road_paint()
	_build_overpass()
	_build_skyline()
	_build_beach()
	_build_hills()
	_build_west_park()
	_build_airport()
	_build_harbor()
	_build_pier()
	_build_mountains()
	_build_bounds()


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


# --- Blocks -----------------------------------------------------------------

func _build_block(cell: Vector2i, center: Vector3) -> void:
	var half := BLOCK / 2.0
	var residential := cell.y >= 8 or cell.y <= 3
	var downtown := cell.x >= 4 and cell.x <= 7 and not residential
	_box("sidewalk", center + Vector3(0, CURB / 2, 0), Vector3(BLOCK, CURB, BLOCK), Color.WHITE, true)
	if residential:
		var yard := "dirt" if cell.y <= 3 else "grass"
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
				_lot(center + Vector3(x, CURB, 13.0 * side), 0.0 if side > 0 else PI, cell.y <= 3)
	elif cell.x in [5, 6] and cell.y in [5, 6]:
		pass
	elif downtown:
		for x in [-11.5, 11.5]:
			for z in [-11.5, 11.5]:
				_tower(center + Vector3(x, CURB, z))
	else:
		for x in [-11.5, 11.5]:
			for side in [-1.0, 1.0]:
				_shop(center + Vector3(x, CURB, 14.0 * side), 0.0 if side > 0 else PI)
		_build_billboard(center)


## A house with porch, yard fence and sometimes a parked car. Faces local +z.
func _lot(at: Vector3, turn: float, poor: bool) -> void:
	_xf = Transform3D(Basis(Vector3.UP, turn), at)
	_house(PASTEL[_rng.randi() % PASTEL.size()], poor, not poor and _rng.randf() < 0.3)
	if _rng.randf() < 0.45:
		var yard := _xf
		_xf = Transform3D.IDENTITY
		_plant(yard * Vector3(6.8, 0, -4.0))
		_xf = yard
	# Front chain-link fence with a gate gap.
	for x in [-5.0, 5.0]:
		_panel("chain", Vector3(x, 0.6, 8.6), Vector2(5.6, 1.2), Color.WHITE)
	for x in [-6.5, -3.8, 4.0]:
		if _rng.randf() < 0.6:
			_cross("bush", Vector3(x, 0, _rng.randf_range(5.5, 7.6)), Vector2(1.6, 1.3))
	if _rng.randf() < 0.35:
		_xf = Transform3D.IDENTITY
		var spot := Transform3D(Basis(Vector3.UP, turn), at) * Vector3(6.6, 0, 2.0)
		_car(spot, turn + PI / 2)
	_xf = Transform3D.IDENTITY


func _house(color: Color, poor: bool, two_floors: bool) -> void:
	var height := 6.4 if two_floors else 3.2
	var front := "wall_bars" if poor else "wall_window"
	var walls := "brick" if poor and _rng.randf() < 0.3 else front
	var tint := Color.WHITE if walls == "brick" else color
	for side in [-PI / 2, PI / 2, PI]:
		var width := 8.0 if absf(side) < 2.0 else 10.0
		var depth := 5.0 if absf(side) < 2.0 else 4.0
		_wall(front if walls != "brick" else walls, side, depth, width, 0.0, height, tint, 4.0)
	for floor_index in int(height / 3.2):
		var y := floor_index * 3.2
		_segment(front, Vector3(-5, y, 4), Vector3(-1.7, y, 4), 3.2, color)
		_segment("wall_door" if floor_index == 0 else front, Vector3(-1.7, y, 4), Vector3(1.7, y, 4), 3.2, color)
		_segment(front, Vector3(1.7, y, 4), Vector3(5, y, 4), 3.2, color)
	var roof_color: Color = [Color("a4553c"), Color("6e6a66"), Color("7a4a3a"), Color("566270")][_rng.randi() % 4]
	_gable(height, Vector2(10.8, 8.8), 1.9, roof_color, color)
	# Porch: floor, two posts and a small roof.
	_box("sidewalk", Vector3(0, 0.1, 5.2), Vector3(6, 0.2, 2.4), Color.WHITE)
	for x in [-2.7, 2.7]:
		_box("paint", Vector3(x, 1.45, 6.2), Vector3(0.16, 2.7, 0.16), Color("e8e2d2"))
	_box("roof", Vector3(0, 2.9, 5.3), Vector3(6.4, 0.18, 2.6), roof_color)
	_collide(Vector3(0, height / 2, 0), Vector3(10, height, 8))


func _shop(at: Vector3, turn: float) -> void:
	_xf = Transform3D(Basis(Vector3.UP, turn), at)
	var floors := _rng.randi_range(1, 3)
	var height := floors * 3.2 + 0.8
	var color: Color = PASTEL[_rng.randi() % PASTEL.size()]
	var upper := "brick" if _rng.randf() < 0.3 else "wall_window"
	var tint := Color.WHITE if upper == "brick" else color
	_wall("wall_shop", 0.0, 5.0, 20.0, 0.0, 3.2, color, 4.0)
	_wall(upper, 0.0, 5.0, 20.0, 3.2, height - 3.2, tint, 4.0)
	for side in [-PI / 2, PI / 2]:
		_wall(upper, side, 10.0, 10.0, 0.0, height, tint, 4.0)
	_wall(upper, PI, 5.0, 20.0, 0.0, height, tint, 4.0)
	_floor("roof", Vector3(0, height, 0), Vector2(20, 10), Color("7a766e"))
	_box("stucco", Vector3(0, height + 0.25, 5.0), Vector3(20.2, 0.5, 0.3), color.darkened(0.25))
	var awning: Color = PAINT[_rng.randi() % PAINT.size()]
	_box("paint", Vector3(0, 3.0, 5.7), Vector3(18, 0.14, 1.5), awning)
	_label(SHOPS[_rng.randi() % SHOPS.size()], Vector3(0, 3.55, 5.12), 0.011)
	_collide(Vector3(0, height / 2, 0), Vector3(20, height, 10))
	_xf = Transform3D.IDENTITY


func _tower(at: Vector3) -> void:
	_xf = Transform3D(Basis(), at)
	var height := _rng.randi_range(6, 22) * 3.2
	var key := "wall_office" if _rng.randf() < 0.6 else "wall_window"
	var color: Color = [Color("c9c2b2"), Color("a9b4bc"), Color("c79a78"), Color("8f9a92")][_rng.randi() % 4]
	for side in [0.0, PI / 2, PI, -PI / 2]:
		_wall("wall_shop", side, 8.0, 16.0, 0.0, 3.2, color, 4.0)
		_wall(key, side, 8.0, 16.0, 3.2, height - 3.2, color, 4.0)
	_floor("roof", Vector3(0, height, 0), Vector2(16, 16), Color("6c6862"))
	_box("stucco", Vector3(0, height + 0.3, 0), Vector3(16.6, 0.6, 16.6), color.darkened(0.3))
	_box("paint", Vector3(_rng.randf_range(-4, 4), height + 1.3, _rng.randf_range(-4, 4)),
		Vector3(3, 1.6, 2.4), Color("77746c"))
	_collide(Vector3(0, height / 2, 0), Vector3(16, height, 16))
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
		_box("fence", bench + Vector3(0, 0.45, 0), Vector3(2, 0.1, 0.6), Color.WHITE, true)
		_box("fence", bench + Vector3(0, 0.8, -0.3), Vector3(2, 0.5, 0.08), Color.WHITE)
	_xf = Transform3D(Basis(), center)
	_label("PRAÇA MARÉ", Vector3(0, 3.0, -21.5), 0.012)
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
		var pole := center + Vector3(-edge, 0, z)
		_box("fence", pole + Vector3(0, 4.5, 0), Vector3(0.28, 9, 0.28), wood, true)
		_box("fence", pole + Vector3(0, 8.6, 0), Vector3(1.8, 0.14, 0.14), wood)
	for x in [-0.7, 0.7]:
		_box("paint", center + Vector3(-edge + x, 8.7, 0), Vector3(0.03, 0.03, PITCH), Color("17171a"))
	# Street lamp on the east sidewalk.
	var lamp := center + Vector3(edge, 0, 8)
	var steel := Color("8b9094")
	_box("paint", lamp + Vector3(0, 3, 0), Vector3(0.18, 6, 0.18), steel, true)
	var bend := lamp + Vector3(0, 6, 0)
	for step in [Vector3(-0.25, 0.55, 0), Vector3(-0.55, 0.35, 0), Vector3(-0.8, 0.08, 0)]:
		_beam("paint", bend, bend + step, 0.12, steel)
		bend += step
	_box("lamp", bend + Vector3(-0.25, -0.08, 0), Vector3(0.6, 0.18, 0.3), Color("ffd9a0"))
	var downtown := cell.y > 3 and cell.y < 8
	for z in [-22.0, -8.0, 2.0, 22.0]:
		if _rng.randf() < 0.75:
			var at := center + Vector3(edge - 0.6, 0, z)
			if downtown:
				_palm(at)
			else:
				_plant(at)
	if _rng.randf() < 0.3:
		_box("paint", center + Vector3(edge - 0.8, 0.7, -12), Vector3(1.0, 1.15, 1.8), Color("3d5a40"), true)
	if _rng.randf() < 0.45:
		_car(Vector3(center.x + BLOCK / 2.0 + 1.3, 0, center.z + _rng.randf_range(-18, 18)), 0.0)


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
		_box("stucco", Vector3(OVERPASS_X, OVERPASS_Y, z), Vector3(11, 1.0, PITCH), concrete, true)
		_floor("asphalt", Vector3(OVERPASS_X, OVERPASS_Y + 0.52, z), Vector2(9.6, PITCH))
		for x in [-5.3, 5.3]:
			_box("stucco", Vector3(OVERPASS_X + x, OVERPASS_Y + 1.0, z), Vector3(0.4, 1.0, PITCH), concrete.darkened(0.15))
		for x in [-6.2, 6.2]:
			_box("stucco", Vector3(OVERPASS_X + x, OVERPASS_Y / 2.0, z), Vector3(1.0, OVERPASS_Y, 1.6), concrete, true)
		_box("stucco", Vector3(OVERPASS_X, OVERPASS_Y - 0.8, z), Vector3(13.4, 0.6, 1.8), concrete.darkened(0.1))
		_end_chunk()


## Landmark towers, always drawn so the skyline shows from the beach and the hills.
func _build_skyline() -> void:
	_begin_chunk(Vector3.ZERO, false)
	# Torre do Farol: twisting square tiers with a glowing lantern on top.
	var at := Vector3(-32, CURB, -32)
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
		_xf = Transform3D(Basis(), data[0])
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

func _palm(base: Vector3) -> void:
	var top := base
	var lean := Vector3(_rng.randf_range(-0.12, 0.12), 0, _rng.randf_range(-0.12, 0.12))
	var segments := _rng.randi_range(5, 8)
	for n in segments:
		var next := top + Vector3(0, 1.5, 0) + lean * (n * 0.3)
		_beam("bark", top, next, 0.38 - n * 0.025, Color.WHITE)
		top = next
	_collide_world(base + Vector3(0, 1.5, 0), Vector3(0.4, 3, 0.4))
	for n in 9:
		var out := Vector3(1, 0, 0).rotated(Vector3.UP, n * TAU / 9.0 + lean.x * 4.0)
		var side := out.cross(Vector3.UP) * 0.75
		var lift := 0.8 if n % 2 == 0 else 0.3
		var mid := top + out * 1.7 + Vector3(0, lift, 0)
		var tip := top + out * 3.3 + Vector3(0, lift - 1.6, 0)
		_quad("frond", [top - side, mid - side, mid + side, top + side], Rect2(0, 0, 0.5, 1), Color.WHITE, true)
		_quad("frond", [mid - side, tip - side, tip + side, mid + side], Rect2(0.5, 0, 0.5, 1), Color.WHITE, true)


## Broadleaf tree with a forked trunk and several leaf clusters.
func _tree(base: Vector3, leaf := "leaves") -> void:
	var trunk := Color("9a8a78")
	var fork := base + Vector3(0, 2.4, 0)
	_beam("bark", base, fork, 0.45, trunk)
	_collide_world(base + Vector3(0, 1.3, 0), Vector3(0.4, 2.6, 0.4))
	var size := _rng.randf_range(1.4, 2.0)
	for offset in [Vector3(0, 3.0, 0), Vector3(1.4, 1.7, 0.4), Vector3(-1.2, 1.9, -0.8), Vector3(0.1, 1.6, 1.3)]:
		var top: Vector3 = fork + offset
		_beam("bark", fork, top, 0.18, trunk)
		for n in 3:
			var side := Vector3(size, 0, 0).rotated(Vector3.UP, n * PI / 3.0)
			var up := Vector3(0, size * 0.85, 0)
			_quad(leaf, [top - side - up, top - side + up, top + side + up, top + side - up],
				Rect2(0, 0, 1, 1), Color.WHITE, true)


func _pine(base: Vector3) -> void:
	var height := _rng.randf_range(9.0, 14.0)
	_beam("bark", base, base + Vector3(0, height * 0.5, 0), 0.42, Color("8a6c56"))
	_collide_world(base + Vector3(0, 1.3, 0), Vector3(0.4, 2.6, 0.4))
	_cross_world("pine", base + Vector3(0, 1.6, 0), Vector2(height * 0.45, height - 1.6))


func _cypress(base: Vector3) -> void:
	_beam("bark", base, base + Vector3(0, 1.0, 0), 0.3, Color("8a6c56"))
	_cross_world("leaves", base + Vector3(0, 0.6, 0), Vector2(1.6, _rng.randf_range(5.0, 7.0)))


## A random street or yard tree.
func _plant(at: Vector3) -> void:
	var pick := _rng.randf()
	if pick < 0.4:
		_palm(at)
	elif pick < 0.68:
		_tree(at)
	elif pick < 0.76:
		_tree(at, "blossom")
	elif pick < 0.88:
		_pine(at)
	else:
		_cypress(at)


func _car(at: Vector3, turn: float) -> void:
	var previous := _xf
	_xf = Transform3D(Basis(Vector3.UP, turn), at)
	var color: Color = PAINT[_rng.randi() % PAINT.size()]
	_box("paint", Vector3(0, 0.62, 0), Vector3(1.85, 0.55, 4.4), color)
	_box("paint", Vector3(0, 1.12, -0.25), Vector3(1.7, 0.5, 2.1), Color("26323c"))
	_box("paint", Vector3(0, 1.41, -0.3), Vector3(1.72, 0.1, 1.7), color)
	for x in [-0.9, 0.9]:
		for z in [-1.45, 1.45]:
			_box("paint", Vector3(x, 0.34, z), Vector3(0.26, 0.66, 0.66), Color("151517"))
			_box("paint", Vector3(x * 1.16, 0.34, z), Vector3(0.03, 0.3, 0.3), Color("a8a8a4"))
	for x in [-0.6, 0.6]:
		_box("lamp", Vector3(x, 0.66, 2.2), Vector3(0.38, 0.18, 0.04), Color("f4ecc8"))
		_box("paint", Vector3(x, 0.66, -2.2), Vector3(0.38, 0.18, 0.04), Color("b0241c"))
	_collide(Vector3(0, 0.75, 0), Vector3(1.9, 1.5, 4.4))
	_xf = previous


# --- Ground, beach, hills ---------------------------------------------------

func _build_ground() -> void:
	var size := HALF * 2.0 + ROAD
	_begin_chunk(Vector3.ZERO, false)
	_floor("asphalt", Vector3.ZERO, Vector2(size, size))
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
	_floor("sand", Vector3(0, 0.0, shore + 26), Vector2(full, 36))
	_collide_world(Vector3(0, -0.5, shore + 30), Vector3(full, 1, 60))
	_end_chunk()
	_sea(Vector3(0, -0.02, shore + 244.0), Vector2(HALF * 2 + 700, 400), shore + 44.0)
	var gap_left := PIER_X - 7.0
	var gap_right := PIER_X + 7.0
	var west := -EDGE - SIDE
	var east := EDGE + SIDE
	for span in [Vector2(west, gap_left), Vector2(gap_right, east)]:
		_collide_world(Vector3((span.x + span.y) / 2.0, 2, shore + 44.5), Vector3(span.y - span.x, 4, 1))
	for x in range(-int(HALF) + 16, int(HALF), 32):
		_begin_chunk(Vector3(x, 0, shore + 20))
		_palm(Vector3(x, CURB, shore + 6))
		var cloth: Color = PAINT[_rng.randi() % PAINT.size()].lightened(0.25)
		var at := Vector3(x + _rng.randf_range(4, 22), 0, shore + _rng.randf_range(16, 32))
		_box("paint", at + Vector3(0, 1.05, 0), Vector3(0.08, 2.1, 0.08), Color.WHITE)
		_box("paint", at + Vector3(0, 2.15, 0), Vector3(2.4, 0.12, 2.4), cloth)
		_floor("paint", at + Vector3(1.6, 0.03, 0), Vector2(0.9, 1.9), cloth.lightened(0.3))
		_end_chunk()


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
			_house(PASTEL[_rng.randi() % PASTEL.size()], true, false)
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
		if absf(at.x - lake.x) < 68.0 and absf(at.z - lake.z) < 52.0:
			continue
		_begin_chunk(at)
		if i % 3 == 0:
			_tree(at)
		elif i % 11 == 0:
			_tree(at, "blossom")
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
	for at in [Vector3(EDGE + 130, 0, mid - 40), Vector3(runway, 0, mid + 90)]:
		_plane(at)
	_xf = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(EDGE + 6, 0, mid + 20))
	_label("AEROPORTO COSTA VIVA", Vector3(0, 4.0, 0), 0.022)
	_xf = Transform3D.IDENTITY
	_end_chunk()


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
		peaks.append(Vector3(-EDGE - SIDE - 150.0, _rng.randf_range(60, 130), -500.0 + i * 220.0))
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
	_floor("grass", Vector3(-400, -0.3, -700), Vector2(2400, 2400), Color(0.55, 0.58, 0.45))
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
	var width := (EDGE + SIDE) * 2.0
	for x in [-width / 2.0 - 0.5, width / 2.0 + 0.5]:
		_collide_world(Vector3(x, 70, (south - HILL_END) / 2.0), Vector3(1, 140, HILL_END + south))
	_collide_world(Vector3(0, 70, -HILL_END - 0.5), Vector3(width, 140, 1))
	_collide_world(Vector3(0, 10, south), Vector3(width, 20, 1))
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


func _end_chunk() -> void:
	for key in _surfaces:
		var mesh: ArrayMesh = _surfaces[key].commit()
		mesh.surface_set_material(0, _material(key))
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		_chunk.add_child(instance)
	_surfaces = {}


func _material(key: String) -> StandardMaterial3D:
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		if key != "paint" and key != "lamp":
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
		_materials[key] = material
	return _materials[key]


## Corners go bottom-left, top-left, top-right, bottom-right, seen from the visible side.
## `world` skips the current building transform.
func _quad(key: String, corners: Array, uv: Rect2, color: Color, world := false) -> void:
	if not _surfaces.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[key] = tool
	var surface: SurfaceTool = _surfaces[key]
	var points := corners if world else corners.map(func(p): return _xf * p)
	var normal: Vector3 = (points[3] - points[0]).cross(points[1] - points[0]).normalized()
	var uvs := [Vector2(uv.position.x, uv.end.y), uv.position, Vector2(uv.end.x, uv.position.y), uv.end]
	for i in [0, 1, 2, 0, 2, 3]:
		surface.set_normal(normal)
		surface.set_color(color)
		surface.set_uv(uvs[i])
		surface.add_vertex(points[i])


## Horizontal rectangle facing up, with the texture repeating every 4 m.
func _floor(key: String, at: Vector3, size: Vector2, color := Color.WHITE) -> void:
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


func _label(text: String, at: Vector3, pixel: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 72
	label.pixel_size = pixel
	label.outline_size = 20
	label.modulate = Color(1.0, 0.93, 0.75)
	label.double_sided = false
	label.transform = _xf * Transform3D(Basis(), at)
	_chunk.add_child(label)
