extends Node3D
## Sun, sky, ambient light, fog and night lights. A full day lasts `DAY_SECONDS`.

const DAY_SECONDS := 600.0

var mats
var city
var player: Node3D
var hour := 10.0
var fixed_hour := -1.0
var night := 0.0
var max_lights := 3
var sun := DirectionalLight3D.new()
var environment := Environment.new()
var _sky := ProceduralSkyMaterial.new()
var _lights: Array[OmniLight3D] = []
var _timer := 0.0


func _ready() -> void:
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.5
	add_child(sun)
	_sky.sky_cover = load("res://assets/textures/clouds.png")
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.05
	environment.fog_enabled = true
	environment.fog_sky_affect = 0.15
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	apply()


func _process(delta: float) -> void:
	if fixed_hour >= 0.0:
		hour = fixed_hour
	else:
		hour = fmod(hour + delta * 24.0 / DAY_SECONDS, 24.0)
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.5
		apply()


func apply() -> void:
	var height := sin((hour - 6.0) / 12.0 * PI)
	night = clampf((0.18 - height) / 0.3, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(height - 0.12) / 0.38, 0.0, 1.0)
	var moon := height < -0.02
	var elevation := 35.0 if moon else maxf(6.0, height * 62.0)
	sun.rotation_degrees = Vector3(-elevation, -35.0 if moon else 70.0 - (hour - 6.0) / 12.0 * 140.0, 0)
	sun.light_color = Color(0.5, 0.62, 0.95) if moon else Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.56, 0.28), dusk)
	sun.light_energy = 0.18 if moon else clampf(height * 3.0, 0.15, 1.15)

	var top := Color(0.2, 0.43, 0.8).lerp(Color(0.22, 0.25, 0.5), dusk).lerp(Color(0.015, 0.025, 0.07), night)
	var horizon := Color(0.68, 0.8, 0.92).lerp(Color(1.0, 0.55, 0.32), dusk).lerp(Color(0.07, 0.09, 0.17), night)
	_sky.sky_top_color = top
	_sky.sky_cover_modulate = Color(1, 1, 1).lerp(Color(1.0, 0.6, 0.45), dusk).lerp(Color(0.08, 0.1, 0.18), night)
	_sky.sky_horizon_color = horizon
	_sky.ground_horizon_color = horizon.darkened(0.15)
	_sky.ground_bottom_color = Color(0.22, 0.2, 0.18).darkened(night * 0.8)
	environment.ambient_light_color = Color(0.62, 0.7, 0.85).lerp(Color(0.75, 0.56, 0.55), dusk).lerp(Color(0.2, 0.25, 0.42), night)
	environment.ambient_light_energy = lerpf(0.65, 0.55, night)
	environment.fog_light_color = horizon
	environment.fog_density = 0.0022
	mats.set_night(night)
	_place_lights()


## A small pool of real lights follows the player to the nearest lamps.
func _place_lights() -> void:
	var wanted := max_lights if night > 0.05 else 0
	while _lights.size() < wanted:
		var light := OmniLight3D.new()
		light.omni_range = 13.0
		light.light_color = Color(1.0, 0.8, 0.52)
		add_child(light)
		_lights.append(light)
	if wanted > 0:
		var from := player.position
		var closer := func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from)
		city.lamps.sort_custom(closer)
	for i in _lights.size():
		_lights[i].visible = i < wanted and i < city.lamps.size()
		if _lights[i].visible:
			_lights[i].position = city.lamps[i]
			_lights[i].light_energy = night * 2.2
