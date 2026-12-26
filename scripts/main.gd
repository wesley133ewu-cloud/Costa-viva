extends Node3D
## Composition root: builds each independent system and wires them together.

const Settings := preload("res://scripts/game_settings.gd")
const Save := preload("res://scripts/save_game.gd")
const GameAudio := preload("res://scripts/game_audio.gd")
const Gangs := preload("res://scripts/gangs.gd")
const City := preload("res://scripts/city.gd")
const Life := preload("res://scripts/life.gd")
const Player := preload("res://scripts/player.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")
const Hud := preload("res://scripts/hud.gd")
const MainMenu := preload("res://scripts/main_menu.gd")
const LoadingScreen := preload("res://scripts/loading_screen.gd")
const Drive := preload("res://scripts/drive.gd")
const Intro := preload("res://scripts/intro.gd")
const Gps := preload("res://scripts/gps.gd")
const Tuning := preload("res://scripts/tuning.gd")
const Airport := preload("res://scripts/airport.gd")
const Arrival := preload("res://scripts/arrival.gd")
const Missions := preload("res://scripts/missions.gd")
const Properties := preload("res://scripts/properties.gd")
const Police := preload("res://scripts/police.gd")
const Economy := preload("res://scripts/economy.gd")
const Interiors := preload("res://scripts/interiors.gd")
const Stats := preload("res://scripts/stats.gd")

const MAP_VERSION := 4.0
const TURF_RATE := 25 # Per minute of play.
const RAID_AFTER := 600.0 # Seconds of play a turf stays quiet after being won or defended.
const RAID_TIME := 180.0
const RAID_PRIZE := 500

var city: City
var gangs: Gangs
var player: Player
var camera_rig: CameraRig
var controls: TouchControls
var menu: Control
var loading_screen: CanvasLayer
var audio: GameAudio
var hud: Control
var drive: Drive
var gps: Gps
var tuning: Tuning
var missions: Missions
var properties: Properties
var police: Police
var interiors: Interiors
var life: Life
var airport: Airport
var arrival: Arrival
var intro: Intro
var _shadows := true
var _last_position := Vector3.ZERO
var raid := "" # Turf under attack.
var _raid_left := 0.0
var _raid_at := Vector3.ZERO
var _sun: DirectionalLight3D
var _sky_material: ProceduralSkyMaterial
var _environment: Environment
var _day_phase := 0.25
var _lighting_update_timer := 0.0


func _ready() -> void:
	Settings.load_settings()
	audio = GameAudio.new()
	add_child(audio)
	loading_screen = LoadingScreen.new()
	add_child(loading_screen)
	# Let the loading screen reach the display before the heavy build.
	for frame in 2:
		await get_tree().process_frame
	_build_lighting()
	city = City.new()
	add_child(city)
	await city.build(loading_screen.set_progress)

	var layer := CanvasLayer.new()
	add_child(layer)
	controls = TouchControls.new()
	layer.add_child(controls)

	player = Player.new()
	player.controls = controls
	player.model_id = Settings.values.character
	player._turned = Settings.values.character_turned
	player.position = City.SPAWN
	add_child(player)

	await get_tree().process_frame
	camera_rig = CameraRig.new()
	camera_rig.target = player
	camera_rig.controls = controls
	add_child(camera_rig)
	player.camera_rig = camera_rig
	city.configure_streaming(player)
	await get_tree().process_frame
	gangs = Gangs.new()
	gangs.player = player
	add_child(gangs)
	await get_tree().process_frame
	life = Life.new()
	life.name = "Life"
	life.player = player
	life.city = city
	add_child(life)
	player.punched.connect(gangs.punch)
	gangs.landed.connect(_train_fight)
	gangs.turf_taken.connect(_take_turf)
	player.punched.connect(func(origin: Vector3, _forward: Vector3): life.scare(origin))
	life.honked.connect(func(): audio.horn())
	player.stepped.connect(audio.footstep)
	player.knocked_out.connect(func(): menu.die.call_deferred())
	player.knocked_out.connect(_respawn)
	drive = Drive.new()
	drive.main = self
	drive.player = player
	drive.city = city
	drive.life = life
	drive.controls = controls
	add_child(drive)
	gps = Gps.new()
	gps.player = player
	add_child(gps)
	airport = Airport.new()
	airport.player = player
	add_child(airport)
	police = Police.new()
	police.main = self
	police.busted.connect(_busted)
	add_child(police)
	player.punched.connect(police.punch)

	await get_tree().process_frame
	hud = Hud.new()
	hud.player = player
	hud.gangs = gangs
	hud.main = self
	hud.life = life
	layer.add_child(hud)

	await get_tree().process_frame
	menu = MainMenu.new()
	menu.main = self
	layer.add_child(menu)
	tuning = Tuning.new()
	tuning.main = self
	add_child(tuning)
	drive.tuning = tuning
	properties = Properties.new()
	properties.main = self
	add_child(properties)
	missions = Missions.new()
	missions.main = self
	add_child(missions)
	interiors = Interiors.new()
	interiors.main = self
	add_child(interiors)
	apply_settings()
	audio.music.play()
	if Intro.enabled:
		_play_intro()
	loading_screen.dismiss()


