extends Node
## Menu sounds and music synthesized at startup, so there are no third-party audio files.

const RATE := 22050

var music := AudioStreamPlayer.new()
var _sfx := AudioStreamPlayer.new()
var _sounds := {}
var _engine := AudioStreamPlayer.new()
var _step := AudioStreamPlayer.new()
var _crash := AudioStreamPlayer.new()
var _ambience := AudioStreamPlayer.new()
var _scene := AudioStreamPlayer.new()
var _siren := AudioStreamPlayer.new()
var _horn := AudioStreamPlayer.new()
var _theme: AudioStreamWAV


func _ready() -> void:
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_sfx.bus = "SFX"
	_sfx.max_polyphony = 3
	add_child(_sfx)
	_sounds = {"move": _blip([520.0], 0.05), "confirm": _blip([523.0, 784.0], 0.07),
		"back": _blip([440.0, 294.0], 0.07)}
	music.bus = "Music"
	music.stream = _ambient_loop()
	add_child(music)
	_engine.bus = "SFX"
	_engine.stream = _engine_loop()
	_engine.volume_db = -12.0
	add_child(_engine)
	for player in [_step, _crash, _ambience, _siren, _horn]:
		player.bus = "SFX"
		add_child(player)
	_step.stream = _thud()
	_step.volume_db = -10.0
	_crash.stream = impact()
	_crash.volume_db = -4.0
	_ambience.stream = coast_loop()
	_siren.stream = _looped(_tones([650.0, 850.0], 0.4, 5000.0), int(RATE * 0.4) * 2)
	_horn.stream = _tones([415.0, 415.0], 0.18, 9000.0)
	_scene.bus = "Music"
	add_child(_scene)


## `level` 0 silences it; otherwise it gets louder as the nearest police car closes in.
func siren(level: float) -> void:
	if level > 0.0:
		_siren.volume_db = linear_to_db(level) - 6.0
	if (level > 0.0) != _siren.playing:
		_siren.playing = level > 0.0


func horn() -> void:
	_horn.play()


## Plain notes one after the other. Each lasts a whole number of cycles, so loops do not click.
func _tones(notes: Array, length: float, volume: float) -> AudioStreamWAV:
	var count := int(RATE * length)
	var data := PackedByteArray()
	data.resize(count * notes.size() * 2)
	for n in notes.size():
		for i in count:
			var phase: float = TAU * notes[n] * i / RATE
			data.encode_s16((n * count + i) * 2, int((sin(phase) + 0.35 * sin(phase * 3.0)) * volume))
	return _wav(data, RATE)


func footstep() -> void:
	_step.pitch_scale = randf_range(0.85, 1.15)
	_step.play()


func crash() -> void:
	if not _crash.playing:
		_crash.play()


## City hum and waves, louder towards the beach. One player, so it can never stack.
func ambience(on: bool, shore: float) -> void:
	if on:
		_ambience.volume_db = lerpf(-24.0, -9.0, shore)
	if on != _ambience.playing:
		_ambience.playing = on


func scene_music(on: bool) -> void:
	if on and _scene.stream == null:
		_scene.stream = theme()
	_scene.playing = on


func _thud() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var count := RATE / 12
	var data := PackedByteArray()
	data.resize(count * 2)
	var low := 0.0
	for i in count:
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.12)
		data.encode_s16(i * 2, clampi(int(low * 18000.0 * pow(1.0 - float(i) / count, 3.0)), -32000, 32000))
	return _wav(data, RATE)


func engine(on: bool) -> void:
	if on:
		_engine.play()
	else:
		_engine.stop()


func engine_speed(ratio: float) -> void:
	_engine.pitch_scale = 0.8 + ratio * 1.6


func pause_engine(paused: bool) -> void:
	_engine.stream_paused = paused


func _engine_loop() -> AudioStreamWAV:
	var count := RATE / 2
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / RATE
		var sample := sin(TAU * 56.0 * t) + 0.5 * sin(TAU * 112.0 * t + 1.0) + 0.3 * sin(TAU * 168.0 * t)
		data.encode_s16(i * 2, int(sample * (0.8 + 0.2 * sin(TAU * 28.0 * t)) * 6000.0))
	return _looped(_wav(data, RATE), count)


static func _looped(stream: AudioStreamWAV, frames: int) -> AudioStreamWAV:
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = frames
	return stream


## Sea, wind, far-off traffic and the odd gull, for the intro.
func coast_loop() -> AudioStreamWAV:
	var rate := 11025
	var count := rate * 12
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var data := PackedByteArray()
	data.resize(count * 2)
	var sea := 0.0
	var city_hum := 0.0
	for i in count:
		var t := float(i) / rate
		var noise := rng.randf_range(-1.0, 1.0)
		sea = lerpf(sea, noise, 0.12)
		city_hum = lerpf(city_hum, noise, 0.01)
		# Two swells per loop, so it repeats without a jump.
		var swell := 0.25 + 0.75 * pow(0.5 - 0.5 * cos(TAU * t / 6.0), 2.0)
		var sample := sea * swell * 9000.0 + city_hum * 9000.0 + noise * 250.0
		for start in [2.0, 2.45, 7.3, 9.1]:
			var age: float = t - start
			if age > 0.0 and age < 0.35:
				sample += sin(TAU * (1500.0 * age - 900.0 * age * age)) * sin(PI * age / 0.35) * 2600.0
		data.encode_s16(i * 2, clampi(int(sample), -32000, 32000))
	return _looped(_wav(data, rate), count)


