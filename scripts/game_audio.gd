extends Node
## Menu sounds and music synthesized at startup, so there are no third-party audio files.

const RATE := 22050

var music := AudioStreamPlayer.new()
var _sfx := AudioStreamPlayer.new()
var _sounds := {}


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
