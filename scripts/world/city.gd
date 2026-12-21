extends Node3D
## Map layout and progressive loading: one block chunk per frame, hidden again when far away.
## Deterministic (fixed seed), so the map is the same on every run.
## shortcut: chunks are built once and kept in memory; free and rebuild them before growing past ~500 m.

signal loaded

const Geo := preload("res://scripts/world/geo.gd")
const Buildings := preload("res://scripts/world/buildings.gd")
const Props := preload("res://scripts/world/props.gd")
const Vegetation := preload("res://scripts/world/vegetation.gd")

const BLOCKS := 5
const BLOCK := 36.0
const ROAD := 12.0
const PITCH := BLOCK + ROAD
const HALF := 126.0
const CURB := 0.12
const SPAWN := Vector3(16.2, 0.2, 40.0)
const PARK := Vector2i(1, 2)
const PARKING := Vector2i(3, 1)
const GAS := Vector2i(3, 3)

var materials
var solids := StaticBody3D.new()
var doors: Array[Vector3] = []
var lamps: Array[Vector3] = []
var bus_stops: Array = []  # [position, facing]
var seats: Array = []  # [position, facing]
var vendor_spots: Array = []  # [position, facing]
var parking_spots: Array = []  # [position, angle, type, color]
var bird_spots: Array[Vector3] = []
var crowd_spots: Array[Vector3] = []
var building_rects: Array[Rect2] = []
var is_loaded := false
var view_distance := 170.0
var detail_distance := 65.0

var _props
var _buildings := Buildings.new()
var _pending: Array[Vector2i] = []
var _chunks: Array[Node3D] = []
var _cull_timer := 0.0
var _focus := SPAWN


static func district_name(z: float) -> String:
	if z > HALF:
		return "Praia do Farol"
	if z > 72.0:
		return "Orla"
	if z > -24.0:
		return "Vila Comercial"
	return "Centro"


static func block_center(i: int, j: int) -> Vector3:
	return Vector3((i - 2) * PITCH, 0, (j - 2) * PITCH)


func setup(shared_materials) -> void:
	materials = shared_materials


func _ready() -> void:
	add_child(solids)
	_props = Props.new()
	_props.city = self
	_props.mats = materials
	_props.plants = Vegetation.new(materials)
	_buildings.mats = materials
	_buildings.doors = doors
	_build_base()
	for i in BLOCKS:
		for j in BLOCKS:
			_pending.append(Vector2i(i, j))
	var near := func(a: Vector2i, b: Vector2i) -> bool:
		return block_center(a.x, a.y).distance_squared_to(SPAWN) < block_center(b.x, b.y).distance_squared_to(SPAWN)
	_pending.sort_custom(near)
	# The blocks around the spawn exist on the first frame; the rest stream in.
	for n in 6:
		_build_next()


func _process(delta: float) -> void:
	if not _pending.is_empty():
		_build_next()
	elif not is_loaded:
		is_loaded = true
		loaded.emit()
	_cull_timer -= delta
	if _cull_timer <= 0.0:
		_cull_timer = 0.3
		cull(_focus)


func focus(at: Vector3) -> void:
	_focus = at


func cull(from: Vector3) -> void:
	for chunk in _chunks:
		var offset: Vector3 = chunk.get_meta("center") - from
		chunk.visible = Vector2(offset.x, offset.z).length() < view_distance + BLOCK * 0.7


func set_distances(view: float, detail: float) -> void:
	view_distance = view
	detail_distance = detail
	for chunk in _chunks:
		_apply_ranges(chunk)
	cull(_focus)


func _apply_ranges(chunk: Node) -> void:
	for node in chunk.get_children():
		if node.has_meta("lod"):
			var kind: String = node.get_meta("lod")
			if kind == "detail":
				node.visibility_range_end = detail_distance + BLOCK / 2
			elif kind == "near":
				node.visibility_range_end = detail_distance
			elif kind == "far":
				node.visibility_range_begin = detail_distance
		elif node is Label3D:
			node.visibility_range_end = detail_distance


