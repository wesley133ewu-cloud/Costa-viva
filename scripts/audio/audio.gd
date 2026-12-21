extends Node3D
## Ambient beds, positional sources, footsteps and doors. Sounds are synthesized placeholders.

const PATH := "res://assets/audio/%s.wav"

var player
var day_night
var _city_bed := AudioStreamPlayer.new()
var _step := AudioStreamPlayer.new()
var _door := AudioStreamPlayer3D.new()
var _birds: Array[AudioStreamPlayer3D] = []


static func looped(name: String) -> AudioStreamWAV:
	var stream: AudioStreamWAV = load(PATH % name)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream


func setup(city, pedestrians) -> void:
	_city_bed.stream = looped("city")
	_city_bed.volume_db = -14.0
	add_child(_city_bed)
	_city_bed.play()
	_step.stream = load(PATH % "step")
	_step.volume_db = -8.0
	add_child(_step)
	_door.stream = load(PATH % "door")
	_door.max_distance = 22.0
	add_child(_door)
	player.stepped.connect(func() -> void:
		_step.pitch_scale = randf_range(0.85, 1.15)
		_step.play())
	pedestrians.door_used.connect(func(at: Vector3) -> void:
		_door.position = at
		_door.play())
	city.loaded.connect(func() -> void:
		for at in city.bird_spots:
			_birds.append(_source("birds", at, 40.0, -4.0))
		var shops: Array = city.doors
		for i in range(3, shops.size(), maxi(1, shops.size() / 12)):
			_source("crowd", shops[i] + Vector3.UP * 1.5, 18.0, -10.0)
		for at in city.crowd_spots:
			_source("crowd", at, 30.0, -8.0))


func set_volume(volume: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))


func _source(sound: String, at: Vector3, reach: float, db: float) -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.stream = looped(sound)
	source.position = at
	source.max_distance = reach
	source.unit_size = 6.0
	source.volume_db = db
	add_child(source)
	source.play(randf() * 3.0)
	return source


func _process(_delta: float) -> void:
	# Birds sleep at night.
	for source in _birds:
		source.volume_db = -4.0 - day_night.night * 40.0
