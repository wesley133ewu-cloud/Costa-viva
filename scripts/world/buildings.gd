extends RefCounted
## Architecture generator. `core` holds what is seen from far away, `detail` disappears with distance.

const FLOOR := 3.2
const SHOPS: Array[String] = ["Padaria Maré Alta", "Mercado Farol", "Lanches do Cais", "Farmácia Aurora",
	"Café Ladeira", "Surf Jangada", "Bar Sete Ondas", "Ótica Mirante", "Sorveteria Brisa", "Livraria Âncora",
	"Barbearia do Porto", "Açaí da Orla", "Empório Ventania", "Studio Coral"]
const AWNINGS := [Color("b8332b"), Color("1f6f5c"), Color("26476e"), Color("c9821e"), Color("5b3b73")]
const TRIM := Color(0.86, 0.84, 0.8)
const DARK := Color(0.14, 0.15, 0.17)

var core
var detail
var mats
var rng: RandomNumberGenerator
var root: Node3D
var doors: Array[Vector3]
var detail_range := 70.0
var _shop := 0


## Outward normal and corners (left, right seen from outside) of each side of a footprint.
static func sides(center: Vector3, w: float, d: float) -> Array:
	var x := Vector3(w / 2, 0, 0)
	var z := Vector3(0, 0, d / 2)
	return [
		[Vector3.BACK, center - x + z, center + x + z],
		[Vector3.RIGHT, center + x + z, center + x - z],
		[Vector3.FORWARD, center + x - z, center - x - z],
		[Vector3.LEFT, center - x - z, center - x + z],
	]


func _walls(material: String, center: Vector3, w: float, d: float, y0: float, y1: float, color: Color,
		window: float, pitch: float) -> void:
	for side in sides(center, w, d):
		var a: Vector3 = side[1] + Vector3.UP * y0
		var b: Vector3 = side[2] + Vector3.UP * y0
		var up := Vector3.UP * (y1 - y0)
		var length := a.distance_to(b)
		var cell := Vector2(length / maxf(1.0, roundf(length / pitch)), FLOOR) if window > 0.0 else Vector2.ZERO
		core.quad(mats.walls[material], a, b, b + up, a + up, Color(color, window), cell)


func _slab(center: Vector3, w: float, d: float, y: float, height: float, color: Color) -> void:
	core.box(mats.plain, center + Vector3(0, y + height / 2, 0), Vector3(w, height, d), color)


## Returns the size of a solid box inside the building, used to hide what is behind it.
func build(center: Vector3, w: float, d: float, district: int, street: Array) -> Vector3:
	match district:
		0: return _tower(center, w, d, street)
		1: return _midrise(center, w, d, street)
		_: return _house(center, w, d, street)


func _tower(center: Vector3, w: float, d: float, street: Array) -> Vector3:
	var glass := rng.randf() < 0.55
	var color: Color = ([Color("8fa9bd"), Color("6d8796"), Color("a7b4ba"), Color("54677c")] if glass
		else [Color("d9d3c7"), Color("b7a99a"), Color("c7c9cc"), Color("a5897a")])[rng.randi() % 4]
	var floors := rng.randi_range(7, 17)
	var height := floors * FLOOR
	_walls("shop", center, w, d, 0.0, FLOOR, color.darkened(0.45), 0.88, 2.6)
	_slab(center, w + 0.7, d + 0.7, FLOOR, 0.25, TRIM)
	var split := height if floors < 11 else FLOOR * rng.randi_range(6, floors - 3)
	var style := "glass" if glass else "concrete"
	var window := 0.93 if glass else 0.6
	_walls(style, center, w, d, FLOOR, split, color, window, 1.7 if glass else 2.3)
	_slab(center, w + 0.3, d + 0.3, split, 0.35, color.darkened(0.3))
	var tw := w
	var td := d
	if split < height:
		tw = w - 3.0
		td = d - 3.0
		_walls(style, center, tw, td, split, height, color.lightened(0.08), window, 1.7 if glass else 2.3)
		_slab(center, tw + 0.3, td + 0.3, height, 0.35, color.darkened(0.3))
	if not glass:
		for side in sides(center, w, d):
			for i in int(side[1].distance_to(side[2]) / 3.5) + 1:
				var at: Vector3 = side[1].move_toward(side[2], i * 3.5) + side[0] * 0.15
				core.box(mats.plain, at + Vector3(0, (split + FLOOR) / 2, 0), Vector3(0.3, split - FLOOR, 0.3), color.lightened(0.15))
	_roof_gear(center, tw, td, height + 0.35)
	if rng.randf() < 0.5:
		core.tube(mats.metal, center + Vector3(2, height, 2), center + Vector3(2, height + 6, 2), 0.1, 0.03, DARK, 5)
	_storefronts(center, w, d, street)
	return Vector3(tw - 0.6, height, td - 0.6)


