extends Node3D
## Composition root: builds each independent system and wires them together.

const City := preload("res://scripts/city.gd")
const Player := preload("res://scripts/player.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")
const Hud := preload("res://scripts/hud.gd")
const MainMenu := preload("res://scripts/main_menu.gd")
const LoadingScreen := preload("res://scripts/loading_screen.gd")

var city: City
var player: Player
var camera_rig: CameraRig
var controls: TouchControls
var menu: Control
var loading_screen: CanvasLayer
var _sun: DirectionalLight3D
var _sky_material: ProceduralSkyMaterial
var _environment: Environment
var _day_phase := 0.25
var _lighting_update_timer := 0.0


func _ready() -> void:
	loading_screen = LoadingScreen.new()
	add_child(loading_screen)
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
	city.configure_streaming(player)

	var hud := Hud.new()
	hud.player = player
	layer.add_child(hud)

	menu = MainMenu.new()
	menu.player = player
	menu.controls = controls
	menu.hud = hud
	menu.camera_rig = camera_rig
	layer.add_child(menu)
	loading_screen.dismiss()


func _process(delta: float) -> void:
	_day_phase = fposmod(_day_phase + delta * 0.001, TAU)
	_lighting_update_timer += delta
	if _lighting_update_timer >= 0.2:
		_lighting_update_timer = fposmod(_lighting_update_timer, 0.2)
		_update_day_cycle()


func _build_lighting() -> void:
	_sun = DirectionalLight3D.new()
	var sun := _sun
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_color = Color(1.0, 0.86, 0.66)
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 125.0
	sun.directional_shadow_fade_start = 0.8
	sun.shadow_blur = 1.8
	add_child(sun)

	_sky_material = ProceduralSkyMaterial.new()
	var sky_material := _sky_material
	sky_material.sky_top_color = Color(0.18, 0.55, 0.88)
	sky_material.sky_horizon_color = Color(0.78, 0.83, 0.82)
	sky_material.ground_horizon_color = Color(0.7, 0.68, 0.62)
	sky_material.ground_bottom_color = Color(0.25, 0.23, 0.2)
	var sky := Sky.new()
	sky.sky_material = sky_material

	_environment = Environment.new()
	var env := _environment
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.glow_enabled = false
	env.glow_intensity = 0.42
	env.glow_strength = 0.62
	env.glow_bloom = 0.08
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.8, 0.88)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.1
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	_update_day_cycle()


func _update_day_cycle() -> void:
	if not is_instance_valid(_sun) or not is_instance_valid(_sky_material) or not is_instance_valid(_environment):
		return
	var daylight := clampf(0.5 + sin(_day_phase) * 0.5, 0.0, 1.0)
	var twilight := 1.0 - absf(daylight - 0.5) * 2.0
	_sun.rotation_degrees = Vector3(-8.0 - daylight * 58.0, -35.0 + cos(_day_phase) * 24.0, 0.0)
	_sun.light_energy = lerpf(0.035, 1.45, pow(daylight, 0.8))
	_sun.light_color = Color(1.0, 0.88, 0.68).lerp(Color(1.0, 0.48, 0.24), twilight * 0.62)
	_sun.shadow_enabled = daylight > 0.08
	_sky_material.sky_top_color = Color(0.012, 0.022, 0.065).lerp(Color(0.18, 0.55, 0.88), daylight)
	_sky_material.sky_horizon_color = Color(0.045, 0.065, 0.12).lerp(Color(0.78, 0.83, 0.82), daylight)
	_sky_material.sky_horizon_color = _sky_material.sky_horizon_color.lerp(Color(0.96, 0.48, 0.28), twilight * 0.28)
	_sky_material.ground_horizon_color = Color(0.025, 0.035, 0.06).lerp(Color(0.66, 0.64, 0.58), daylight)
	_sky_material.ground_bottom_color = Color(0.008, 0.012, 0.025).lerp(Color(0.23, 0.21, 0.18), daylight)
	_environment.ambient_light_energy = lerpf(0.22, 0.82, daylight)
	_environment.fog_light_color = Color(0.035, 0.05, 0.1).lerp(Color(0.72, 0.8, 0.88), daylight)
	_environment.fog_density = lerpf(0.0026, 0.0012, daylight)
