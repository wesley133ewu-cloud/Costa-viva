extends Node3D
## Procedural district: 5x5 blocks, avenues, park, gas station, shops and a beach.
## Deterministic (fixed seed), so the map is the same on every run.
## shortcut: everything is loaded at once; add chunk streaming before growing past ~500 m.

const FACADE := preload("res://shaders/facade.gdshader")
const WATER := preload("res://shaders/water.gdshader")
const ROAD_SURFACE := preload("res://shaders/road.gdshader")
const CONCRETE_SURFACE := preload("res://shaders/concrete.gdshader")
const SAND_SURFACE := preload("res://shaders/sand.gdshader")

const BLOCKS := 13
const BLOCK := 80.0
const ROAD := 20.0
const PITCH := BLOCK + ROAD
const HALF := 650.0
const CURB := 0.12
const SPAWN := Vector3(16.2, 0.2, 40.0)
const PARK := Vector2i(1, 2)
const GAS := Vector2i(3, 3)
const SHOPS: Array[String] = ["Padaria Maré Alta", "Mercado Farol", "Lanches do Cais",
	"Farmácia Aurora", "Café Ladeira", "Surf Jangada", "Bar Sete Ondas", "Ótica Mirante"]

var _rng := RandomNumberGenerator.new()
var _solids := StaticBody3D.new()
var _materials := {}
var _batches := {}
var _shop := 0
var _active_chunk: Node3D
var _stream_chunks: Array[Node3D] = []
var _stream_target: Node3D
var _stream_timer := 0.0
var stream_distance := 260.0
const STREAM_CHUNK_HALF := 55.0
## Northern hills, beyond the flat city.
const HILL_END := 1000.0
const HILL_STEP := 10.0


static func district_name(z: float) -> String:
	if z < -HALF:
		return "Morro do Mirante"
	if z > HALF:
		return "Praia do Farol"
	if z > 72.0:
		return "Orla"
	if z > -24.0:
		return "Vila Comercial"
	return "Centro"


func _ready() -> void:
	_rng.seed = 2026
	add_child(_solids)
	_build_ground()
	for i in BLOCKS:
		for j in BLOCKS:
			_begin_stream_chunk(Vector3((i - BLOCKS / 2.0) * PITCH, 0.0, (j - BLOCKS / 2.0) * PITCH), "quadra_%d_%d" % [i, j])
			_build_block(i, j)
			_end_stream_chunk()
	_begin_stream_chunk(Vector3.ZERO, "detalhes_ruas")
	_build_road_paint()
	_build_road_details()
	_end_stream_chunk()
	_begin_stream_chunk(Vector3(0, 0, HALF + 24.0), "praia")
	_build_beach()
	_end_stream_chunk()
	_build_hills()
	_build_bounds()

func configure_streaming(target: Node3D) -> void:
	_stream_target = target
	_update_streaming()

func _begin_stream_chunk(center: Vector3, chunk_name: String) -> void:
	_active_chunk = Node3D.new()
	_active_chunk.name = chunk_name
	_active_chunk.set_meta("stream_center", center)
	add_child(_active_chunk)
	_stream_chunks.append(_active_chunk)
	_batches = {}

func _end_stream_chunk() -> void:
	_flush_batches()
	_active_chunk = null

func _process(delta: float) -> void:
	_stream_timer += delta
	if _stream_timer < 0.15:
		return
	_stream_timer = 0.0
	_update_streaming()

func _update_streaming() -> void:
	if not is_instance_valid(_stream_target):
		return
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(camera):
		return
	# Usa a posição e o enquadramento reais da câmera, não o personagem.
	var camera_position := camera.global_position
	for chunk in _stream_chunks:
		if not is_instance_valid(chunk):
			continue
		var center: Vector3 = chunk.get_meta("stream_center")
		var offset := center - camera_position
		var distance := offset.length()
		if distance - STREAM_CHUNK_HALF * 1.5 > stream_distance:
			chunk.visible = false
			continue
		# Testa centro, cantos e bordas para não cortar objetos nos cantos da tela.
		var in_camera_view := false
		for sx in [-1.0, 0.0, 1.0]:
			for sz in [-1.0, 0.0, 1.0]:
				var sample := center + Vector3(sx * STREAM_CHUNK_HALF, 0.0, sz * STREAM_CHUNK_HALF)
				if camera.is_position_in_frustum(sample):
					in_camera_view = true
					break
			if in_camera_view:
				break
		# Mantém a vizinhança imediata ativa para evitar cortes ao redor da câmera.
		chunk.visible = in_camera_view or distance <= 65.0


func _build_ground() -> void:
	var asphalt := _shader_surface(ROAD_SURFACE, Color(0.2, 0.205, 0.215))
	_box(Vector3(HALF * 2, 1, HALF * 2), Vector3(0, -0.5, 0), asphalt, true)
	# Land outside the playable area, so the map edge does not show a void.
	_box(Vector3(700, 1, 500), Vector3(0, -0.56, HALF - 250), _surface("land", Color(0.34, 0.38, 0.26), 1.0, 0.1))


