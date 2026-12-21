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
	var sh := SphereShape3D.new()
	sh.radius = 0.22
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), p)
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
			if par != null:
				nm += "<" + String(par.name) + ">"
		names.append(nm)
	print("  probe ", p, " hits=", hits.size(), " ", names)
func _run() -> void:
	await _frames(55)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(3)
	m._go_to("street")
	await _frames(30)
	for z in [16.6, 16.9, 17.1, 17.4, 17.8, 18.2, 18.6, 19.0]:
		_probe(Vector3(12.6, 3.75, z))
	print("--- على يمين/شمال اللاندينج ---")
	for z in [17.4, 18.0, 18.6]:
		_probe(Vector3(11.4, 3.75, z))
	quit(0)
