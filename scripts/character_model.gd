extends Node3D
## Protagonista humano realista com rig e ciclos CC0 importados em GLB.

const IDLE_SCENE: PackedScene = preload("res://models/sam-idle.glb")
const WALK_SCENE: PackedScene = preload("res://models/sam-walk.glb")

var _idle: Node3D
var _walk: Node3D
var _idle_player: AnimationPlayer
var _walk_player: AnimationPlayer
var _walking := false


func _ready() -> void:
	_idle = IDLE_SCENE.instantiate() as Node3D
	_walk = WALK_SCENE.instantiate() as Node3D
	add_child(_idle)
	add_child(_walk)
	_idle_player = _find_animation_player(_idle)
	_walk_player = _find_animation_player(_walk)
	_play_first_loop(_idle_player)
	_play_first_loop(_walk_player)
	_walk.visible = false


func animate(speed: float, grounded: bool, _delta: float) -> void:
	var moving := grounded and speed > 0.35
	if moving != _walking:
		_walking = moving
		_idle.visible = not moving
		_walk.visible = moving
	if moving and _walk_player != null:
		_walk_player.speed_scale = clampf(speed / 1.3, 0.8, 2.8)


func _find_animation_player(root: Node) -> AnimationPlayer:
	var found := root.find_children("*", "AnimationPlayer", true, false)
	if found.is_empty():
		return null
	return found[0] as AnimationPlayer


func _play_first_loop(player: AnimationPlayer) -> void:
	if player == null:
		return
	for animation_name in player.get_animation_list():
		if animation_name != "RESET":
			player.play(animation_name)
			return