func _build_block(i: int, j: int) -> void:
	var center := Vector3((i - BLOCKS / 2.0) * PITCH, 0, (j - BLOCKS / 2.0) * PITCH)
	var sidewalk := _shader_surface(CONCRETE_SURFACE, Color(0.58, 0.56, 0.52))
	_box(Vector3(BLOCK, CURB, BLOCK), center + Vector3(0, CURB / 2, 0), sidewalk, true)
	_build_street_furniture(center)

	if Vector2i(i, j) == PARK:
		_build_park(center)
		return
	if Vector2i(i, j) == GAS:
		_build_gas_station(center)
		return
	for dx in [-7.5, 7.5]:
		for dz in [-7.5, 7.5]:
			_build_building(center + Vector3(dx, CURB, dz), j, dz > 0)


func _build_building(base: Vector3, row: int, faces_south: bool) -> void:
	var palette: Array
	var height: float
	var cell := Vector2(2.4, 3.2)
	var ratio := Vector2(0.6, 0.55)
	if row <= 1:
		palette = [Color("7d8b99"), Color("b9bec4"), Color("4c5a6a"), Color("c8b9a6")]
		height = _rng.randi_range(6, 16) * 3.2
		cell = Vector2(2.0, 3.2)
		ratio = Vector2(0.84, 0.72)
	elif row <= 3:
		palette = [Color("b5654a"), Color("d9c7a3"), Color("8a9a80"), Color("c98d5a")]
		height = _rng.randi_range(2, 5) * 3.2
	else:
		palette = [Color("e9b9a0"), Color("9fc7c4"), Color("f0dfa8"), Color("e8e4da")]
		height = _rng.randi_range(1, 3) * 3.2
	var color: Color = palette[_rng.randi() % palette.size()]
	var width := _rng.randf_range(12.0, 14.0)
	var depth := _rng.randf_range(12.0, 14.0)
	_box(Vector3(width, height, depth), base + Vector3(0, height / 2, 0),
		_facade(color, cell, ratio), true)

	var trim := _flat(color.darkened(0.3), 0.8)
	_box(Vector3(width + 0.4, 0.5, depth + 0.4), base + Vector3(0, height + 0.25, 0), trim)
	_box(Vector3(3, 1.4, 2.4), base + Vector3(_rng.randf_range(-3, 3), height + 1.2, 0),
		_flat(Color(0.45, 0.45, 0.47), 0.6))

	# Cantos, platibanda e pingadeiras dão escala e profundidade às fachadas.
	var edge_material := _flat(color.lightened(0.13), 0.78)
	var pilaster := BoxMesh.new()
	pilaster.size = Vector3(0.16, height, 0.18)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add("facade_pilaster", pilaster, edge_material,
				Transform3D(Basis(), base + Vector3(sx * (width / 2.0 - 0.12), height / 2.0, sz * (depth / 2.0 - 0.1))))
	var cornice := BoxMesh.new()
	cornice.size = Vector3(width + 0.55, 0.18, depth + 0.55)
	_add("building_cornice", cornice, trim, Transform3D(Basis(), base + Vector3(0, height + 0.55, 0)))
	_build_rooftop_details(base, width, depth, height, color)

	# Sacadas estreitas em alguns prédios residenciais, com guarda-corpo metálico.
	if row <= 1 and height >= 9.0:
		var balcony_floor := BoxMesh.new()
		balcony_floor.size = Vector3(2.1, 0.12, 0.72)
		var balcony_rail := BoxMesh.new()
		balcony_rail.size = Vector3(2.0, 0.62, 0.07)
		var balcony_metal := _flat(Color(0.12, 0.15, 0.17), 0.48)
		for level in range(1, int(height / 3.2)):
			var balcony_y := float(level) * 3.2 + 1.0
			var balcony_at := base + Vector3(0, balcony_y, depth / 2.0 + 0.34)
			_add("balcony_floor", balcony_floor, edge_material, Transform3D(Basis(), balcony_at))
			_add("balcony_rail", balcony_rail, balcony_metal, Transform3D(Basis(), balcony_at + Vector3(0, 0.36, -0.31)))
	# Tubulação externa discreta, presente em prédios mais altos.
	if height >= 12.0:
		var drain := CylinderMesh.new()
		drain.top_radius = 0.045
		drain.bottom_radius = 0.055
		drain.height = height
		drain.radial_segments = 8
		_add("building_drainpipe", drain, edge_material,
			Transform3D(Basis(), base + Vector3(-width / 2.0 + 0.28, height / 2.0, depth / 2.0 + 0.08)))

	if row >= 2 and faces_south:
		var front := base + Vector3(0, 0, depth / 2)
		var awning := _flat([Color("b8332b"), Color("1f6f5c"), Color("26476e")][_shop % 3], 0.7)
		_box(Vector3(width * 0.8, 0.15, 1.2), front + Vector3(0, 2.75, 0.6), awning)
		_sign(SHOPS[_shop % SHOPS.size()], front + Vector3(0, 3.25, 0.25))
		_shop += 1


