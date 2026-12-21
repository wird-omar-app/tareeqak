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
	print("--- اول سطح فوق الارض عند x=12.6 (اللي اللاعب بيمشي عليه) ---")
	var z := 14.4
	while z <= 19.8:
		var q := PhysicsRayQueryParameters3D.create(Vector3(12.6, 0.30, z), Vector3(12.6, 12.0, z))
		q.collision_mask = 1
		q.exclude = [m.player.get_rid()]
		var h: Dictionary = st.intersect_ray(q)
		var y := -99.0
		var who := "-"
		if not h.is_empty():
			y = float((h["position"] as Vector3).y)
			var col = h["collider"]
			who = String(col.name) if col != null else "?"
		print("  z=", snapped(z, 0.1), " y=", snapped(y, 0.01), " by=", who)
		z += 0.3
	print("--- نفس الحاجة عند x=11.4 ---")
	z = 13.0
	while z <= 18.4:
		var q2 := PhysicsRayQueryParameters3D.create(Vector3(11.4, 0.30, z), Vector3(11.4, 12.0, z))
		q2.collision_mask = 1
		q2.exclude = [m.player.get_rid()]
		var h2: Dictionary = st.intersect_ray(q2)
		var y2 := -99.0
		if not h2.is_empty():
			y2 = float((h2["position"] as Vector3).y)
		print("  z=", snapped(z, 0.1), " y=", snapped(y2, 0.01))
		z += 0.4
	quit(0)
