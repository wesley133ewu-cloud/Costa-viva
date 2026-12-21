extends RefCounted
## Every shared material of the city. Few materials = few draw calls.

const FACADE := preload("res://shaders/facade.gdshader")
const WATER := preload("res://shaders/water.gdshader")
const TEX := "res://assets/textures/%s.png"

var walls := {}
var asphalt := _ground("asphalt", 0.25, "asphalt_n", 0.92)
var sidewalk := _ground("sidewalk", 0.4, "sidewalk_n", 0.85)
var grass := _ground("grass", 0.25, "", 0.95)
var sand := _ground("sand", 0.2, "", 1.0)
var plain := _solid(0.8, 0.0)
var metal := _solid(0.4, 0.55)
var gloss := _solid(0.22, 0.35)
var glass := _glass()
var leaves := _leaves()
var lamp := _emissive(Color(1.0, 0.82, 0.55))
var headlight := _emissive(Color(1.0, 0.96, 0.85))
var taillight := _emissive(Color(0.9, 0.04, 0.02))
var brakelight := _emissive(Color(1.0, 0.1, 0.05))
## Traffic light lenses, indexed by [axis][red, yellow, green].
var signals: Array = []
var water := ShaderMaterial.new()


func _init() -> void:
	for spec in [["brick", "brick", 0.55, 0.55], ["concrete", "concrete", 0.25, 0.55], ["wood", "wood", 0.45, 0.5],
			["metal", "metal", 0.35, 0.45], ["glass", "concrete", 0.2, 0.86], ["shop", "concrete", 0.3, 0.74]]:
		var material := ShaderMaterial.new()
		material.shader = FACADE
		material.set_shader_parameter("wall_texture", load(TEX % spec[1]))
		material.set_shader_parameter("tile", spec[2])
		material.set_shader_parameter("window_height", spec[3])
		material.set_shader_parameter("lit_ratio", 0.95 if spec[0] == "shop" else 0.4)
		walls[spec[0]] = material
	for axis in 2:
		signals.append([_emissive(Color(1, 0.05, 0.02)), _emissive(Color(1, 0.7, 0.02)), _emissive(Color(0.05, 1, 0.35))])
	water.shader = WATER
	headlight.emission_energy_multiplier = 0.0
	taillight.emission_energy_multiplier = 0.4
	brakelight.emission_energy_multiplier = 3.0
	lamp.emission_energy_multiplier = 0.0


func set_night(night: float) -> void:
	for material in walls.values():
		material.set_shader_parameter("night", night)
	water.set_shader_parameter("night", night)
	lamp.emission_energy_multiplier = night * 3.0
	headlight.emission_energy_multiplier = night * 3.0
	taillight.emission_energy_multiplier = 0.4 + night


func set_interiors(on: bool) -> void:
	for material in walls.values():
		material.set_shader_parameter("interiors", on)


func _solid(roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = roughness
	material.metallic = metallic
	return material


func _ground(texture: String, scale: float, normal: String, roughness: float) -> StandardMaterial3D:
	var material := _solid(roughness, 0.0)
	material.albedo_texture = load(TEX % texture)
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * scale
	if normal:
		material.normal_enabled = true
		material.normal_texture = load(TEX % normal)
	return material


func _glass() -> StandardMaterial3D:
	var material := _solid(0.04, 0.6)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _leaves() -> StandardMaterial3D:
	var material := _solid(0.9, 0.0)
	material.albedo_texture = load(TEX % "leaves")
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.4
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	# A little self-light keeps the shaded side of the canopy from turning black.
	material.backlight_enabled = true
	material.backlight = Color(0.25, 0.3, 0.12)
	return material


func _emissive(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color.darkened(0.55)
	material.emission_enabled = true
	material.emission = color
	material.roughness = 0.3
	return material
