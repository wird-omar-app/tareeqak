extends SceneTree

func _one(path: String) -> void:
	var ps: PackedScene = load(path)
	if ps == null:
		print(path, " FAIL")
		return
	var n: Node3D = ps.instantiate()
	var a := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mm := mi as MeshInstance3D
		var bb: AABB = mm.transform * mm.get_aabb()
		a = bb if first else a.merge(bb)
		first = false
	print(path.get_file(), " size=", a.size, " min=", a.position)
	n.free()

func _init() -> void:
	for f in ["carton", "ac_unit", "gas_cylinder", "planter", "awning", "chair_wood", "laptop", "desk", "office_chair", "books", "bed"]:
		_one("res://assets/models/%s.glb" % f)
	quit(0)
