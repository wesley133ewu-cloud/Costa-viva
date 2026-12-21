extends Node3D
## Composition root: builds each independent system and wires them together.

const Config := preload("res://scripts/core/config.gd")
const Quality := preload("res://scripts/core/quality.gd")
const Materials := preload("res://scripts/world/materials.gd")
const City := preload("res://scripts/world/city.gd")
const DayNight := preload("res://scripts/lighting/day_night.gd")
const Player := preload("res://scripts/character/player.gd")
const CameraRig := preload("res://scripts/camera/camera_rig.gd")
const Pedestrians := preload("res://scripts/ai/pedestrians.gd")
const Traffic := preload("res://scripts/traffic/traffic.gd")
const Audio := preload("res://scripts/audio/audio.gd")
const TouchControls := preload("res://scripts/ui/touch_controls.gd")
const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Minimap := preload("res://scripts/ui/minimap.gd")
const Missions := preload("res://scripts/gameplay/missions.gd")
const Vehicles := preload("res://scripts/gameplay/vehicles.gd")
const Life := preload("res://scripts/world/life.gd")
const FrameRate := preload("res://scripts/core/frame_rate.gd")

var config := Config.new()
var materials: Materials
var city: City
var day_night: DayNight
var player: Player
var camera_rig: CameraRig
var pedestrians: Pedestrians
var traffic: Traffic
var audio: Audio
var controls: TouchControls
var menu: SettingsMenu
var missions: Missions
var vehicles: Vehicles
var frame_rate: FrameRate


func _ready() -> void:
	config.load_file()
	materials = Materials.new()
	city = City.new()
	city.setup(materials)
	add_child(city)

	var layer := CanvasLayer.new()
	add_child(layer)
	controls = TouchControls.new()
	layer.add_child(controls)

	player = Player.new()
	player.controls = controls
	player.position = City.SPAWN
	add_child(player)
	player.set_appearance(Config.CHARACTERS[config.character])

	camera_rig = CameraRig.new()
	camera_rig.target = player
	camera_rig.controls = controls
	camera_rig.config = config
	add_child(camera_rig)
	player.camera_rig = camera_rig

	day_night = DayNight.new()
	day_night.mats = materials
	day_night.city = city
	day_night.player = player
	add_child(day_night)

	traffic = Traffic.new()
	traffic.mats = materials
	traffic.player = player
	traffic.engine_stream = Audio.looped("engine")
	add_child(traffic)

	pedestrians = Pedestrians.new()
	pedestrians.city = city
	pedestrians.traffic = traffic
	pedestrians.player = player
	pedestrians.camera = camera_rig.camera
	add_child(pedestrians)

	vehicles = Vehicles.new()
	vehicles.city = city
	vehicles.traffic = traffic
	vehicles.player = player
	vehicles.controls = controls
	add_child(vehicles)

	missions = Missions.new()
	missions.city = city
	missions.player = player
	missions.config = config
	add_child(missions)

	var life := Life.new()
	life.mats = materials
	add_child(life)

	frame_rate = FrameRate.new()
	add_child(frame_rate)

	audio = Audio.new()
	audio.player = player
	audio.day_night = day_night
	add_child(audio)
	audio.setup(city, pedestrians)

	var hud := Hud.new()
	hud.player = player
	hud.day_night = day_night
	hud.missions = missions
	layer.add_child(hud)

	var minimap := Minimap.new()
	minimap.player = player
	minimap.camera_rig = camera_rig
	minimap.traffic = traffic
	minimap.missions = missions
	minimap.margin = controls.margin
	layer.add_child(minimap)

	menu = SettingsMenu.new()
	menu.config = config
	menu.visible = false
	layer.add_child(menu)
	controls.menu_requested.connect(func() -> void:
		controls.enabled = false
		menu.show())
	menu.closed.connect(func() -> void: controls.enabled = true)

	var appearance := [config.character]
	config.changed.connect(func() -> void:
		if config.character != appearance[0]:
			appearance[0] = config.character
			player.set_appearance(Config.CHARACTERS[config.character])
		Quality.apply(self))
	Quality.apply(self)


func _process(_delta: float) -> void:
	city.focus(player.position)
