extends RefCounted
## Player settings and graphics presets, saved in user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"
const PRESETS: Array[Dictionary] = [
	{"name": "BAIXA", "scale": 0.6, "shadow": 0.0, "msaa": false, "view": 110.0, "detail": 40.0, "peds": 5, "cars": 5, "lights": 0, "interiors": false},
	{"name": "MÉDIA", "scale": 0.75, "shadow": 35.0, "msaa": false, "view": 170.0, "detail": 65.0, "peds": 9, "cars": 8, "lights": 3, "interiors": true},
	{"name": "ALTA", "scale": 1.0, "shadow": 70.0, "msaa": true, "view": 280.0, "detail": 120.0, "peds": 14, "cars": 12, "lights": 6, "interiors": true},
]
const HOURS: Array[float] = [-1.0, 11.0, 17.6, 22.0]  # automatic, day, sunset, night
const CHARACTERS: Array[String] = ["m1", "m2", "m3", "f1", "f2"]

var quality := 1
var sensitivity := 1.0
var volume := 0.8
var distance := 1.0
var time_mode := 0
var character := 0
var money := 0


func preset() -> Dictionary:
	return PRESETS[quality]


func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	quality = clampi(int(file.get_value("s", "quality", quality)), 0, 2)
	sensitivity = clampf(float(file.get_value("s", "sensitivity", sensitivity)), 0.3, 2.5)
	volume = clampf(float(file.get_value("s", "volume", volume)), 0.0, 1.0)
	distance = clampf(float(file.get_value("s", "distance", distance)), 0.6, 1.5)
	time_mode = clampi(int(file.get_value("s", "time_mode", time_mode)), 0, HOURS.size() - 1)
	money = maxi(0, int(file.get_value("s", "money", money)))
	character = clampi(int(file.get_value("s", "character", character)), 0, CHARACTERS.size() - 1)


func set_value(key: String, value: Variant) -> void:
	set(key, value)
	var file := ConfigFile.new()
	for k in ["quality", "sensitivity", "volume", "distance", "time_mode", "character", "money"]:
		file.set_value("s", k, get(k))
	file.save(PATH)
	changed.emit()
