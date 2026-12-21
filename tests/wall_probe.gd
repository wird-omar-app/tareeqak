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
	for x in [-6.0, 0.5, 18.0]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(float(x), 1.4, 8.0), Vector3(float(x), 1.4, 14.0))
		q.collision_mask = 1
		var h: Dictionary = st.intersect_ray(q)
		var z := -1.0
		var nm := "-"
		if not h.is_empty():
			z = float((h["position"] as Vector3).z)
			var col = h["collider"]
			nm = String(col.name) if col != null else "?"
		print("WALL x=", x, " first_hit_z=", snapped(z, 0.01), " by=", nm)
	for d in m.doors:
		var nd = d["node"]
		if nd != null:
			print("DOOR ", d["id"], " pos=", (nd as Node3D).global_position)
	quit(0)