func _midrise(center: Vector3, w: float, d: float, street: Array) -> Vector3:
	var style: String = ["brick", "concrete", "brick", "metal", "concrete"][rng.randi() % 5]
	var palette: Array = {
		"brick": [Color("c4735a"), Color("b9906c"), Color("9d5848"), Color("d8c3ae")],
		"concrete": [Color("e3cf9f"), Color("9fb59b"), Color("d99a72"), Color("aebfd0"), Color("e7e2d8")],
		"metal": [Color("7f8f96"), Color("8a6a55"), Color("567069")]}[style]
	var color: Color = palette[rng.randi() % palette.size()]
	var floors := rng.randi_range(2, 5)
	var height := floors * FLOOR
	_walls("shop", center, w, d, 0.0, FLOOR, color.darkened(0.25), 0.82, 2.6)
	_slab(center, w + 0.4, d + 0.4, FLOOR - 0.1, 0.25, TRIM)
	_walls(style, center, w, d, FLOOR, height, color, rng.randf_range(0.45, 0.65), rng.randf_range(2.4, 3.3))
	_slab(center, w + 0.5, d + 0.5, height, 0.2, TRIM)
	for side in sides(center, w, d):
		var mid: Vector3 = (side[1] + side[2]) / 2
		var along: Vector3 = (side[2] - side[1]).normalized()
		var length: float = side[1].distance_to(side[2])
		# Parapet and downpipe.
		core.box(mats.plain, mid - side[0] * 0.1 + Vector3(0, height + 0.55, 0),
			along.abs() * length + side[0].abs() * 0.2 + Vector3(0, 0.7, 0), color.darkened(0.15))
		detail.tube(mats.metal, side[1] + side[0] * 0.12 + along * 0.25, side[1] + side[0] * 0.12 + along * 0.25 + Vector3(0, height, 0), 0.07, 0.07, DARK, 5)
	if style != "metal" and rng.randf() < 0.7:
		for side in sides(center, w, d):
			if side[0] in street:
				_balconies(side, floors, color)
	else:
		for i in 6:
			var side: Array = sides(center, w, d)[rng.randi() % 4]
			var at: Vector3 = side[1].lerp(side[2], rng.randf_range(0.1, 0.9)) + side[0] * 0.2
			detail.box(mats.plain, at + Vector3(0, FLOOR * rng.randi_range(1, floors - 1) + 0.5, 0), Vector3(0.7, 0.45, 0.4), TRIM)
	_roof_gear(center, w, d, height + 0.2)
	_storefronts(center, w, d, street)
	return Vector3(w - 0.6, height, d - 0.6)


