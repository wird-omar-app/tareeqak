extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(2400, 1080)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(120)
	m.autopilot = false
	m._dismiss_start(true)
	m._go_to("street")
	await _frames(90)
	var kids: Array = m.world.get_children()
	for i in range(40, min(52, kids.size())):
		var k = kids[i]
		if not (k is MeshInstance3D):
			print("IDX %d %s cls=%s" % [i, k.name, k.get_class()])
			continue
		var mi := k as MeshInstance3D
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var col := ""
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var mat = mi.mesh.surface_get_material(0)
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				col = sm.albedo_color.to_html(false) + " tex=" + (sm.albedo_texture.resource_path if sm.albedo_texture else "none")
		print("IDX %d %s ctr=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f) col=%s" % [i, mi.name, ab.get_center().x, ab.get_center().y, ab.get_center().z, ab.size.x, ab.size.y, ab.size.z, col])
	quit(0)
