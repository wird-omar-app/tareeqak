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
	var x := -8.0
	var line := ""
	while x <= 8.0:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 1.4, 8.2), Vector3(x, 1.4, 14.0))
		q.collision_mask = 1
		var h: Dictionary = st.intersect_ray(q)
		var z := -1.0
		if not h.is_empty():
			z = float((h["position"] as Vector3).z)
		line += "%.1f:%s  " % [x, ("none" if z < 0.0 else "%.2f" % z)]
		x += 0.5
	print("SCAN ", line)
	# نفس الحاجة على ارتفاع 3م (فوق الأبواب) للتأكد إن الفتحة كاملة الارتفاع
	var x2 := -8.0
	var line2 := ""
	while x2 <= 8.0:
		var q2 := PhysicsRayQueryParameters3D.create(Vector3(x2, 3.2, 8.2), Vector3(x2, 3.2, 14.0))
		q2.collision_mask = 1
		var h2: Dictionary = st.intersect_ray(q2)
		line2 += "%.1f:%s  " % [x2, ("none" if h2.is_empty() else "%.2f" % float((h2["position"] as Vector3).z))]
		x2 += 1.0
	print("SCAN3 ", line2)
	quit(0)