## Silhuetas de telhado e equipamentos urbanos, com formas facetadas da era PS2.
func _build_rooftop_details(base: Vector3, width: float, depth: float, height: float, wall_color: Color) -> void:
	var roof_y := height + 0.68
	var dark_metal := _flat(Color(0.19, 0.2, 0.19), 0.82)
	var concrete := _flat(wall_color.lightened(0.18), 0.92)
	# Caixas de ar-condicionado externas, comuns nas fachadas costeiras.
	if _rng.randf() < 0.72:
		var ac := BoxMesh.new()
		ac.size = Vector3(1.15, 0.72, 0.72)
		_add("rooftop_ac", ac, _flat(Color(0.72, 0.7, 0.64), 0.86),
			Transform3D(Basis(), base + Vector3(_rng.randf_range(-width * 0.28, width * 0.28), roof_y + 0.36, -depth * 0.2)))
	# Reservatório cilíndrico com base e tampa, marca visual forte da cidade brasileira.
	if _rng.randf() < 0.48:
		var tank_base := CylinderMesh.new()
		tank_base.top_radius = 0.62
		tank_base.bottom_radius = 0.62
		tank_base.height = 0.14
		tank_base.radial_segments = 10
		var tank := CylinderMesh.new()
		tank.top_radius = 0.58
		tank.bottom_radius = 0.58
		tank.height = 1.35
		tank.radial_segments = 10
		var lid := CylinderMesh.new()
		lid.top_radius = 0.61
		lid.bottom_radius = 0.61
		lid.height = 0.12
		lid.radial_segments = 10
		var tank_at := base + Vector3(_rng.randf_range(-width * 0.25, width * 0.25), roof_y, _rng.randf_range(-depth * 0.2, depth * 0.2))
		var tank_color := _flat([Color("d7d0b8"), Color("9fae9b"), Color("b8c5c5")][_rng.randi_range(0, 2)], 0.72)
		_add("water_tank_base", tank_base, dark_metal, Transform3D(Basis(), tank_at + Vector3(0, 0.07, 0)))
		_add("water_tank", tank, tank_color, Transform3D(Basis(), tank_at + Vector3(0, 0.82, 0)))
		_add("water_tank_lid", lid, concrete, Transform3D(Basis(), tank_at + Vector3(0, 1.55, 0)))
	# Antenas simples e mastros recortam o horizonte.
	if _rng.randf() < 0.38:
		var mast := CylinderMesh.new()
		mast.top_radius = 0.025
		mast.bottom_radius = 0.04
		mast.height = 2.8
		mast.radial_segments = 6
		var mast_at := base + Vector3(_rng.randf_range(-width * 0.3, width * 0.3), roof_y + 1.4, _rng.randf_range(-depth * 0.3, depth * 0.3))
		_add("roof_antenna", mast, dark_metal, Transform3D(Basis(), mast_at))
		var crossbar := BoxMesh.new()
		crossbar.size = Vector3(0.9, 0.045, 0.045)
		_add("roof_antenna_crossbar", crossbar, dark_metal, Transform3D(Basis(), mast_at + Vector3(0, 0.72, 0)))


func _build_park(center: Vector3) -> void:
	var grass := _surface("grass", Color(0.25, 0.42, 0.16), 0.95, 0.5)
	var path := _shader_surface(CONCRETE_SURFACE, Color(0.68, 0.62, 0.52))
	_box(Vector3(30, 0.02, 30), center + Vector3(0, CURB + 0.01, 0), grass)
	_box(Vector3(30, 0.02, 3), center + Vector3(0, CURB + 0.02, 0), path)
	_box(Vector3(3, 0.02, 30), center + Vector3(0, CURB + 0.025, 0), path)
	for x in [-11.0, -6.0, 6.0, 11.0]:
		for z in [-11.0, -6.0, 6.0, 11.0]:
			if _rng.randf() < 0.75:
				_tree(center + Vector3(x + _rng.randf_range(-1, 1), CURB, z + _rng.randf_range(-1, 1)))
	var wood := _flat(Color(0.42, 0.25, 0.13), 0.7)
	for x in [-8.0, -4.0, 4.0, 8.0]:
		var at: Vector3 = center + Vector3(x, CURB, 2.2)
		_box(Vector3(2, 0.1, 0.6), at + Vector3(0, 0.45, 0), wood, true)
		_box(Vector3(2, 0.5, 0.08), at + Vector3(0, 0.8, 0.3), wood)
		_box(Vector3(1.8, 0.45, 0.1), at + Vector3(0, 0.22, 0), _flat(Color(0.1, 0.1, 0.1), 0.5))


