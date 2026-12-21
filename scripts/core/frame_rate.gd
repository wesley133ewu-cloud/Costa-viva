extends Node
## Dynamic resolution: lowers the 3D render scale while the device misses 60 FPS, restores it after.

const MIN_SCALE := 0.45

var max_scale := 1.0
var _wait := 4.0


static func next_scale(scale: float, fps: float, top: float) -> float:
	if fps < 54.0:
		scale -= 0.08
	elif fps >= 59.0:
		scale += 0.03
	return clampf(scale, MIN_SCALE, top)


func reset(top: float) -> void:
	max_scale = top
	get_viewport().scaling_3d_scale = top
	_wait = 4.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0
	var viewport := get_viewport()
	viewport.scaling_3d_scale = next_scale(viewport.scaling_3d_scale, Engine.get_frames_per_second(), max_scale)
