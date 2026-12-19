extends SceneTree

func _report(path: String) -> void:
	var ps: PackedScene = load(path)
	if ps == null:
		print(path, " -> LOAD FAILED")
		return
	var n = ps.instantiate()
	print("== ", path)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mm := mi as MeshInstance3D
		print(" mesh ", mm.name, " override=", mm.material_override, " surfaces=", mm.mesh.get_surface_count() if mm.mesh else -1)
		if mm.mesh:
			for i in mm.mesh.get_surface_count():
				var m: Material = mm.get_active_material(i)
				if m == null:
					print("   surf ", i, " = NULL")
				elif m is StandardMaterial3D:
					var sm := m as StandardMaterial3D
					print("   surf ", i, " std albedo=", sm.albedo_color, " tex=", (sm.albedo_texture != null), " vcol=", sm.vertex_color_use_as_albedo, " shading=", sm.shading_mode)
				else:
					print("   surf ", i, " other=", m.get_class())
	n.free()

func _init() -> void:
	_report("res://assets/models/player.glb")
	_report("res://assets/models/car_sedan.glb")
	_report("res://assets/models/bus.glb")
	quit(0)
