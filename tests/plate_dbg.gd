extends SceneTree
var m
func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(50)
	var c = m._car(Vector3(-16.0, 0.02, -8.4), Color("#d8d2c2"), PI * 0.5)
	var kids: Array = c.find_children("Plate", "MeshInstance3D", true, false)
	print("DBG kids=", c.get_child_count(), " plates=", kids.size())
	for k in c.get_children():
		print("   child ", k.name, " ", k.get_class())
	var mod = c.get_child(0)
	var inv: Transform3D = c.global_transform.affine_inverse()
	var ab := AABB()
	var has := false
	var n := 0
	for mi in mod.find_children("*", "MeshInstance3D", true, false):
		n += 1
		var mm := mi as MeshInstance3D
		if mm.mesh == null:
			continue
		var a: AABB = inv * (mm.global_transform * mm.get_aabb())
		if has:
			ab = ab.merge(a)
		else:
			ab = a
			has = true
	print("DBG meshes=", n, " has=", has, " ab=", ab)
	quit(0)