func _build_gas_station(center: Vector3) -> void:
	var white := _flat(Color(0.93, 0.93, 0.9), 0.4)
	var brand := _flat(Color(0.95, 0.45, 0.05), 0.35)
	_box(Vector3(20, 0.6, 12), center + Vector3(0, 5.3, 4), white)
	_box(Vector3(20.2, 0.25, 12.2), center + Vector3(0, 5.0, 4), brand)
	for x in [-8.0, 8.0]:
		_box(Vector3(0.4, 5, 0.4), center + Vector3(x, 2.5, 4), white, true)
	for x in [-4.0, 4.0]:
		_box(Vector3(4, 0.2, 1.4), center + Vector3(x, CURB + 0.1, 4), _flat(Color(0.5, 0.5, 0.5), 0.8))
		_box(Vector3(0.9, 1.7, 0.6), center + Vector3(x, CURB + 1.05, 4), brand, true)
		_box(Vector3(0.6, 0.45, 0.65), center + Vector3(x, CURB + 1.45, 4), _flat(Color(0.05, 0.08, 0.1), 0.1))
	_box(Vector3(16, 3.6, 7), center + Vector3(0, CURB + 1.8, -10),
		_facade(Color("d8d2c4"), Vector2(2.6, 3.4), Vector2(0.8, 0.7)), true)
	_sign("Posto Maré", center + Vector3(0, 4.3, -6.3))


