extends SceneTree

func _initialize() -> void:
	for path in ["res://assets/characters/m1/model.fbx", "res://assets/anim/m_walk.fbx"]:
		print("=== ", path)
		var scene: Node = load(path).instantiate()
		_dump(scene, "")
		scene.free()
	quit()

func _dump(node: Node, indent: String) -> void:
	var extra := ""
	if node is MeshInstance3D:
		var mats := []
		for i in node.mesh.get_surface_count():
			mats.append(node.mesh.surface_get_material(i).resource_name)
		extra = "%s aabb=%s verts=%d" % [mats, node.get_aabb(), node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()]
	if node is Skeleton3D:
		extra = "bones=%d" % node.get_bone_count()
		for n in ["Bip01", "Bip01 Pelvis", "Bip01 Head", "Bip01 L Foot", "Bip01 R Foot", "Bip01 L Toe0", "Bip01 L Thigh", "Bip01 L Calf", "Bip01 L UpperArm"]:
			var b: int = node.find_bone(n)
			if b >= 0:
				print("  bone ", n, " parent=", node.get_bone_parent(b), " grest=", node.get_bone_global_rest(b))
	if node is AnimationPlayer:
		for a in node.get_animation_list():
			var anim: Animation = node.get_animation(a)
			extra += " [%s len=%.2f tracks=%d]" % [a, anim.length, anim.get_track_count()]
			for t in anim.get_track_count():
				var p := str(anim.track_get_path(t))
				if p.ends_with(":Bip01") or p.ends_with("Pelvis") or t < 2:
					var k := anim.track_get_key_count(t)
					print("  track ", p, " type=", anim.track_get_type(t), " first=", anim.track_get_key_value(t, 0), " last=", anim.track_get_key_value(t, k - 1))
	print(indent, node.name, " (", node.get_class(), ") ", node.transform if node is Node3D else "", " ", extra)
	for child in node.get_children():
		_dump(child, indent + "  ")
