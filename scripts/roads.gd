extends RefCounted
## The street network: intersections of the grid, open streets between them, routes and traffic lights.

const City := preload("res://scripts/city.gd")
const Countryside := preload("res://scripts/countryside.gd")

const SIZE := City.BLOCKS + 1
const CYCLE := 20.0
# North-south avenues (west to east) and east-west streets (north to south).
const AVENUES: Array[String] = ["Av. do Parque", "R. das Araucárias", "R. do Ipê", "Av. Jangada", "R. dos Coqueiros", "R. da Jangada",
	"Av. Central", "R. do Cais", "R. das Gaivotas", "Av. Aurora", "Via Elevada", "R. do Porto", "Av. do Aeroporto"]
const STREETS: Array[String] = ["R. do Mirante", "R. da Serra", "R. Alta", "Av. da Ladeira", "R. do Sino", "R. Sete Ondas",
	"Av. Costa Viva", "R. do Mercado", "R. da Praça", "Av. Maré Alta", "R. dos Pescadores", "R. da Areia", "Av. da Praia"]

static var _graph: AStar2D


static func node_position(node: Vector2i) -> Vector2:
	return Vector2(node) * City.PITCH - Vector2.ONE * City.HALF


## The street between two crossings as it lies on the ground.
static func curve(a: Vector2i, b: Vector2i) -> PackedVector2Array:
	var points := PackedVector2Array()
	for n in 9:
		points.append(City.bend(node_position(a).lerp(node_position(b), n / 8.0)))
	return points


## A route on the grid, cut into short pieces and bent like the streets.
static func bent(path: PackedVector2Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(1, path.size()):
		var steps := maxi(1, ceili(path[i - 1].distance_to(path[i]) / 6.0))
		for n in steps:
			points.append(City.bend(path[i - 1].lerp(path[i], float(n) / steps)))
	if not path.is_empty():
		points.append(City.bend(path[-1]))
	return points


static func id(node: Vector2i) -> int:
	return node.y * SIZE + node.x


## A street is closed when a hill, the stadium or the overpass pillars took it.
static func is_open(a: Vector2i, b: Vector2i) -> bool:
	if b.x < 0 or b.y < 0 or b.x >= SIZE or b.y >= SIZE:
		return false
	var from := node_position(a)
	var to := node_position(b)
	if a.x == b.x and absf(from.x - City.OVERPASS_X) < 1.0:
		return false
	for step in [0.15, 0.5, 0.85]:
		var at := from.lerp(to, step)
		var side := (to - from).orthogonal().normalized() * 14.0
		for point in [at + side, at - side]:
			var block := Vector3((floorf((point.x + City.HALF) / City.PITCH) + 0.5) * City.PITCH - City.HALF, 0,
				(floorf((point.y + City.HALF) / City.PITCH) + 0.5) * City.PITCH - City.HALF)
			if City._replaced(block):
				return false
	return true


static func neighbours(node: Vector2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for way in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		if is_open(node, node + way):
			found.append(node + way)
	return found


static func graph() -> AStar2D:
	if _graph:
		return _graph
	_graph = AStar2D.new()
	for y in SIZE:
		for x in SIZE:
			_graph.add_point(id(Vector2i(x, y)), node_position(Vector2i(x, y)))
	for y in SIZE:
		for x in SIZE:
			for other in neighbours(Vector2i(x, y)):
				_graph.connect_points(id(Vector2i(x, y)), id(other))
	return _graph


## The closest spot on any open street, with the two intersections at its ends.
static func snap(at: Vector2) -> Dictionary:
	var best := {}
	var reach := INF
	for y in SIZE:
		for x in SIZE:
			var a := Vector2i(x, y)
			for way in [Vector2i.RIGHT, Vector2i.DOWN]:
				if not is_open(a, a + way):
					continue
				var point := Geometry2D.get_closest_point_to_segment(at, node_position(a), node_position(a + way))
				if point.distance_to(at) < reach:
					reach = point.distance_to(at)
					best = {"point": point, "a": a, "b": a + way}
	return best


## Shortest way by the streets, from `from` to `to` (flat x, z).
static func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	# Out of town, join the dirt roads at their gate on the western avenue.
	var out_from := from.x < -City.EDGE
	var out_to := to.x < -City.EDGE
	if out_from or out_to:
		var gate: Vector2 = Countryside.ROADS[0][0]
		var path := rural_route(from, to if out_to else gate) if out_from else route(from, gate)
		if out_from != out_to:
			path.append_array(route(gate, to) if out_from else rural_route(gate, to))
		return path
	var start := snap(from)
	var end := snap(to)
	var path := PackedVector2Array([from])
	if start.a != end.a or start.b != end.b:
		var best := PackedVector2Array()
		var best_length := INF
		for first in [start.a, start.b]:
			for last in [end.a, end.b]:
				var middle := graph().get_point_path(id(first), id(last))
				if middle.is_empty():
					continue
				var whole := PackedVector2Array([start.point])
				whole.append_array(middle)
				whole.append(end.point)
				if length(whole) < best_length:
					best_length = length(whole)
					best = whole
		path.append_array(best)
	else:
		path.append_array(PackedVector2Array([start.point, end.point]))
	path.append(to)
	return path


## Shortest way along the dirt roads, from the nearest road point to the nearest one.
static func rural_route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var graph := AStar2D.new()
	var ids := {}
	for road in Countryside.ROADS:
		var before := -1
		for point: Vector2 in road:
			if not ids.has(point):
				ids[point] = ids.size()
				graph.add_point(ids[point], point)
			if before >= 0:
				graph.connect_points(before, ids[point])
			before = ids[point]
	var path := PackedVector2Array([from])
	path.append_array(graph.get_point_path(graph.get_closest_point(from), graph.get_closest_point(to)))
	path.append(to)
	return path


static func length(path: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


## `axis` 0 is north-south traffic, 1 is east-west. Yellow counts as stop.
static func light(time: float, axis: int) -> String:
	var t := fposmod(time + axis * CYCLE / 2.0, CYCLE)
	return "green" if t < 8.0 else ("yellow" if t < 10.0 else "red")


static func street_name(world: Vector3) -> String:
	var grid := City.unbend(Vector2(world.x, world.z))
	var at := Vector3(grid.x, 0, grid.y)
	if absf(at.x) > City.HALF + 8.0 or absf(at.z) > City.HALF + 8.0:
		return ""
	var i := roundi((at.x + City.HALF) / City.PITCH)
	var j := roundi((at.z + City.HALF) / City.PITCH)
	if absf(at.x - node_position(Vector2i(i, 0)).x) < City.ROAD:
		return AVENUES[i]
	if absf(at.z - node_position(Vector2i(0, j)).y) < City.ROAD:
		return STREETS[j]
	return ""
