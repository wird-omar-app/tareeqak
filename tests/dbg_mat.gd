extends SceneTree
func _initialize() -> void:
	var ps: PackedScene = load("res://assets/people/woman_casual.glb")
	var root := ps.instantiate()
	root.add_child(root)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		for si in m.mesh.get_surface_count():
			var mat = m.mesh.surface_get_material(si)
			print(m.name, " surf", si, " mat=", mat.resource_name if mat else "null", " tex=", (mat.albedo_texture != null) if mat is StandardMaterial3D else "?")
	print("DONE")
	quit()
