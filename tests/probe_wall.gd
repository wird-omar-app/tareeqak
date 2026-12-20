extends SceneTree
# إيه اللي واقف على خط z≈10.3 عند مدخل العمارة؟ بنضرب شعاع أفقي وبنطبع اللي بيخبط فيه.
var m

func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	await _frames(40)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(4)
	m._go_to("street")
	await _frames(20)
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for x in [8.0, 10.0, 12.6, 14.0, 16.0, 20.0]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 1.0, 7.5), Vector3(x, 1.0, 12.0))
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			print("x=%.1f  مفيش خبط (الطريق فاضي)" % x)
			continue
		var col: Node = hit["collider"]
		var chain := String(col.name)
		var p := col.get_parent()
		var depth := 0
		while p != null and depth < 5:
			chain += " < " + String(p.name)
			p = p.get_parent()
			depth += 1
		print("x=%.1f  z=%.2f  %s" % [x, (hit["position"] as Vector3).z, chain])
	quit(0)