## Built once and shared by the intro and the cutscenes.
func theme() -> AudioStreamWAV:
	if _theme == null:
		_theme = _make_theme()
	return _theme


## An original slow theme: minor chords with a simple melody on top.
func _make_theme() -> AudioStreamWAV:
	var rate := 11025
	var bar := rate * 3
	var chords := [[73.4, 146.8, 174.6, 220.0], [58.3, 116.5, 174.6, 233.1], [65.4, 130.8, 164.8, 196.0], [55.0, 110.0, 164.8, 220.0]]
	var melody := [440.0, 523.3, 587.3, 523.3, 466.2, 587.3, 698.5, 587.3, 523.3, 659.3, 784.0, 659.3, 440.0, 554.4, 659.3, 880.0]
	var data := PackedByteArray()
	data.resize(bar * chords.size() * 2)
	for c in chords.size():
		for i in bar:
			var t := float(i) / rate
			var pad := 0.0
			for note in chords[c]:
				pad += sin(TAU * note * t) + 0.3 * sin(TAU * note * 2.0 * t)
			var step := fmod(t, 0.75)
			var lead := sin(TAU * melody[c * 4 + int(t / 0.75) % 4] * t) * exp(-step * 3.0) * minf(step * 60.0, 1.0)
			var swell := minf(minf(t * 3.0, (3.0 - t) * 3.0), 1.0)
			data.encode_s16((c * bar + i) * 2, clampi(int((pad * 900.0 + lead * 4000.0) * swell), -32000, 32000))
	return _looped(_wav(data, rate), bar * chords.size())


## Turbine roar with a thin whine on top.
func jet() -> AudioStreamWAV:
	var rate := 11025
	var count := rate * 4
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var data := PackedByteArray()
	data.resize(count * 2)
	var roar := 0.0
	for i in count:
		var t := float(i) / rate
		roar = lerpf(roar, rng.randf_range(-1.0, 1.0), 0.09)
		data.encode_s16(i * 2, clampi(int(roar * 30000.0 + sin(TAU * 1180.0 * t) * 900.0), -32000, 32000))
	return _looped(_wav(data, rate), count)


## Murmur of a busy hall with the two-note chime of the announcements.
func terminal_loop() -> AudioStreamWAV:
	var rate := 11025
	var count := rate * 8
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var data := PackedByteArray()
	data.resize(count * 2)
	var low := 0.0
	for i in count:
		var t := float(i) / rate
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.05)
		var sample := low * (6000.0 + 2500.0 * sin(TAU * t * 0.75) * sin(TAU * t * 1.875))
		for note in [[1.0, 660.0], [1.45, 523.0]]:
			var age: float = t - note[0]
			if age > 0.0:
				sample += sin(TAU * note[1] * age) * exp(-age * 3.0) * 3500.0
		data.encode_s16(i * 2, clampi(int(sample), -32000, 32000))
	return _looped(_wav(data, rate), count)


## Low boom with a burst of noise for the title card.
func impact() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var count := RATE * 2
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / RATE
		var sample := sin(TAU * (70.0 * t - 12.0 * t * t)) * exp(-t * 2.0) * 22000.0
		sample += rng.randf_range(-1.0, 1.0) * exp(-t * 14.0) * 9000.0
		data.encode_s16(i * 2, clampi(int(sample), -32000, 32000))
	return _wav(data, RATE)


func play(kind: String) -> void:
	_sfx.stream = _sounds[kind]
	_sfx.play()


func _wav(data: PackedByteArray, rate: int) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	return stream


func _blip(notes: Array, length: float) -> AudioStreamWAV:
	var count := int(length * RATE)
	var data := PackedByteArray()
	data.resize(count * notes.size() * 2)
	for n in notes.size():
		for i in count:
			var envelope := minf(i / 60.0, 1.0) * (1.0 - float(i) / count)
			data.encode_s16((n * count + i) * 2, int(sin(TAU * notes[n] * i / RATE) * envelope * 9000.0))
	return _wav(data, RATE)


## Four soft chords, each fading in and out, so the loop has no click.
func _ambient_loop() -> AudioStreamWAV:
	var rate := 11025
	var chords := [[110.0, 261.6, 329.6], [87.3, 220.0, 329.6], [130.8, 261.6, 392.0], [98.0, 246.9, 293.7]]
	var count := rate * 4
	var data := PackedByteArray()
	data.resize(count * chords.size() * 2)
	for c in chords.size():
		for i in count:
			var sample := 0.0
			for note in chords[c]:
				sample += sin(TAU * note * i / rate)
			data.encode_s16((c * count + i) * 2, int(sample * sin(PI * i / count) * 2200.0))
	var stream := _wav(data, rate)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count * chords.size()
	return stream
