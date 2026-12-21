extends RefCounted
## Loads the protagonist (built-in or imported GLB/GLTF) and gives it the game's clips.

const DEFAULT_PATH := "res://assets/characters/hero/Superhero_Male_FullBody.gltf"
const CLASSIC_PATH := "res://assets/characters/player_gta.glb"
const LIBRARY_PATH := "res://assets/animations/ual1_standard.glb"
const HEIGHT := 1.8
const MAX_BYTES := 60 * 1024 * 1024
## Accepted clip names per action, best first (compared without case or "_loop").
const CLIPS := {
	"idle": ["idle", "parado"], "walk": ["walk", "andar"], "run": ["sprint", "run", "correr", "jog_fwd"],
	"jump": ["jump", "pular"], "punch": ["punch_jab", "punch", "soco", "empurrar"],
	"punch2": ["punch_cross"],
}

static var folder := "user://models/characters"


## "" is the default hero, "classic" the old one, anything else a file in `folder`.
static func choices() -> Array:
	var list := ["", "classic"]
	if DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			if file.get_extension().to_lower() in ["glb", "gltf"]:
				list.append(file)
	return list


## Returns {node, player, clips}, or an empty dictionary if the model cannot be used.
static func build(id: String) -> Dictionary:
	var node: Node3D
	if id == "" or id == "classic":
		node = (load(DEFAULT_PATH if id == "" else CLASSIC_PATH) as PackedScene).instantiate()
	else:
		node = _from_file(folder + "/" + id.get_file())
	if node == null:
		return {}
	if node.find_children("*", "MeshInstance3D", true, false).is_empty():
		node.free()
		return {}
	var players := node.find_children("*", "AnimationPlayer", true, false)
	var player: AnimationPlayer = players[0] if players else null
	var clips := _match(player)
	if not clips.has("idle") or not clips.has("walk"):
		player = _borrow_library(node, player)
		clips = _match(player)
	if not clips.has("idle") or not clips.has("walk"):
		node.free()
		return {}
	for kind in ["idle", "walk", "run", "jump"]:
		if clips.has(kind):
			player.get_animation(clips[kind]).loop_mode = Animation.LOOP_LINEAR
	_fit_height(node)
	return {"node": node, "player": player, "clips": clips}


## Validates and copies a picked file into `folder`. Returns its id, or "" on failure.
static func import_file(source: String) -> String:
	var file := FileAccess.open(source, FileAccess.READ)
	if file == null or file.get_length() < 20 or file.get_length() > MAX_BYTES:
		return ""
	var bytes := file.get_buffer(file.get_length())
	var extension := "glb" if bytes.slice(0, 4).get_string_from_ascii() == "glTF" else "gltf"
	DirAccess.make_dir_recursive_absolute(folder)
	var number := 1
	while FileAccess.file_exists("%s/modelo_%d.%s" % [folder, number, extension]):
		number += 1
	var id := "modelo_%d.%s" % [number, extension]
	var copy := FileAccess.open(folder + "/" + id, FileAccess.WRITE)
	if copy == null:
		return ""
	copy.store_buffer(bytes)
	copy.close()
	var built := build(id)
	if built.is_empty():
		DirAccess.remove_absolute(folder + "/" + id)
		return ""
	built.node.free()
	return id


static func _from_file(path: String) -> Node3D:
	if not FileAccess.file_exists(path):
		return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		return null
	return document.generate_scene(state) as Node3D


static func _match(player: AnimationPlayer) -> Dictionary:
	var found := {}
	if player == null:
		return found
	var names := {}
	for clip in player.get_animation_list():
		names[String(clip).to_lower().trim_suffix("_loop")] = String(clip)
	for kind in CLIPS:
		for wanted in CLIPS[kind]:
			if names.has(wanted):
				found[kind] = names[wanted]
				break
		if found.has(kind):
			continue
		for wanted in CLIPS[kind]:
			for short in names:
				if short.contains(wanted) and not found.has(kind):
					found[kind] = names[short]
	return found


## Copies the shared clips onto a model that uses the same skeleton (bone names).
static func _borrow_library(node: Node3D, player: AnimationPlayer) -> AnimationPlayer:
	var skeletons := node.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty() or skeletons[0].find_bone("pelvis") == -1:
		return player
	var skeleton: Skeleton3D = skeletons[0]
	if player != null:
		player.free()
	player = AnimationPlayer.new()
	player.name = "HeroAnimations" # An explicit name lets the model be duplicated.
	node.add_child(player)
	var path := String(node.get_path_to(skeleton))
	var source := (load(LIBRARY_PATH) as PackedScene).instantiate()
	var origin: AnimationPlayer = source.find_children("*", "AnimationPlayer", true, false)[0]
	var library := AnimationLibrary.new()
	for clip in origin.get_animation_list():
		var animation: Animation = origin.get_animation(clip).duplicate(true)
		for track in range(animation.get_track_count() - 1, -1, -1):
			var bone := String(animation.track_get_path(track).get_concatenated_subnames())
			var type := animation.track_get_type(track)
			# Rotations carry the motion; other offsets would deform a differently built body.
			var keep := type == Animation.TYPE_ROTATION_3D \
				or (type == Animation.TYPE_POSITION_3D and bone in ["root", "pelvis"])
			if keep and skeleton.find_bone(bone) != -1:
				animation.track_set_path(track, NodePath(path + ":" + bone))
			else:
				animation.remove_track(track)
		library.add_animation(clip, animation)
	source.free()
	player.add_animation_library("", library)
	return player


## Rescales models exported in other units. Uses bones, or mesh bounds without a skeleton.
static func _fit_height(node: Node3D) -> void:
	var low := INF
	var high := -INF
	for skeleton: Skeleton3D in node.find_children("*", "Skeleton3D", true, false):
		var to_root := _transform_to(skeleton, node)
		for bone in skeleton.get_bone_count():
			var y := (to_root * skeleton.get_bone_global_rest(bone)).origin.y
			low = minf(low, y)
			high = maxf(high, y)
	if low == INF:
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var box := _transform_to(mesh, node) * mesh.get_aabb()
			low = minf(low, box.position.y)
			high = maxf(high, box.end.y)
	var height := (high - low) * 1.08 # The top bone sits below the top of the head.
	if height > 0.001 and absf(height - HEIGHT) > HEIGHT * 0.15:
		node.scale *= HEIGHT / height


static func _transform_to(child: Node3D, ancestor: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = child
	while current != ancestor:
		if current is Node3D:
			result = current.transform * result
		current = current.get_parent()
	return result
