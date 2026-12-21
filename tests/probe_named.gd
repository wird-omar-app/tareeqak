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
	await _frames(55)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(3)
	m._go_to("street")
	await _frames(45)
	var found: Array = []
	var stack: Array = [m.world]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D:
			var mi := nd as MeshInstance3D
			var ab: AABB = mi.global_transform * mi.get_aabb()
			var c: Vector3 = ab.get_center()
			if c.z > 6.2 and c.z < 10.2 and c.x > -2.5 and c.x < 3.5 and ab.size.y > 0.8:
				var nm := String(mi.name)
				var par := mi.get_parent()
				if par != null:
					nm += "<" + String(par.name) + ">"
				found.append("%s  x%.2f..%.2f y%.2f..%.2f z%.2f..%.2f" % [nm, ab.position.x, ab.end.x, ab.position.y, ab.end.y, ab.position.z, ab.end.z])
	print("CANDIDATES=", found.size())
	for f in found:
		print("  * ", f)
	quit(0)
