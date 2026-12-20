extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(640, 360)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(50)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(5)
	m._go_to("street")
	await _frames(30)
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for z in [-9.0, -4.0, 0.0, 5.0, 10.0, 12.0, 14.0, 16.0, 17.3, 19.0, 22.0]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(12.0, 30.0, z), Vector3(12.0, -5.0, z))
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			print("z=%.1f  NO HIT" % z)
		else:
			var col: Node = hit["collider"]
			print("z=%.1f  y=%.2f  collider=%s" % [z, (hit["position"] as Vector3).y, col.name])
	# حدود العمارة في العالم
	if m.apt_building != null:
		var aabb := AABB()
		var first := true
		var stack: Array = [m.apt_building]
		while stack.size() > 0:
			var nd: Node = stack.pop_back()
			for ch in nd.get_children():
				stack.append(ch)
			if nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
				var b: AABB = (nd as MeshInstance3D).global_transform * (nd as MeshInstance3D).get_aabb()
				if first:
					aabb = b
					first = false
				else:
					aabb = aabb.merge(b)
		print("APT AABB min=", aabb.position, " max=", aabb.end)
	quit(0)
