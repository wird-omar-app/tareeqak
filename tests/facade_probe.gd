extends SceneTree
func _initialize() -> void:
	for f in DirAccess.get_files_at("res://assets/facades"):
		if not f.ends_with(".glb"):
			continue
		var ps: PackedScene = load("res://assets/facades/" + f)
		if ps == null:
			continue
		var n: Node3D = ps.instantiate()
		root.add_child(n)
		print("== ", f)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var ab: AABB = m.global_transform * m.get_aabb()
			print("   ", m.name, " z ", snapped(ab.position.z, 0.01), "..", snapped(ab.end.z, 0.01), " x ", snapped(ab.position.x, 0.01), "..", snapped(ab.end.x, 0.01), " y ", snapped(ab.position.y, 0.01), "..", snapped(ab.end.y, 0.01))
		n.queue_free()
	quit(0)