func _play_intro() -> void:
	intro = load("res://scenes/intro.tscn").instantiate()
	intro.main = self
	intro.finished.connect(_end_intro)
	# Sunset, and a longer view for the aerial shots.
	_day_phase = PI - 0.04
	_update_day_cycle()
	city.stream_distance = maxf(city.stream_distance, 330.0)
	menu.visible = false
	audio.music.stream_paused = true
	add_child(intro)


func _end_intro() -> void:
	menu.visible = true
	camera_rig.camera.current = true
	apply_settings()
	audio.music.stream_paused = false
	menu.show_screen("home")


## The arrival at the airport, at the start of every new game.
func start_story() -> void:
	if not Arrival.enabled:
		return
	set_playing(false)
	menu.visible = false
	menu.process_mode = Node.PROCESS_MODE_DISABLED
	camera_rig.orbiting = false
	audio.music.stream_paused = true
	player.model_animation_player.speed_scale = 1.0
	city.stream_distance = maxf(city.stream_distance, 330.0)
	arrival = Arrival.new()
	arrival.main = self
	arrival.finished.connect(_end_story)
	add_child(arrival)


func _end_story() -> void:
	menu.process_mode = Node.PROCESS_MODE_INHERIT
	menu.visible = true
	camera_rig.camera.current = true
	apply_settings()
	hud.welcome()
	_last_position = player.position
	menu.resume()
	menu.save()
	missions.start("m1")


func _take_turf(turf: String) -> void:
	Stats.train(menu.data, "respeito", 10.0)
	menu.data.business["turf_" + turf] = menu.data.play_time
	missions._announce("Território %s é seu. Volte para receber a sua parte." % turf)
	menu.save()


## Now and then a crew comes back for a turf the player holds.
func _watch_turf(delta: float) -> void:
	var data: Dictionary = menu.data
	if raid == "":
		if data.mission != "" or interiors.inside != "":
			return
		for turf: String in data.turf:
			var since: String = "raid_" + turf
			if not data.business.has(since):
				data.business[since] = data.play_time
			elif data.play_time - data.business[since] > RAID_AFTER and gangs.turf_at(player.position) != turf:
				_raid_at = gangs.raid(turf)
				if _raid_at == Vector3.ZERO:
					continue
				raid = turf
				_raid_left = RAID_TIME
				gps.set_target(Vector2(_raid_at.x, _raid_at.z), "DEFENDER %s" % turf.to_upper())
				missions._announce("Estão invadindo %s! Você tem 3 minutos para defender." % turf)
				return
		return
	_raid_left -= delta
	if player.position.distance_to(_raid_at) < 25.0:
		for member in gangs.raiders:
			member.hostile = member.health > 0
	if gangs.raiders.all(func(m): return m.health <= 0):
		Economy.earn(data, RAID_PRIZE)
		Stats.train(data, "respeito", 5.0)
		missions._announce("%s continua seu. +R$ %d" % [raid, RAID_PRIZE])
		_end_raid()
	elif _raid_left <= 0.0:
		data.turf.erase(raid)
		missions._announce("Você perdeu o território %s." % raid)
		_end_raid()


func _end_raid() -> void:
	menu.data.business["raid_" + raid] = menu.data.play_time
	gangs.end_raid()
	raid = ""
	menu.save()


