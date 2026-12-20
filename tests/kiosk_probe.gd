extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(110)
	m.autopilot = false
	m._dismiss_start(true)
	m._go_to("street")
	await _frames(100)
	var p := Vector3(-12.4, 1.40, -4.75)
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.has_point(p) and ab.size.x < 12.0:
			print("BOX %s path=%s ctr=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f)" % [mi.name, mi.get_path(), ab.get_center().x, ab.get_center().y, ab.get_center().z, ab.size.x, ab.size.y, ab.size.z])
	quit(0)
