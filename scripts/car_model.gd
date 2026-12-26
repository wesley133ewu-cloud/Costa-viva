extends RefCounted
## The full model of a car the player uses, with tuning applied: separate wheels, glass and paint.

const PAINTS: Array[Color] = [Color.WHITE, Color("c4202a"), Color("1f4fc4"), Color("101012"), Color("e8e8e4"),
	Color("f2b20f"), Color("16803c"), Color("7a2bb8"), Color("ee6a12"), Color("e8519a")]
const RIMS: Array[Color] = [Color.WHITE, Color("d9b23c"), Color("2a2a2e"), Color("c4202a"), Color("3aa0e8")]
const NEONS: Array[Color] = [Color.BLACK, Color("22e6ff"), Color("ff2bd6"), Color("3cff5a"), Color("ff6a1a")]
# Option key, label and value names. Index 0 is always the factory setting.
const OPTIONS := [
	["paint", "Pintura", ["Original", "Vermelho", "Azul", "Preto", "Branco", "Amarelo", "Verde", "Roxo", "Laranja", "Rosa"]],
	["rims", "Cor dos aros", ["Original", "Dourado", "Preto", "Vermelho", "Azul"]],
	["wheels", "Rodas", ["Original", "Aro grande", "Aro largo", "Aro pequeno"]],
	["height", "Suspensão", ["Original", "Rebaixada", "Muito rebaixada", "Alta"]],
	["neon", "Neon", ["Desligado", "Ciano", "Rosa", "Verde", "Laranja"]],
	["tint", "Insulfilm", ["Original", "Médio", "Escuro"]],
	["bumper", "Para-choques", ["Original", "Esportivo", "Reforçado"]],
	["spoiler", "Aerofólio", ["Sem", "Baixo", "Alto"]],
	["engine", "Motor", ["Original", "Nível 1", "Nível 2", "Nível 3"]],
	["handling", "Freios e direção", ["Original", "Nível 1", "Nível 2", "Nível 3"]],
]
const PAINT_SHADER := "shader_type spatial;
uniform sampler2D skin : source_color;
uniform vec3 paint : source_color;
void fragment() {
	vec4 base = texture(skin, UV);
	float light = dot(base.rgb, vec3(0.3, 0.6, 0.1));
	ALBEDO = paint * (0.35 + light * 1.3);
	ROUGHNESS = 0.45;
}"


static var _marks: Texture2D


## Soot and scraped patches that grow with damage 0..100.
static func scratch(root: Node3D, damage: float) -> void:
	var overlay: StandardMaterial3D = null
	if damage > 0.0:
		if _marks == null:
			var noise := FastNoiseLite.new()
			noise.frequency = 0.05
			var ramp := Gradient.new()
			ramp.offsets = [0.58, 0.74]
			ramp.colors = [Color(0, 0, 0, 0), Color(0.1, 0.08, 0.06, 0.85)]
			var texture := NoiseTexture2D.new()
			texture.width = 128
			texture.height = 128
			texture.seamless = true
			texture.noise = noise
			texture.color_ramp = ramp
			_marks = texture
		overlay = StandardMaterial3D.new()
		overlay.albedo_texture = _marks
		overlay.albedo_color = Color(1, 1, 1, clampf(damage / 70.0, 0.15, 1.0))
		overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		overlay.uv1_triplanar = true
		overlay.uv1_scale = Vector3.ONE * 0.7
		overlay.roughness = 1.0
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not mesh.has_meta("extra"):
			mesh.material_overlay = overlay


static func value(tune: Dictionary, key: String) -> int:
	for option in OPTIONS:
		if option[0] == key:
			return clampi(int(tune.get(key, 0)), 0, option[2].size() - 1)
	return 0


static func build(car: String, tune: Dictionary) -> Node3D:
	var root := Node3D.new()
	var model: Node3D = (load("res://assets/models/rally/%s.glb" % car) as PackedScene).instantiate()
	var box := AABB()
	var wheels: Array[Node3D] = []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.name.begins_with("Interior") or mesh.name.begins_with("Shadow"):
			mesh.visible = false
			continue
		var at := Transform3D.IDENTITY
		var node: Node3D = mesh
		while node != model:
			at = node.transform * at
			node = node.get_parent()
		var part := at * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	var body := Node3D.new()
	for child in model.get_children():
		if String(child.name).begins_with("Wheel"):
			wheels.append(child)
		else:
			model.remove_child(child)
			child.owner = null # It was the scene root, which is no longer above it.
			body.add_child(child)
	model.add_child(body)
	model.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z)
	root.add_child(model)
	root.set_meta("car", car)
	root.set_meta("wheels", wheels)
	root.set_meta("size", box.size)
	root.set_meta("body", body)
	apply(root, tune)
	return root