## A conquered turf pays up whenever the player walks through it, up to ten minutes' worth.
func _collect_turf() -> void:
	var turf := gangs.turf_at(player.position)
	if not turf in menu.data.turf:
		return
	var minutes := int((menu.data.play_time - menu.data.business.get("turf_" + turf, menu.data.play_time)) / 60.0)
	if minutes < 1:
		return
	var amount := mini(minutes, 10) * TURF_RATE
	menu.data.business["turf_" + turf] = menu.data.play_time
	Economy.earn(menu.data, amount)
	missions._announce("Parte do território %s: +R$ %d" % [turf, amount])
	menu.save()


func _train_fight(knocked_out: bool) -> void:
	Stats.train(menu.data, "forca", 0.4)
	if knocked_out:
		Stats.train(menu.data, "respeito", 1.0)


func _respawn() -> void:
	var fee := mini(int(menu.data.money), 100)
	Economy.spend(menu.data, fee)
	# Home if there is one, otherwise the hospital.
	var home := properties.spawn_point()
	_release(City.HOSPITAL_DOOR if home == City.SPAWN else home)
	if fee > 0:
		missions._announce("Você recebeu alta.  -R$ %d" % fee)
	menu.save()


func _busted() -> void:
	var fine := mini(int(menu.data.money), 100 * police.stars())
	Economy.spend(menu.data, fine)
	_release(City.POLICE_DOOR)
	camera_rig.yaw = PI / 2.0
	missions._announce("PRESO!  Multa: R$ %d" % fine)
	menu.save()


## Back on your feet somewhere else: the mission is lost and the police forget.
func _release(at: Vector3) -> void:
	interiors.reset()
	drive.reset()
	missions.fail()
	police.reset()
	player.position = at
	player.velocity = Vector3.ZERO
	player.health = 100.0
	_last_position = player.position
	gangs.reset()


func set_playing(playing: bool) -> void:
	gangs.process_mode = Node.PROCESS_MODE_INHERIT if playing else Node.PROCESS_MODE_DISABLED
	if police:
		police.process_mode = Node.PROCESS_MODE_DISABLED if interiors and interiors.inside != "" else gangs.process_mode
		if not playing:
			audio.siren(0.0)
	player.set_physics_process(playing and not player.seated)
	if drive:
		drive.active = playing
		audio.pause_engine(not playing)
	player.model_animation_player.speed_scale = 1.0 if playing else 0.0
	# A shop or workshop panel left open would cover the menu.
	if not playing:
		if interiors:
			interiors.panel.close()
		if tuning:
			tuning.cancel()
	controls.set_active(playing)
	hud.visible = playing
	camera_rig.orbiting = not playing
	audio.music.stream_paused = playing
	if not playing:
		audio.ambience(false, 0.0)


## Copies the live world into the save data.
func capture(data: Dictionary) -> void:
	# Rooms are only built on demand, so a save made indoors resumes on the pavement.
	var at := interiors.outside() if interiors.inside != "" else player.position
	data.x = at.x
	data.y = at.y
	data.z = at.z
	data.yaw = camera_rig.yaw
	data.day_phase = _day_phase
	data.map = MAP_VERSION
	data.car = drive.snapshot()
	data.heat = float(police.heat)


func restore(data: Dictionary) -> void:
	interiors.reset()
	drive.reset()
	police.reset()
	gps.cancel()
	hud.banner = 0.0
	# A car saved on the old streets could be inside a house now.
	if data.get("map") == MAP_VERSION:
		drive.restore(data.get("car"))
	player.position = Vector3(data.x, data.y, data.z)
	# Saves from the old city could land inside a new building.
	if data.get("map") != MAP_VERSION:
		player.position = City.SPAWN
	player.velocity = Vector3.ZERO
	player.health = 100.0
	# Closing the game does not shake off the police.
	police.heat = int(data.heat)
	police.last_seen = player.position
	gangs.end_raid()
	raid = ""
	gangs.taken = data.turf
	gangs.reset()
	_last_position = player.position
	player.dress(data.outfit, data.hair, data.tint)
	_day_phase = data.day_phase
	_update_day_cycle()
	missions.restore()
	# Saves made during the first goal, before there were missions.
	if data.get("story") == 1.0 and data.mission == "" and not "m1" in data.done:
		missions.start("m1", false)
	data.erase("story")


