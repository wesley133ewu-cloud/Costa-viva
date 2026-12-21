extends Node3D
## Composition root: builds each independent system and wires them together.

const City := preload("res://scripts/city.gd")
const Player := preload("res://scripts/player.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")
const Hud := preload("res://scripts/hud.gd")
const MainMenu := preload("res://scripts/main_menu.gd")

var city: City
var player: Player
var camera_rig: CameraRig
var controls: TouchControls
var menu: Control


func _ready() -> void:
	_build_lighting()
	city = City.new()
	add_child(city)

	var layer := CanvasLayer.new()
	add_child(layer)
	controls = TouchControls.new()
	layer.add_child(controls)

	player = Player.new()
	player.controls = controls
	player.position = City.SPAWN
	add_child(player)

	camera_rig = CameraRig.new()
	camera_rig.target = player
	camera_rig.controls = controls
	add_child(camera_rig)
	player.camera_rig = camera_rig

	var hud := Hud.new()
	hud.player = player
	layer.add_child(hud)

	menu = MainMenu.new()
	menu.player = player
	menu.controls = controls
	menu.hud = hud
	menu.camera_rig = camera_rig
	layer.add_child(menu)


func _build_lighting() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 125.0
	sun.directional_shadow_fade_start = 0.8
	sun.shadow_blur = 1.8
	add_child(sun)

	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.22, 0.45, 0.78)
	sky_material.sky_horizon_color = Color(0.75, 0.82, 0.88)
	sky_material.ground_horizon_color = Color(0.7, 0.68, 0.62)
	sky_material.ground_bottom_color = Color(0.25, 0.23, 0.2)
	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_strength = 0.62
	env.glow_bloom = 0.08
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.8, 0.88)
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.1
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