func _build_next() -> void:
	var cell: Vector2i = _pending.pop_front()
	var center := block_center(cell.x, cell.y)
	var chunk := Node3D.new()
	chunk.set_meta("center", center)
	add_child(chunk)
	var core := Geo.new()
	var detail := Geo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026 + cell.x * 31 + cell.y * 7
	_props.begin(core, detail, rng, chunk)
	_buildings.core = core
	_buildings.detail = detail
	_buildings.rng = rng
	_buildings.root = chunk
	_buildings.detail_range = detail_distance

	core.box(materials.sidewalk, center + Vector3(0, CURB / 2, 0), Vector3(BLOCK, CURB, BLOCK))
	collider(Vector3(BLOCK, CURB, BLOCK), center + Vector3(0, CURB / 2, 0))
	_props.street(center, cell)
	if cell == PARK:
		_props.park(center)
	elif cell == GAS:
		_props.gas_station(center)
	elif cell == PARKING:
		_props.parking_lot(center)
	else:
		_build_lots(center, cell.y, rng, chunk)
	_props.road_paint(center, cell)

	core.commit(chunk)
	var instance := detail.commit(chunk, false)
	if instance:
		instance.set_meta("lod", "detail")
	_props.flush_plants()
	_apply_ranges(chunk)
	_chunks.append(chunk)


func _build_lots(center: Vector3, row: int, rng: RandomNumberGenerator, chunk: Node3D) -> void:
	var district := 0 if row <= 1 else (1 if row <= 3 else 2)
	for dx in [-7.3, 7.3]:
		for dz in [-7.3, 7.3]:
			var base: Vector3 = center + Vector3(dx, CURB, dz)
			var street: Array = [Vector3(signf(dx), 0, 0), Vector3(0, 0, signf(dz))]
			var w := rng.randf_range(11.5, 14.0)
			var d := rng.randf_range(11.5, 14.0)
			var size := _buildings.build(base, w, d, district, street)
			var occluder := OccluderInstance3D.new()
			var box := BoxOccluder3D.new()
			box.size = size
			occluder.occluder = box
			occluder.position = base + Vector3(0, size.y / 2, 0)
			chunk.add_child(occluder)
			if district == 2:
				w -= 2.0
				d -= 2.0
				_props.garden(base, w, d, street)
			collider(Vector3(w, 20, d), base + Vector3(0, 10, 0))
			building_rects.append(Rect2(base.x - w / 2, base.z - d / 2, w, d))


func _build_base() -> void:
	var geo := Geo.new()
	geo.box(materials.asphalt, Vector3(0, -0.5, 0), Vector3(HALF * 2, 1, HALF * 2), Color(0.45, 0.45, 0.47))
	# Land outside the playable area, so the map edge does not show a void.
	geo.box(materials.grass, Vector3(0, -0.56, HALF - 250), Vector3(700, 1, 500), Color(0.8, 0.85, 0.75))
	geo.box(materials.sidewalk, Vector3(0, CURB - (CURB + 1) / 2, HALF + 4), Vector3(HALF * 2, CURB + 1, 8), Color(1, 0.96, 0.88))
	geo.box(materials.sand, Vector3(0, -0.5, HALF + 22), Vector3(700, 1, 28), Color(0.98, 0.84, 0.6))
	geo.commit(self, false)
	collider(Vector3(HALF * 2, 1, HALF * 2), Vector3(0, -0.5, 0))
	collider(Vector3(HALF * 2, CURB + 1, 8), Vector3(0, CURB - (CURB + 1) / 2, HALF + 4))
	collider(Vector3(700, 1, 28), Vector3(0, -0.5, HALF + 22))

	var sea := PlaneMesh.new()
	sea.size = Vector2(700, 300)
	sea.material = materials.water
	var water := MeshInstance3D.new()
	water.mesh = sea
	water.position = Vector3(0, -0.02, 310)
	add_child(water)

	var beach := Node3D.new()
	add_child(beach)
	var core := Geo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	_props.begin(core, core, rng, beach)
	_props.beach()
	core.commit(beach)
	_props.flush_plants()
	for node in beach.get_children():
		node.remove_meta("lod")
		if node is GeometryInstance3D:
			node.visibility_range_begin = 0.0
			node.visibility_range_end = 0.0

	var length := HALF + 162.0
	var mid_z := (162.0 - HALF) / 2.0
	collider(Vector3(1, 20, length), Vector3(-HALF - 0.5, 10, mid_z))
	collider(Vector3(1, 20, length), Vector3(HALF + 0.5, 10, mid_z))
	collider(Vector3(HALF * 2, 20, 1), Vector3(0, 10, -HALF - 0.5))
	collider(Vector3(HALF * 2, 20, 1), Vector3(0, 10, 162.0))


func collider(size: Vector3, at: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = at
	solids.add_child(node)