func _build_street_furniture(center: Vector3) -> void:
	var metal := _flat(Color(0.12, 0.13, 0.15), 0.45)
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(1.0, 0.83, 0.52)
	lamp.roughness = 0.25
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.58, 0.22)
	lamp.emission_energy_multiplier = 2.0
	var pole := CylinderMesh.new()
	pole.top_radius = 0.065
	pole.bottom_radius = 0.12
	pole.height = 5.0
	pole.radial_segments = 12
	var base_ring := CylinderMesh.new()
	base_ring.top_radius = 0.19
	base_ring.bottom_radius = 0.22
	base_ring.height = 0.22
	base_ring.radial_segments = 12
	var arm := BoxMesh.new()
	arm.size = Vector3(0.85, 0.09, 0.11)
	var head := BoxMesh.new()
	head.size = Vector3(0.58, 0.16, 0.34)
	var diffuser := BoxMesh.new()
	diffuser.size = Vector3(0.43, 0.035, 0.23)
	var edge := BLOCK / 2 - 0.7

	# Banco urbano compacto em cada quadra.
	var bench_wood := _flat(Color(0.38, 0.22, 0.12), 0.78)
	var bench_metal := _flat(Color(0.12, 0.14, 0.16), 0.5)
	var bench_at: Vector3 = center + Vector3(0, CURB, edge - 2.0)
	_box(Vector3(2.0, 0.12, 0.58), bench_at + Vector3(0, 0.48, 0), bench_wood)
	_box(Vector3(2.0, 0.55, 0.12), bench_at + Vector3(0, 0.79, 0.23), bench_wood)
	for leg_x in [-0.78, 0.78]:
		_box(Vector3(0.12, 0.46, 0.12), bench_at + Vector3(leg_x, 0.23, 0), bench_metal)
	for along in [-12.0, 12.0]:
		for at in [Vector3(along, 0, -edge), Vector3(along, 0, edge),
				Vector3(-edge, 0, along), Vector3(edge, 0, along)]:
			var base: Vector3 = center + at + Vector3(0, CURB, 0)
			_add("lamp_base_ring", base_ring, metal, Transform3D(Basis(), base + Vector3(0, 0.18, 0)))
			_add("pole", pole, metal, Transform3D(Basis(), base + Vector3(0, 2.5, 0)))
			_add("lamp_arm", arm, metal, Transform3D(Basis(), base + Vector3(0.34, 4.92, 0)))
			_add("lamp", head, metal, Transform3D(Basis(), base + Vector3(0.68, 4.91, 0)))
			_add("lamp_diffuser", diffuser, lamp, Transform3D(Basis(), base + Vector3(0.68, 4.81, 0)))
			_collider(Vector3(0.22, 5, 0.22), base + Vector3(0, 2.5, 0))
			# Duas luzes suaves por quadra para manter o custo baixo no celular.
			if at.x == -edge and (along == -12.0 or along == 12.0):
				var glow := OmniLight3D.new()
				glow.position = base + Vector3(0, 4.8, 0)
				glow.light_color = Color(1.0, 0.72, 0.42)
				glow.light_energy = 0.65
				glow.omni_range = 8.0
				glow.shadow_enabled = false
				if _active_chunk != null:
					_active_chunk.add_child(glow)
				else:
					add_child(glow)
	for along in [-4.0, 4.0]:
		_tree(center + Vector3(along, CURB, -edge))
		_tree(center + Vector3(-edge, CURB, along))

	# Lixeiras simples nas calçadas, com poucas peças e sem física extra.
	var bin_body := CylinderMesh.new()
	bin_body.top_radius = 0.28
	bin_body.bottom_radius = 0.32
	bin_body.height = 0.85
	bin_body.radial_segments = 8
	var bin_lid := CylinderMesh.new()
	bin_lid.top_radius = 0.34
	bin_lid.bottom_radius = 0.34
	bin_lid.height = 0.08
	bin_lid.radial_segments = 8
	var bin_material := _flat(Color(0.12, 0.22, 0.19), 0.8)
	var lid_material := _flat(Color(0.08, 0.1, 0.1), 0.65)
	for side in [-1.0, 1.0]:
		var bin_at: Vector3 = center + Vector3(side * (edge - 2.0), CURB, 0)
		_add("street_bin", bin_body, bin_material, Transform3D(Basis(), bin_at + Vector3(0, 0.43, 0)))
		_add("street_bin_lid", bin_lid, lid_material, Transform3D(Basis(), bin_at + Vector3(0, 0.9, 0)))

	# Placas de trânsito decorativas nos cruzamentos.
	var sign_post := CylinderMesh.new()
	sign_post.top_radius = 0.045
	sign_post.bottom_radius = 0.06
	sign_post.height = 2.0
	sign_post.radial_segments = 8
	var sign_face := CylinderMesh.new()
	sign_face.top_radius = 0.36
	sign_face.bottom_radius = 0.36
	sign_face.height = 0.09
	sign_face.radial_segments = 8
	var sign_red := _flat(Color(0.78, 0.12, 0.1), 0.5)
	var sign_white := _flat(Color(0.95, 0.92, 0.84), 0.55)
	var face_turn := Basis(Vector3.RIGHT, PI / 2.0)
	for sign_x in [-1.0, 1.0]:
		var sign_at: Vector3 = center + Vector3(sign_x * (edge - 1.0), CURB, -edge + 1.5)
		_add("traffic_sign_post", sign_post, metal, Transform3D(Basis(), sign_at + Vector3(0, 1.0, 0)))
		_add("traffic_sign_face", sign_face, sign_red, Transform3D(face_turn, sign_at + Vector3(0, 1.85, 0)))
		_add("traffic_sign_center", sign_face, sign_white, Transform3D(face_turn.scaled(Vector3(0.72, 0.72, 0.72)), sign_at + Vector3(0, 1.85, -0.055)))

	# Hidrantes pequenos nas calçadas, afastados das lixeiras.
	var hydrant_body := CylinderMesh.new()
	hydrant_body.top_radius = 0.19
	hydrant_body.bottom_radius = 0.23
	hydrant_body.height = 0.62
	hydrant_body.radial_segments = 8
	var hydrant_cap := CylinderMesh.new()
	hydrant_cap.top_radius = 0.23
	hydrant_cap.bottom_radius = 0.19
	hydrant_cap.height = 0.12
	hydrant_cap.radial_segments = 8
	var hydrant_red := _flat(Color(0.72, 0.09, 0.07), 0.55)
	for hydrant_side in [-1.0, 1.0]:
		var hydrant_at: Vector3 = center + Vector3(hydrant_side * (edge - 2.0), CURB, 6.0)
		_add("hydrant_body", hydrant_body, hydrant_red, Transform3D(Basis(), hydrant_at + Vector3(0, 0.31, 0)))
		_add("hydrant_cap", hydrant_cap, hydrant_red, Transform3D(Basis(), hydrant_at + Vector3(0, 0.68, 0)))

	# Semáforos compactos nos cantos dos cruzamentos.
	var signal_pole := CylinderMesh.new()
	signal_pole.top_radius = 0.045
	signal_pole.bottom_radius = 0.06
	signal_pole.height = 2.8
	signal_pole.radial_segments = 8
	var signal_box := BoxMesh.new()
	signal_box.size = Vector3(0.34, 0.92, 0.24)
	var signal_lamp := SphereMesh.new()
	signal_lamp.radius = 0.105
	signal_lamp.height = 0.21
	signal_lamp.radial_segments = 8
	signal_lamp.rings = 4
	var signal_dark := _flat(Color(0.07, 0.08, 0.09), 0.7)
	var signal_red := _flat(Color(0.9, 0.08, 0.06), 0.45)
	var signal_yellow := _flat(Color(0.95, 0.62, 0.06), 0.45)
	var signal_green := _flat(Color(0.08, 0.62, 0.18), 0.45)
	for signal_side in [-1.0, 1.0]:
		var signal_at: Vector3 = center + Vector3(signal_side * (edge - 0.7), CURB, edge - 0.7)
		_add("signal_pole", signal_pole, metal, Transform3D(Basis(), signal_at + Vector3(0, 1.4, 0)))
		_add("signal_housing", signal_box, signal_dark, Transform3D(Basis(), signal_at + Vector3(0, 2.55, 0)))
		_add("signal_red_lamp", signal_lamp, signal_red, Transform3D(Basis(), signal_at + Vector3(0, 2.84, 0.13)))
		_add("signal_yellow_lamp", signal_lamp, signal_yellow, Transform3D(Basis(), signal_at + Vector3(0, 2.55, 0.13)))
		_add("signal_green_lamp", signal_lamp, signal_green, Transform3D(Basis(), signal_at + Vector3(0, 2.26, 0.13)))


