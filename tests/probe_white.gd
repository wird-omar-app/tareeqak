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
	await _frames(40)
	var st: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for p in [Vector3(0.6, 1.0, 7.9), Vector3(0.6, 1.5, 7.9), Vector3(1.4, 1.0, 7.9), Vector3(0.0, 0.6, 7.9)]:
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.3, 0.3, 0.3)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sh
		q.transform = Transform3D(Basis(), p)
		q.collision_mask = 1
		var hits: Array = st.intersect_shape(q, 6)
		var names: Array = []
		for h in hits:
			var col = h["collider"]
			var nm := "?"
			if col != null:
				nm = String(col.name)
				var par = col.get_parent()
				if par != null:
					nm += "<" + String(par.name) + ">"
			names.append(nm)
		print("P ", p, " -> ", names)
	# ميشات قريبة من النقطة دي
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
			if c.z > 6.0 and c.z < 10.0 and c.x > -2.0 and c.x < 3.0 and ab.size.y > 1.0:
				found.append("%s x%.1f..%.1f y%.1f..%.1f z%.1f..%.1f" % [mi.name, ab.position.x, ab.end.x, ab.position.y, ab.end.y, ab.position.z, ab.end.z])
	print("NEARBY meshes=", found.size())
	for f in found:
		print("   ", f)
	quit(0)
