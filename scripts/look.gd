extends RefCounted
## Clothes and hair of the default protagonist: a recoloured texture and simple meshes on the head.

const OUTFITS := {
	"praia": preload("res://assets/characters/hero/outfit_praia.png"),
	"social": preload("res://assets/characters/hero/outfit_social.png"),
	"noite": preload("res://assets/characters/hero/outfit_noite.png"),
	"rubro": preload("res://assets/characters/hero/outfit_rubro.png"),
	"atleta": preload("res://assets/characters/hero/outfit_atleta.png"),
}
const TINTS := {"preto": Color("17120f"), "castanho": Color("4a2a15"), "loiro": Color("c79a4e"), "ruivo": Color("8c3414")}


static func apply(model: Node3D, outfit: String, hair: String, tint: String) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or mesh.has_meta("hair"):
			continue
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface)
			if material == null or material.resource_name != "MI_Superhero_Male":
				continue
			var clothes: StandardMaterial3D = null
			if OUTFITS.has(outfit):
				clothes = material.duplicate()
				clothes.albedo_texture = OUTFITS[outfit]
			mesh.set_surface_override_material(surface, clothes)
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty() or skeletons[0].find_bone("Head") == -1:
		return
	var old: Node = skeletons[0].get_node_or_null("Hair")
	if old:
		old.name = "HairOld"
		old.queue_free()
	if hair == "":
		return
	var holder := BoneAttachment3D.new()
	holder.name = "Hair"
	holder.bone_name = "Head"
	skeletons[0].add_child(holder)
	var material := StandardMaterial3D.new()
	material.albedo_color = TINTS.get(tint, TINTS.preto)
	material.roughness = 1.0
	match hair:
		"curto":
			_dome(holder, material, 0.108, Vector3(0, 0.138, -0.004), Vector3(1.0, 0.82, 1.14))
		"black":
			var ball := _dome(holder, material, 0.145, Vector3(0, 0.185, -0.028), Vector3(1.0, 0.86, 1.0))
			(ball.mesh as SphereMesh).is_hemisphere = false
			(ball.mesh as SphereMesh).height = 0.29
		"moicano":
			_dome(holder, material, 0.104, Vector3(0, 0.138, -0.004), Vector3(0.96, 0.7, 1.12))
			for angle in [-0.5, -0.1, 0.3, 0.7, 1.1]:
				var tuft := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(0.03, 0.09, 0.05)
				box.material = material
				tuft.mesh = box
				tuft.position = Vector3(0, 0.135 + cos(angle) * 0.095, -sin(angle) * 0.11)
				tuft.rotation.x = -angle
				tuft.set_meta("hair", true)
				holder.add_child(tuft)


static func _dome(holder: Node3D, material: Material, radius: float, at: Vector3, stretch: Vector3) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius
	sphere.is_hemisphere = true
	sphere.radial_segments = 16
	sphere.rings = 8
	sphere.material = material
	var mesh := MeshInstance3D.new()
	mesh.mesh = sphere
	mesh.position = at
	mesh.scale = stretch
	mesh.set_meta("hair", true)
	holder.add_child(mesh)
	return mesh