func _tree(base: Vector3) -> void:
	var bark := _flat(Color(0.27, 0.17, 0.1), 0.94)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.14
	trunk.bottom_radius = 0.24
	trunk.height = 3.4
	trunk.radial_segments = 12
	_add("tree_trunk", trunk, bark, Transform3D(Basis(), base + Vector3(0, 1.7, 0)))
	_collider(Vector3(0.38, 3.4, 0.38), base + Vector3(0, 1.7, 0))

	# Camadas de copa facetadas, sem o aspecto de bolas repetidas.
	var canopy := CylinderMesh.new()
	canopy.top_radius = 0.08
	canopy.bottom_radius = 1.0
	canopy.height = 1.55
	canopy.radial_segments = 9
	var leaves := _surface("leaves", Color(0.16, 0.34, 0.13), 0.96, 0.7)
	for layer in 3:
		var scale := 1.0 - float(layer) * 0.19
		var mesh := canopy.duplicate() as CylinderMesh
		mesh.top_radius = 0.08 * scale
		mesh.bottom_radius = 1.0 * scale
		mesh.height = 1.65 * scale
		_add("tree_canopy_%d" % layer, mesh, leaves,
			Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)), base + Vector3(0, 3.15 + layer * 0.88, 0)))
	# Pequenos galhos visíveis junto ao tronco.
	var branch := CylinderMesh.new()
	branch.top_radius = 0.045
	branch.bottom_radius = 0.075
	branch.height = 0.9
	branch.radial_segments = 8
	for side in [-1.0, 1.0]:
		var tilt := Basis(Vector3.FORWARD, side * 0.72)
		_add("tree_branch", branch, bark,
			Transform3D(tilt, base + Vector3(side * 0.35, 2.25, 0)))


func _palm(base: Vector3) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.14
	trunk.bottom_radius = 0.24
	trunk.height = 5.5
	trunk.radial_segments = 8
	_add("palm_trunk", trunk, _flat(Color(0.45, 0.34, 0.22), 0.95), Transform3D(Basis(), base + Vector3(0, 2.75, 0)))
	_collider(Vector3(0.4, 5.5, 0.4), base + Vector3(0, 2.75, 0))
	var frond := SphereMesh.new()
	frond.radius = 1.0
	frond.height = 2.0
	frond.radial_segments = 8
	frond.rings = 4
	var green := _flat(Color(0.16, 0.45, 0.14), 0.8)
	for k in 7:
		var turn := Basis(Vector3.UP, TAU * k / 7.0) * Basis(Vector3.RIGHT, -0.35)
		var shape := turn * Basis.from_scale(Vector3(0.35, 0.07, 1.6))
		_add("frond", frond, green, Transform3D(shape, base + Vector3(0, 5.5, 0) + turn * Vector3(0, 0, -1.4)))


func _build_road_paint() -> void:
	var dash := BoxMesh.new()
	dash.size = Vector3(0.18, 0.01, 2.5)
	var stripe := BoxMesh.new()
	stripe.size = Vector3(0.55, 0.01, 2.6)
	var yellow := _flat(Color(0.95, 0.72, 0.1), 0.7)
	var white := _flat(Color(0.88, 0.88, 0.85), 0.7)
	var quarter := Basis(Vector3.UP, PI / 2)
	for k in BLOCKS + 1:
		var road := (k - BLOCKS / 2.0) * PITCH
		for b in BLOCKS:
			var mid := (b - BLOCKS / 2.0) * PITCH
			for s in range(-12, 13, 5):
				_add("dash", dash, yellow, Transform3D(Basis(), Vector3(road, 0.006, mid + s)))
				_add("dash", dash, yellow, Transform3D(quarter, Vector3(mid + s, 0.006, road)))
			for end in [-BLOCK / 2 + 1.8, BLOCK / 2 - 1.8]:
				for s in range(-5, 6):
					_add("stripe", stripe, white, Transform3D(Basis(), Vector3(road + s, 0.008, mid + end)))
					_add("stripe", stripe, white, Transform3D(quarter, Vector3(mid + end, 0.008, road + s)))


func _build_road_details() -> void:
	# Tampas metálicas e grelhas de drenagem, integradas ao asfalto.
	var cover := CylinderMesh.new()
	cover.top_radius = 0.48
	cover.bottom_radius = 0.48
	cover.height = 0.035
	cover.radial_segments = 24
	var rim := CylinderMesh.new()
	rim.top_radius = 0.54
	rim.bottom_radius = 0.54
	rim.height = 0.045
	rim.radial_segments = 24
	var iron := _flat(Color(0.16, 0.18, 0.19), 0.34)
	var iron_edge := _flat(Color(0.28, 0.3, 0.3), 0.42)
	var slot := BoxMesh.new()
	slot.size = Vector3(0.055, 0.012, 0.58)
	var grate := BoxMesh.new()
	grate.size = Vector3(0.95, 0.025, 0.22)
	for i in range(-2, 3):
		for j in range(-2, 3):
			if (i + j) % 2 == 0:
				var at := Vector3(float(i) * PITCH + 3.2, 0.018, float(j) * PITCH + 2.4)
				_add("manhole_rim", rim, iron_edge, Transform3D(Basis(), at))
				_add("manhole_cover", cover, iron, Transform3D(Basis(), at + Vector3(0, 0.025, 0)))
				for k in range(-2, 3):
					_add("manhole_slot", slot, iron_edge,
						Transform3D(Basis(), at + Vector3(0, 0.052, float(k) * 0.13)))
	for block_index in range(BLOCKS + 1):
		var road_edge := (float(block_index) - BLOCKS / 2.0) * PITCH
		for along in range(-108, 109, 24):
			for side in [-1.0, 1.0]:
				var drain_at := Vector3(road_edge + side * 5.05, 0.018, float(along))
				_add("storm_drain", grate, iron, Transform3D(Basis(), drain_at))


