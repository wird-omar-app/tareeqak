extends SceneTree
var m
func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _probe(p: Vector3) -> void:
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.5, 1.4, 0.3)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.85, 0))
	q.collision_mask = 1
	q.exclude = [m.player.get_rid()]
	var st: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var hits: Array = st.intersect_shape(q, 8)
	var names: Array = []
	for h in hits:
		var col = h["collider"]
		var nm := "?"
		if col != null:
			nm = String(col.name)
			var par = col.get_parent()
			if par != null and String(par.name) != "":
				nm += "<" + String(par.name) + ">"
		names.append(nm)
	print("  z=", snapped(p.z, 0.01), " hits=", hits.size(), " ", names)
func _run() -> void:
	await _frames(55)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(3)
	m._go_to("street")
	await _frames(30)
	var z := 11.6
	while z <= 12.8:
		_probe(Vector3(12.6, 0.0, z))
		z += 0.2
	print("--- على يمين وشمال x ---")
	for x in [11.4, 13.8]:
		_probe(Vector3(x, 0.0, 12.2))
	quit(0)
