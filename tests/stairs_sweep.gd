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
	await _frames(30)
	var st: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	print("--- سطح السلم عند x=12.6 ---")
	var z := 14.0
	while z <= 19.6:
		var q := PhysicsRayQueryParameters3D.create(Vector3(12.6, 8.0, z), Vector3(12.6, -1.0, z))
		q.collision_mask = 1
		q.exclude = [m.player.get_rid()]
		var h: Dictionary = st.intersect_ray(q)
		var y := -99.0
		var who := "-"
		if not h.is_empty():
			y = float((h["position"] as Vector3).y)
			var col = h["collider"]
			who = String(col.name) if col != null else "?"
		print("  z=", snapped(z, 0.1), " surface_y=", snapped(y, 0.01), " by=", who)
		z += 0.3
	quit(0)
