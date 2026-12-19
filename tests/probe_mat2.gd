extends SceneTree

func _one(path: String) -> void:
	var ps: PackedScene = load(path)
	if ps == null:
		print(path, " FAIL")
		return
	var n = ps.instantiate()
	print("== ", path.get_file())
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mm := mi as MeshInstance3D
		if mm.mesh == null:
			continue
		for i in mm.mesh.get_surface_count():
			var m: Material = mm.get_active_material(i)
			if m is StandardMaterial3D:
				var sm := m as StandardMaterial3D
				print("  ", mm.name, " s", i, " alb=", sm.albedo_color, " tex=", (sm.albedo_texture != null), " metal=", sm.metallic, " rough=", sm.roughness)
	n.free()

func _init() -> void:
	_one("res://assets/models/awning.glb")
	_one("res://assets/models/bus.glb")
	quit(0)