func _balconies(side: Array, floors: int, color: Color) -> void:
	var normal: Vector3 = side[0]
	var along: Vector3 = (side[2] - side[1]).normalized()
	var mid: Vector3 = (side[1] + side[2]) / 2
	var width: float = side[1].distance_to(side[2]) * 0.65
	for floor_index in range(1, floors):
		var at := mid + normal * 0.55 + Vector3(0, floor_index * FLOOR + 0.12, 0)
		core.box(mats.plain, at, along.abs() * width + normal.abs() * 1.1 + Vector3(0, 0.16, 0), TRIM.darkened(0.1))
		var rail := at + normal * 0.5
		detail.box(mats.metal, rail + Vector3(0, 1.05, 0), along.abs() * width + normal.abs() * 0.07 + Vector3(0, 0.08, 0), DARK)
		for i in int(width / 0.45) + 1:
			detail.box(mats.metal, rail + along * (i * 0.45 - width / 2) + Vector3(0, 0.55, 0), Vector3(0.04, 1.0, 0.04), DARK)
		if rng.randf() < 0.4:
			detail.box(mats.plain, at + along * rng.randf_range(-2, 2) + Vector3(0, 0.3, 0), Vector3(0.45, 0.45, 0.45), color.darkened(0.4))


func _roof_gear(center: Vector3, w: float, d: float, y: float) -> void:
	var at := center + Vector3(rng.randf_range(-w, w) * 0.2, y, rng.randf_range(-d, d) * 0.2)
	core.box(mats.plain, at + Vector3(0, 0.9, 0), Vector3(3, 1.8, 2.6), Color(0.55, 0.55, 0.56))
	core.tube(mats.plain, at + Vector3(-2.6, 0, 1), at + Vector3(-2.6, 1.6, 1), 0.9, 0.9, Color(0.35, 0.5, 0.65), 10, true)
	for i in 3:
		detail.box(mats.metal, center + Vector3(i * 1.3 - 1.3, y + 0.3, -d * 0.3), Vector3(0.9, 0.6, 0.9), Color(0.7, 0.72, 0.74))


func _storefronts(center: Vector3, w: float, d: float, street: Array) -> void:
	for side in sides(center, w, d):
		if side[0] not in street:
			continue
		var normal: Vector3 = side[0]
		var along: Vector3 = (side[2] - side[1]).normalized()
		var mid: Vector3 = (side[1] + side[2]) / 2
		var width: float = side[1].distance_to(side[2])
		_door(mid, normal, along)
		var color: Color = AWNINGS[_shop % AWNINGS.size()]
		var top := mid + normal * 0.05 + Vector3(0, 3.0, 0)
		var outer := top + normal * 1.1 - Vector3(0, 0.45, 0)
		var half := along * width * 0.42
		detail.quad(mats.plain, outer - half, outer + half, top + half, top - half, color)
		detail.quad(mats.plain, top - half, top + half, outer + half, outer - half, color.darkened(0.3))
		detail.quad(mats.plain, outer - half - Vector3(0, 0.22, 0), outer + half - Vector3(0, 0.22, 0), outer + half, outer - half, color)
		core.box(mats.plain, mid + normal * 0.12 + Vector3(0, 3.6, 0), along.abs() * width * 0.7 + normal.abs() * 0.2 + Vector3(0, 0.75, 0), DARK)
		_sign(SHOPS[_shop % SHOPS.size()], mid + normal * 0.25 + Vector3(0, 3.6, 0), normal)
		_shop += 1


func _door(mid: Vector3, normal: Vector3, along: Vector3) -> void:
	var basis := Basis(along, Vector3.UP, normal)
	detail.box(mats.plain, mid + normal * 0.06 + Vector3(0, 1.3, 0), Vector3(1.6, 2.6, 0.12), TRIM, basis)
	detail.box(mats.gloss, mid + normal * 0.13 + Vector3(0, 1.22, 0), Vector3(1.3, 2.4, 0.08), Color(0.2, 0.12, 0.08), basis)
	detail.box(mats.metal, mid + normal * 0.2 + along * 0.4 + Vector3(0, 1.15, 0), Vector3(0.07, 0.3, 0.07), Color(0.85, 0.75, 0.45), basis)
	detail.box(mats.plain, mid + normal * 0.35 + Vector3(0, 0.05, 0), Vector3(2.0, 0.1, 0.7), Color(0.55, 0.53, 0.5), basis)
	doors.append(mid + normal * 0.5)


