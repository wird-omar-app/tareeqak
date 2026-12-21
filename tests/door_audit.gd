extends SceneTree
# فحص أبواب وكيل الجرافيك: الأسماء، المحاور، وأصل كل نود.

func _dump(path: String) -> void:
	var ps: PackedScene = load(path)
	if ps == null:
		print("LOADFAIL ", path)
		return
	var root: Node3D = ps.instantiate()
	var all := AABB()
	var first := true
	var stack: Array = [root]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is Node3D:
			var n3 := nd as Node3D
			var p: Vector3 = n3.position
			var line := "  NODE " + String(nd.name) + " pos=" + str(p)
			if nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
				var b: AABB = (nd as MeshInstance3D).get_aabb()
				line += "  aabb=" + str(b.position) + " .. " + str(b.end)
				var w: AABB = n3.transform * b
				if first:
					all = w
					first = false
				else:
					all = all.merge(w)
			print(line)
	print("TOTAL_AABB ", path, "  min=", all.position, "  max=", all.end, "  size=", all.size)
	root.free()

func _initialize() -> void:
	for p in ["res://assets/doors/door_room.glb", "res://assets/doors/door_flat.glb",
			"res://assets/doors/door_shop.glb", "res://assets/doors/shutter_metal.glb"]:
		print("=== ", p)
		_dump(p)
	quit(0)