func _build_beach() -> void:
	var promenade := _shader_surface(CONCRETE_SURFACE, Color(0.72, 0.68, 0.59))
	var sand := _shader_surface(SAND_SURFACE, Color(0.78, 0.64, 0.44))
	_box(Vector3(HALF * 2, CURB + 1, 8), Vector3(0, CURB - (CURB + 1) / 2, HALF + 4), promenade, true)
	_box(Vector3(700, 1, 28), Vector3(0, -0.5, HALF + 22), sand, true)
	var sea := PlaneMesh.new()
	sea.size = Vector2(700, 300)
	var water := ShaderMaterial.new()
	water.shader = WATER
	sea.material = water
	var instance := MeshInstance3D.new()
	instance.mesh = sea
	instance.position = Vector3(0, -0.02, HALF + 280.0)
	if _active_chunk != null:
		_active_chunk.add_child(instance)
	else:
		if _active_chunk != null:
			_active_chunk.add_child(instance)
		else:
			add_child(instance)
	for x in range(-114, 115, 12):
		_palm(Vector3(x, CURB, HALF + 6.5))
	var umbrella := CylinderMesh.new()
	umbrella.top_radius = 0.05
	umbrella.bottom_radius = 1.5
	umbrella.height = 0.5
	umbrella.radial_segments = 10
	for x in range(-105, 106, 15):
		var at: Vector3 = Vector3(x + _rng.randf_range(-3, 3), 0, _rng.randf_range(138, 148))
		_box(Vector3(0.08, 2.1, 0.08), at + Vector3(0, 1.05, 0), _flat(Color.WHITE, 0.5))
		var cloth := [Color("e0483a"), Color("2d7fc1"), Color("f2b01e")][_rng.randi() % 3] as Color
		_add("umbrella" + cloth.to_html(), umbrella, _flat(cloth, 0.7), Transform3D(Basis(), at + Vector3(0, 2.2, 0)))
		_box(Vector3(0.9, 0.03, 1.9), at + Vector3(1.2, 0.02, 0), _flat(cloth.lightened(0.3), 0.9))


## Ground height north of the city: flat behind the last block, then rolling hills.
static func hill_height(x: float, z: float) -> float:
	var depth := -HALF - z
	return smoothstep(40.0, 260.0, depth) * (26.0 + 12.0 * sin(x * 0.011) + 7.0 * cos(x * 0.027 + depth * 0.019))


static func _hill_road(z: float) -> float:
	return 120.0 * sin((-HALF - z) * 0.018)


func _build_hills() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := int(HALF * 2.0 / HILL_STEP)
	var rows := int((HILL_END - HALF) / HILL_STEP)
	for row in rows + 1:
		var z := -HALF - row * HILL_STEP
		for column in columns + 1:
			var x := -HALF + column * HILL_STEP
			var on_road := absf(x - _hill_road(z)) < 9.0
			surface.set_color(Color(0.22, 0.22, 0.23) if on_road else
				Color(0.33, 0.4, 0.2).lerp(Color(0.5, 0.4, 0.27), clampf(hill_height(x, z) / 45.0, 0.0, 1.0)))
			surface.add_vertex(Vector3(x, hill_height(x, z), z))
	for row in rows:
		for column in columns:
			var a := row * (columns + 1) + column
			var b := a + columns + 1
			for index in [a, b, a + 1, a + 1, b, b + 1]:
				surface.add_index(index)
	surface.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	surface.set_material(material)
	var mesh := surface.commit()
	var ground := MeshInstance3D.new()
	ground.mesh = mesh
	add_child(ground)
	var collider := CollisionShape3D.new()
	collider.shape = mesh.create_trimesh_shape()
	_solids.add_child(collider)

	var colors := [Color("e9b9a0"), Color("9fc7c4"), Color("f0dfa8"), Color("c98d5a")]
	for i in 60:
		var at := Vector3(_rng.randf_range(-600, 600), 0, _rng.randf_range(-HILL_END + 30, -HALF - 90))
		if absf(at.x - _hill_road(at.z)) < 22.0 or (at - Vector3(0, 0, -760)).length() < 25.0:
			continue
		var height := _rng.randi_range(1, 2) * 3.2
		at.y = hill_height(at.x, at.z)
		# The walls reach 4 m below the floor so no house floats on a slope.
		_box(Vector3(9, height + 4.0, 8), at + Vector3(0, (height - 4.0) / 2.0, 0),
			_facade(colors[i % colors.size()], Vector2(2.4, 3.2), Vector2(0.6, 0.55)), true)
		_box(Vector3(9.6, 0.4, 8.6), at + Vector3(0, height + 0.2, 0), _flat(Color("8c4a36"), 0.9))
	_sign("Mirante da Ladeira", Vector3(10, hill_height(10, -775) + 4.0, -775))