func _sign(text: String, at: Vector3, normal: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 0.005
	label.outline_size = 16
	label.modulate = Color(1.0, 0.93, 0.76)
	label.shaded = false
	label.position = at
	label.rotation.y = atan2(normal.x, normal.z)
	label.visibility_range_end = detail_range
	root.add_child(label)


func _house(center: Vector3, w: float, d: float, street: Array) -> Vector3:
	var style: String = ["wood", "concrete", "concrete", "brick"][rng.randi() % 4]
	var color: Color = [Color("f2b8a0"), Color("9fd0cc"), Color("f4e1a6"), Color("efeae0"), Color("c99a70"), Color("b7c8ee")][rng.randi() % 6]
	w -= 2.0
	d -= 2.0
	var height := rng.randi_range(1, 2) * FLOOR
	_walls(style, center, w, d, 0.0, height, color, 0.5, 3.4)
	_slab(center, w + 0.2, d + 0.2, 0.0, 0.35, color.darkened(0.45))
	# Tiled gable roof along X.
	var tile: Color = [Color("a5452f"), Color("7c3b2a"), Color("4d5a66")][rng.randi() % 3]
	var hw := Vector3(w / 2 + 0.5, 0, 0)
	var eave := Vector3(0, height, d / 2 + 0.6)
	var ridge := center + Vector3(0, height + d * 0.28, 0)
	for sgn in [1.0, -1.0]:
		var edge := center + Vector3(0, eave.y, eave.z * sgn)
		var a: Vector3 = edge - hw * sgn
		var b: Vector3 = edge + hw * sgn
		core.quad(mats.plain, a, b, ridge + hw * sgn, ridge - hw * sgn, tile)
		core.quad(mats.plain, ridge - hw * sgn, ridge + hw * sgn, b, a, tile.darkened(0.5))
		for i in range(1, 6):
			detail.tube(mats.plain, a.lerp(ridge - hw * sgn, i / 6.0) + Vector3(0, 0.04, 0), b.lerp(ridge + hw * sgn, i / 6.0) + Vector3(0, 0.04, 0), 0.07, 0.07, tile.darkened(0.2), 4)
		var gable := center + Vector3(w / 2 * sgn, height, 0)
		var p0: Vector3 = gable + Vector3(0, 0, d / 2 * sgn)
		var p1: Vector3 = gable - Vector3(0, 0, d / 2 * sgn)
		var p2 := gable + Vector3(0, d * 0.26, 0)
		var n := Vector3(sgn, 0, 0)
		core.tri(mats.plain, [p0, p2, p1], [n, n, n], [Vector2.ZERO, Vector2.ONE, Vector2.RIGHT], color)
	core.box(mats.plain, center + Vector3(w * 0.25, height + d * 0.22, -d * 0.15), Vector3(0.6, 1.4, 0.6), Color(0.6, 0.35, 0.28))
	for side in sides(center, w, d):
		if side[0] not in street:
			continue
		var normal: Vector3 = side[0]
		var along: Vector3 = (side[2] - side[1]).normalized()
		var mid: Vector3 = (side[1] + side[2]) / 2
		_door(mid, normal, along)
		# Porch roof on two posts.
		core.box(mats.plain, mid + normal * 0.8 + Vector3(0, 2.85, 0), along.abs() * 3.2 + normal.abs() * 1.6 + Vector3(0, 0.12, 0), tile)
		for x in [-1.45, 1.45]:
			detail.tube(mats.plain, mid + normal * 1.45 + along * x, mid + normal * 1.45 + along * x + Vector3(0, 2.8, 0), 0.07, 0.07, TRIM, 6)
	return Vector3(w - 0.6, height, d - 0.6)
