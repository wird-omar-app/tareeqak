extends SceneTree
var m

func _initialize() -> void:
	root.size = Vector2i(512, 288)
	root.content_scale_size = Vector2i(512, 288)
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
	await _frames(4)
	m._go_to("street")
	await _frames(30)
	print("=== DOOR TARGETS ===")
	var ab = load("res://scripts/apartment_building.gd")
	if m.apt_building != null:
		var ts: Array = ab.door_targets(m.apt_building)
		for t in ts:
			print("  ", t["id"], " pos=", t["pos"])
	print("=== HEIGHT MAP (y of first hit from above) ===")
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var zs := range(10, 25, 1)
	var xs := range(3, 22, 1)
	var hdr := "     "
	for x in xs:
		hdr += "%5d" % x
	print(hdr)
	for z in zs:
		var row := "z%3d " % z
		for x in xs:
			var q := PhysicsRayQueryParameters3D.create(Vector3(float(x), 25.0, float(z)), Vector3(float(x), -2.0, float(z)))
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				row += "    ."
			else:
				row += "%5.1f" % (hit["position"] as Vector3).y
		print(row)
	quit(0)