func _build_bounds() -> void:
	var south := HALF + 162.0
	var length := HILL_END + south
	var mid_z := (south - HILL_END) / 2.0
	_collider(Vector3(1, 140, length), Vector3(-HALF - 0.5, 70, mid_z))
	_collider(Vector3(1, 140, length), Vector3(HALF + 0.5, 70, mid_z))
	_collider(Vector3(HALF * 2, 140, 1), Vector3(0, 70, -HILL_END - 0.5))
	_collider(Vector3(HALF * 2, 20, 1), Vector3(0, 10, south))


func _box(size: Vector3, at: Vector3, material: Material, solid := false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	if _active_chunk != null:
		_active_chunk.add_child(instance)
	else:
		add_child(instance)
	if solid:
		_collider(size, at)


func _collider(size: Vector3, at: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	_solids.add_child(collider)


func _sign(text: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 0.0065
	label.outline_size = 24
	label.modulate = Color(1.0, 0.95, 0.82)
	label.position = at
	if _active_chunk != null:
		_active_chunk.add_child(label)
	else:
		add_child(label)


## Repeated props are batched: one draw call per key instead of one per object.
func _add(key: String, mesh: Mesh, material: Material, xform: Transform3D) -> void:
	if not _batches.has(key):
		(mesh as PrimitiveMesh).material = material
		_batches[key] = {"mesh": mesh, "transforms": []}
	_batches[key]["transforms"].append(xform)


func _flush_batches() -> void:
	for key in _batches:
		var transforms: Array = _batches[key]["transforms"]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = _batches[key]["mesh"]
		multimesh.instance_count = transforms.size()
		for n in transforms.size():
			multimesh.set_instance_transform(n, transforms[n])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		if _active_chunk != null:
			_active_chunk.add_child(instance)
		else:
			add_child(instance)


func _flat(color: Color, roughness: float) -> StandardMaterial3D:
	var key := "flat%s%s" % [color.to_html(), roughness]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.albedo_texture = _detail_texture()
		material.roughness = roughness
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3.ONE * 0.42
		material.metallic = 0.04 if roughness < 0.6 else 0.0
		_materials[key] = material
	return _materials[key]


func _detail_texture() -> NoiseTexture2D:
	if not _materials.has("shared_detail_texture"):
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		noise.frequency = 0.32
		noise.fractal_octaves = 4
		noise.fractal_gain = 0.48
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.68, 0.68, 0.68))
		ramp.set_color(1, Color(1.16, 1.16, 1.16))
		var texture := NoiseTexture2D.new()
		texture.width = 512
		texture.height = 512
		texture.seamless = true
		texture.noise = noise
		texture.color_ramp = ramp
		_materials["shared_detail_texture"] = texture
	return _materials["shared_detail_texture"]


## Flat color plus generated grain, mapped in world space so it never stretches.

func _shader_surface(shader: Shader, color: Color) -> ShaderMaterial:
	var key := "shader_surface_%s" % shader.resource_path
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = shader
		if shader == ROAD_SURFACE:
			material.set_shader_parameter("asphalt_color", color)
		elif shader == CONCRETE_SURFACE:
			material.set_shader_parameter("concrete_color", color)
		elif shader == SAND_SURFACE:
			material.set_shader_parameter("sand_color", color)
		_materials[key] = material
	return _materials[key]

func _surface(key: String, color: Color, roughness: float, scale_uv: float) -> StandardMaterial3D:
	if not _materials.has(key):
		var noise := FastNoiseLite.new()
		noise.frequency = 0.08
		noise.fractal_octaves = 4
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.7, 0.7, 0.7))
		ramp.set_color(1, Color(1.15, 1.15, 1.15))
		var texture := NoiseTexture2D.new()
		texture.width = 256
		texture.height = 256
		texture.seamless = true
		texture.noise = noise
		texture.color_ramp = ramp
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.albedo_texture = texture
		material.roughness = roughness
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3.ONE * scale_uv
		_materials[key] = material
	return _materials[key]


func _facade(color: Color, cell: Vector2, ratio: Vector2) -> ShaderMaterial:
	var key := "facade%s%s%s" % [color.to_html(), cell, ratio]
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = FACADE
		material.set_shader_parameter("wall_color", color)
		material.set_shader_parameter("cell", cell)
		material.set_shader_parameter("window_ratio", ratio)
		_materials[key] = material
	return _materials[key]
