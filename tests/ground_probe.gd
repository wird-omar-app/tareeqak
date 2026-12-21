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
	for z in [2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(-6.0, 6.0, float(z)), Vector3(-6.0, -1.0, float(z)))
		q.collision_mask = 1
		var h: Dictionary = st.intersect_ray(q)
		var y := -99.0
		if not h.is_empty():
			y = float((h["position"] as Vector3).y)
		print("  x=-6 z=", z, " ground_y=", snapped(y, 0.01))
	quit(0)
