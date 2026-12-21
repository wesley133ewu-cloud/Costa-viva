extends Node3D
## Rigged human (Microsoft Rocketbox, MIT) with idle, walk, run and jump. Faces -Z.
## `appearance` is the customization point: model today, clothes and accessories later.

const DIR := "res://assets/characters/%s/"

static var _libraries := {}
static var _materials := {}

var player := AnimationPlayer.new()
var clip_speed := {"walk": 1.0, "run": 3.5}
var _current := ""


func setup(appearance: String) -> void:
	var folder := DIR % appearance
	var model: Node3D = load(folder + "model.fbx").instantiate()
	model.rotation.y = PI
	add_child(model)
	for node in model.find_children("*", "AnimationPlayer", true, false):
		node.free()
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var source: String = mesh.mesh.surface_get_material(i).resource_name
			mesh.set_surface_override_material(i, _material(folder, source))
	var gender := appearance.substr(0, 1)
	if not _libraries.has(gender):
		_libraries[gender] = _load_library(gender, model)
	var library: AnimationLibrary = _libraries[gender][0]
	clip_speed.merge(_libraries[gender][1], true)
	model.add_child(player)
	player.add_animation_library("", library)
	play("idle", 1.0, 0.0)
	player.seek(randf() * 2.0, true)


static func _material(folder: String, source: String) -> StandardMaterial3D:
	var part := "hair" if source.ends_with("opacity") else ("head" if source.ends_with("head") else "body")
	var key := folder + part
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.roughness = 0.75
		material.albedo_texture = load(folder + part + (".png" if part == "hair" else ".jpg"))
		if part == "hair":
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			material.alpha_scissor_threshold = 0.35
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		elif ResourceLoader.exists(folder + part + "_normal.png"):
			material.normal_enabled = true
			material.normal_texture = load(folder + part + "_normal.png")
		_materials[key] = material
	return _materials[key]


## Copies the clips onto one library, keeping bone rotations and the hip height only.
static func _load_library(gender: String, model: Node) -> Array:
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var library := AnimationLibrary.new()
	var speeds := {}
	for clip in ["idle", "walk", "run", "talk", "sit", "phone"]:
		var path := "res://assets/anim/%s_%s.fbx" % [gender, clip]
		if not ResourceLoader.exists(path):
			continue
		var scene: Node = load(path).instantiate()
		var source: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var animation: Animation = source.get_animation(source.get_animation_list()[0]).duplicate(true)
		scene.free()
		for t in range(animation.get_track_count() - 1, -1, -1):
			var bone := str(animation.track_get_path(t)).get_slice(":", 1)
			var type := animation.track_get_type(t)
			# Helper nodes and bones the character does not have.
			if skeleton.find_bone(bone) < 0:
				animation.remove_track(t)
			elif type == Animation.TYPE_POSITION_3D and bone == "Bip01":
				var count := animation.track_get_key_count(t)
				var first: Vector3 = animation.track_get_key_value(t, 0)
				var last: Vector3 = animation.track_get_key_value(t, count - 1)
				if clip == "walk" or clip == "run":
					speeds[clip] = Vector2(last.x - first.x, last.z - first.z).length() / animation.length
				# Play in place: the body moves the character, not the clip.
				for k in count:
					var value: Vector3 = animation.track_get_key_value(t, k)
					animation.track_set_key_value(t, k, Vector3(first.x, value.y, first.z))
			elif type != Animation.TYPE_ROTATION_3D:
				animation.remove_track(t)
		animation.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(clip, animation)
	return [library, speeds]


func play(clip: String, rate: float, blend := 0.25) -> void:
	if clip != _current:
		_current = clip
		player.play(clip, blend)
	player.speed_scale = rate


## `action` is the clip used while standing still.
func animate(speed: float, grounded: bool, action := "idle") -> void:
	if not grounded:
		# No jump clip in the set: hold a stride pose while airborne.
		if _current != "jump":
			_current = "jump"
			var clip := "run" if player.has_animation("run") else "walk"
			player.play(clip, 0.15)
			player.seek(player.get_animation(clip).length * 0.2, false)
		player.speed_scale = 0.06
	elif speed < 0.25:
		play(action if player.has_animation(action) else "idle", 1.0, 0.4)
	elif speed < 2.7 or not player.has_animation("run"):
		play("walk", clampf(speed / clip_speed.walk, 0.6, 1.9))
	else:
		play("run", clampf(speed / clip_speed.run, 0.7, 1.6))