static func apply(root: Node3D, tune: Dictionary) -> void:
	var size: Vector3 = root.get_meta("size")
	var body: Node3D = root.get_meta("body")
	var paint: Color = PAINTS[value(tune, "paint")]
	var rim: Color = RIMS[value(tune, "rims")]
	var tint: float = [0.0, 0.9, 0.99][value(tune, "tint")]
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.has_meta("extra"):
			continue
		for surface in mesh.mesh.get_surface_count():
			var original: BaseMaterial3D = mesh.mesh.surface_get_material(surface)
			var changed: Material = null
			match original.resource_name:
				"Body", "Paint":
					if value(tune, "paint") > 0:
						if original.albedo_texture:
							var shader := Shader.new()
							shader.code = PAINT_SHADER
							var sprayed := ShaderMaterial.new()
							sprayed.shader = shader
							sprayed.set_shader_parameter("skin", original.albedo_texture)
							sprayed.set_shader_parameter("paint", paint)
							changed = sprayed
						else:
							changed = _recolored(original, paint)
				"Wheel":
					if value(tune, "rims") > 0:
						changed = _recolored(original, rim)
				"Glass":
					if tint > 0.0:
						changed = _recolored(original, Color(0.01, 0.01, 0.015, tint))
			mesh.set_surface_override_material(surface, changed)
	for wheel: Node3D in root.get_meta("wheels"):
		wheel.scale = [Vector3.ONE, Vector3(1.0, 1.18, 1.18), Vector3(1.5, 1.05, 1.05), Vector3(1.0, 0.85, 0.85)][value(tune, "wheels")]
	body.position.y = [0.0, -0.08, -0.15, 0.14][value(tune, "height")]
	for old in root.get_children():
		if old.has_meta("extra"):
			root.remove_child(old)
			old.queue_free()
	var trim := paint if value(tune, "paint") > 0 else Color("1c1c20")
	var drop := body.position.y
	var half := size.z / 2.0
	match value(tune, "bumper"):
		1:
			for z in [half, -half]:
				_extra(root, Vector3(size.x * 0.96, 0.16, 0.3), Vector3(0, 0.36 + drop, z), trim)
			_extra(root, Vector3(size.x * 1.0, 0.07, size.z * 0.55), Vector3(0, 0.3 + drop, 0), trim)
		2:
			for z in [half + 0.05, -half - 0.05]:
				_extra(root, Vector3(size.x * 1.02, 0.34, 0.24), Vector3(0, 0.55 + drop, z), Color("8a8e94"))
	var wing: float = [0.0, 0.1, 0.36][value(tune, "spoiler")]
	if wing > 0.0:
		var top := size.y * 0.68 + drop
		_extra(root, Vector3(size.x * 0.92, 0.07, 0.34), Vector3(0, top + wing, -half + 0.22), trim)
		for x in [-0.6, 0.6]:
			_extra(root, Vector3(0.08, wing, 0.18), Vector3(x, top + wing / 2.0, -half + 0.22), Color("1c1c20"))
	if value(tune, "neon") > 0:
		var glow := _extra(root, Vector3(size.x * 1.25, 0.02, size.z * 0.95), Vector3(0, 0.05, 0), NEONS[value(tune, "neon")])
		var material: StandardMaterial3D = glow.mesh.material
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.albedo_color.a = 0.55


static func _recolored(original: BaseMaterial3D, color: Color) -> BaseMaterial3D:
	var copy: BaseMaterial3D = original.duplicate()
	copy.albedo_color = color
	return copy


static func _extra(root: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.5
	box.material = material
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.position = at
	mesh.set_meta("extra", true)
	root.add_child(mesh)
	return mesh


## A white service car with a coloured band, a light bar and its name on the doors.
static func service(car: String, band: Color, text: String) -> Node3D:
	var root := build(car, {"paint": 4})
	var size: Vector3 = root.get_meta("size")
	for side in [-1.0, 1.0]:
		_extra(root, Vector3(0.04, 0.22, size.z * 0.6), Vector3(side * (size.x / 2.0 - 0.02), 0.75, 0), band)
		var label := Label3D.new()
		label.text = text
		label.font_size = 48
		label.pixel_size = 0.005
		label.outline_size = 8
		label.double_sided = false
		label.position = Vector3(side * (size.x / 2.0 + 0.02), 0.76, 0)
		label.rotation.y = side * PI / 2.0
		label.visibility_range_end = 40.0
		root.add_child(label)
	var lamps: Array[MeshInstance3D] = []
	for side in [-1.0, 1.0]:
		var lamp := _extra(root, Vector3(0.44, 0.14, 0.28), Vector3(side * 0.26, size.y + 0.04, -0.2),
			Color("ff2a2a") if side < 0.0 else Color("2a6bff"))
		(lamp.mesh.material as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lamps.append(lamp)
	root.set_meta("lamps", lamps)
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 130.0
	return root
