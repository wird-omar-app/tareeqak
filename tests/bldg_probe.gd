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
	for dirv in [Vector3(0,0,1), Vector3(0,0,-1), Vector3(1,0,0), Vector3(-1,0,0)]:
		for start in [Vector3(12.0, 1.5, 8.0), Vector3(12.0, 1.5, 20.0), Vector3(8.0, 1.5, 14.0), Vector3(18.0, 1.5, 14.0)]:
			var q := PhysicsRayQueryParameters3D.create(start, start + dirv * 14.0)
			q.collision_mask = 1
			var h: Dictionary = st.intersect_ray(q)
			if not h.is_empty():
				var p: Vector3 = h["position"]
				var col = h["collider"]
				print("from ", start, " dir ", dirv, " hit ", p, " by ", (String(col.name) if col != null else "?"))
	quit(0)
