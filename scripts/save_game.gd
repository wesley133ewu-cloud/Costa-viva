extends RefCounted
## Three save slots stored as JSON files.

const SLOTS := 3
const NUMBERS := ["x", "y", "z", "yaw", "day_phase", "play_time", "distance", "jumps", "saved_at"]

static var folder := "user://saves"
const MAX_MONEY := 99999999.0


static func new_data() -> Dictionary:
	return {"map": 3.0, "x": 8.5, "y": 0.2, "z": 160.0, "yaw": 0.0, "day_phase": 0.25,
		"play_time": 0.0, "distance": 0.0, "jumps": 0.0, "saved_at": 0.0,
		"money": 0.0, "done": [], "mission": "", "step": 0.0, "owned": [], "home": "", "jobs": {},
		"stats": {}, "outfit": "", "outfits": [], "hair": "", "tint": "preto", "garage": [], "business": {}, "turf": [], "heat": 0.0}


static func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [folder, slot]


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


## Empty dictionary when the slot is empty or the file is damaged.
static func read(slot: int) -> Dictionary:
	if not exists(slot):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(slot_path(slot))) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	for key in NUMBERS:
		if not data.get(key) is float or not is_finite(data[key]):
			return {}
	if data.x < -1300.0 or data.x > 700.0 or absf(data.z) > 1050.0 or data.y < -8.0 or data.y > 200.0:
		return {}
	_clean(data)
	return data


## Campaign and money fields are newer: old saves get defaults and odd values are dropped.
static func _clean(data: Dictionary) -> void:
	for key in ["money", "step"]:
		var value: Variant = data.get(key)
		data[key] = clampf(floorf(value), 0.0, MAX_MONEY) if value is float and is_finite(value) else 0.0
	var heat: Variant = data.get("heat")
	data.heat = clampf(floorf(heat), 0.0, 20.0) if heat is float and is_finite(heat) else 0.0
	for key in ["done", "owned", "outfits", "turf"]:
		var list: Variant = data.get(key)
		data[key] = list.filter(func(v): return v is String) if list is Array else []
	for key in ["mission", "home", "outfit", "hair", "tint"]:
		data[key] = data[key] if data.get(key) is String else ""
	for key in ["jobs", "stats", "business"]:
		data[key] = _numbers(data.get(key))
	var garage: Variant = data.get("garage")
	data.garage = garage.filter(func(v): return v is Dictionary and v.get("model") is String and v.get("tune") is Dictionary) if garage is Array else []


## Only the numeric entries of a saved table.
static func _numbers(table: Variant) -> Dictionary:
	var clean := {}
	if table is Dictionary:
		for id in table:
			if table[id] is float and is_finite(table[id]):
				clean[id] = table[id]
	return clean


## Writes to a temporary file first, so a crash cannot destroy the previous save.
static func write(slot: int, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(folder)
	data["saved_at"] = Time.get_unix_time_from_system()
	var temp := slot_path(slot) + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	return DirAccess.rename_absolute(temp, slot_path(slot)) == OK


## Most recently saved slot, or -1.
static func latest() -> int:
	var best := -1
	var best_time := -1.0
	for slot in SLOTS:
		var data := read(slot)
		if not data.is_empty() and data.saved_at > best_time:
			best = slot
			best_time = data.saved_at
	return best
