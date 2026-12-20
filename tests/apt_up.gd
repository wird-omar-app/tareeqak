extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(640, 360)
	root.content_scale_size = Vector2i(640, 360)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _run() -> void:
	for i in 70:
		await process_frame
	m.autopilot = false
	m._dismiss_start(true)
	for i in 5:
		await process_frame
	m._go_to("street")
	for i in 40:
		await process_frame
	var space: PhysicsDirectSpaceState3D = m.player.get_world_3d().direct_space_state
	print("UP-RAYS من y=1.0 عند x=31.0 (الصرم)")
	for z in [14.6, 15.5, 16.5, 17.5, 18.5, 19.6, 20.5]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(31.0, 1.0, z), Vector3(31.0, 22.0, z))
		var h := space.intersect_ray(q)
		if h.is_empty():
			print("  z=%.1f  مفيش رد" % z)
		else:
			print("  z=%.1f  y=%.2f  %s" % [z, h["position"].y, str(h["collider"].get_path())])
	print("UP-RAYS من نقطة الوقفة (31.0, 3.95, 19.60)")
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(31.0, 3.95, 19.60), Vector3(31.0, 22.0, 19.60))
	var h2 := space.intersect_ray(q2)
	if h2.is_empty():
		print("  مفيش رد — مفيش سقف فوقه")
	else:
		print("  y=%.2f  %s" % [h2["position"].y, str(h2["collider"].get_path())])
	print("DOWN-RAYS من y=14 لكل z (منسوب البلاطات)")
	for z in [14.6, 16.5, 18.0, 19.6, 21.0]:
		var q3 := PhysicsRayQueryParameters3D.create(Vector3(31.0, 14.0, z), Vector3(31.0, -1.0, z))
		var h3 := space.intersect_ray(q3)
		if h3.is_empty():
			print("  z=%.1f  مفيش رد" % z)
		else:
			print("  z=%.1f  أول سطح تحت y=%.2f" % [z, h3["position"].y])
	quit(0)
