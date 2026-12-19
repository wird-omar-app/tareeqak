extends SceneTree

func _init() -> void:
	var ps: PackedScene = load("res://assets/models/car_sedan.glb")
	if ps == null:
		print("LOAD FAILED")
		quit(1)
		return
	var n = ps.instantiate()
	var total := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mm := m as MeshInstance3D
		var a: AABB = mm.get_aabb()
		var g: AABB = mm.global_transform * a
		if first:
			total = g
			first = false
		else:
			total = total.merge(g)
		print("mesh ", mm.name, " aabb=", a.size, " mats=", mm.get_surface_override_material_count())
	print("TOTAL size=", total.size, " pos=", total.position)
	n.free()
	quit(0)