func apply_settings() -> void:
	var values := Settings.values
	var viewport := get_viewport()
	_shadows = values.quality > 0
	viewport.msaa_3d = Viewport.MSAA_2X if values.quality == 2 else Viewport.MSAA_DISABLED
	viewport.scaling_3d_scale = [0.6, 0.75, 1.0][values.resolution]
	viewport.texture_mipmap_bias = [1.5, 0.7, 0.0][values.textures]
	var distance: float = [150.0, 260.0, 420.0][values.distance]
	city.stream_distance = distance
	camera_rig.camera.far = distance + 130.0
	# Short shadows are much cheaper and barely noticed on a small screen.
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if values.quality == 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 125.0 if values.quality == 2 else 55.0
	camera_rig.sensitivity = values.sensitivity
	for bus in ["SFX", "Music"]:
		var volume: float = values[bus.to_lower()]
		var index := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_db(index, linear_to_db(volume))
		AudioServer.set_bus_mute(index, volume <= 0.001)
	controls.queue_redraw()
	_update_day_cycle()


func _physics_process(delta: float) -> void:
	if menu == null or not menu.is_playing:
		return
	var step := Vector2(player.position.x - _last_position.x, player.position.z - _last_position.z)
	var on_foot := not player.seated
	var shore := clampf(1.0 - (City.EDGE - player.position.z) / 300.0, 0.0, 1.0)
	audio.ambience(player.position.x > -City.EDGE - City.SIDE, shore)
	if not on_foot and absf(drive.speed) > 7.0:
		life.scare(player.position, 8.0)
	# Skills grow by doing: running and swimming build fitness, driving builds driving.
	var moved := minf(step.length(), 2.0) # Teleports do not count.
	if not on_foot:
		Stats.train(menu.data, "direcao", moved * 0.004)
	elif player.swimming or controls.is_running():
		Stats.train(menu.data, "folego", moved * (0.04 if player.swimming else 0.02))
	player.stamina = Stats.running(menu.data)
	player.toughness = Stats.damage_taken(menu.data)
	_last_position = player.position
	menu.data.play_time += delta
	_collect_turf()
	_watch_turf(delta)
	menu.data.distance += step.length()
	if player.consume_jumped():
		menu.data.jumps += 1.0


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
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.glow_enabled = false
	env.glow_intensity = 0.42
	env.glow_strength = 0.62
	env.glow_bloom = 0.08
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.12
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.8, 0.88)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.1
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	_update_day_cycle()


## Warm, hazy light in the style of early-2000s open-world games.
func _update_day_cycle() -> void:
	if not is_instance_valid(_sun) or not is_instance_valid(_sky_material) or not is_instance_valid(_environment):
		return
	var daylight := clampf(0.5 + sin(_day_phase) * 0.5, 0.0, 1.0)
	var twilight := 1.0 - absf(daylight - 0.5) * 2.0
	_sun.rotation_degrees = Vector3(-10.0 - daylight * 50.0, -35.0 + cos(_day_phase) * 24.0, 0.0)
	_sun.light_energy = lerpf(0.05, 0.95, pow(daylight, 0.8))
	_sun.light_color = Color(1.0, 0.9, 0.68).lerp(Color(1.0, 0.55, 0.25), twilight * 0.55)
	_sun.shadow_enabled = _shadows and daylight > 0.08
	var haze := Color(0.08, 0.09, 0.14).lerp(Color(0.46, 0.76, 0.86), daylight)
	haze = haze.lerp(Color(0.86, 0.6, 0.38), twilight * 0.75)
	var zenith := Color(0.015, 0.02, 0.06).lerp(Color(0.04, 0.47, 0.92), daylight)
	_sky_material.sky_top_color = zenith.lerp(Color(0.3, 0.5, 0.48), twilight * 0.6)
	_sky_material.sky_horizon_color = haze
	_sky_material.ground_horizon_color = haze
	_sky_material.ground_bottom_color = haze.darkened(0.2)
	var ambient := Color(0.3, 0.34, 0.55).lerp(Color(0.66, 0.68, 0.66), daylight)
	_environment.ambient_light_color = ambient.lerp(Color(0.55, 0.6, 0.42), twilight * 0.6)
	_environment.ambient_light_energy = lerpf(0.4, 0.5, daylight)
	_environment.fog_light_color = haze
	if life:
		life.night = sin(_day_phase) < -0.1
	if city:
		city._material("lamp").emission_energy_multiplier = lerpf(2.4, 0.1, daylight)
	# Thicker haze hides the edge of a short view distance.
	_environment.fog_density = 0.004 if Settings.values.distance == 0 else 0.002
