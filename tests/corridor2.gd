extends SceneTree
var m: Node3D
func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _free_at(p: Vector3, r: float) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = r
	shape.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), p + Vector3(0.0, 0.9, 0.0))
	q.collision_mask = 1
	q.exclude = [m.player.get_rid()]
	var st: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var hits: Array = st.intersect_shape(q, 1)
	return hits.is_empty()
func _run() -> void:
	await _frames(45)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(3)
	m._home_intro()
	await _frames(10)
	if m.home_door != null:
		m.home_door.open()
	await _frames(30)
	print("=== الممر (الباب مفتوح) ===")
	var path: Array = [Vector3(-0.9, 0.0, -1.5), Vector3(-0.9, 0.0, -1.0), Vector3(0.6, 0.0, -1.0), Vector3(0.6, 0.0, -0.5), Vector3(0.6, 0.0, -0.1)]
	var blocked := 0
	for p in path:
		var ok: bool = _free_at(p, 0.28)
		if not ok:
			blocked += 1
		print("  pt ", p, " free=", ok)
	var z := -1.40
	while z < -0.24:
		if not _free_at(Vector3(0.6, 0.0, z), 0.28):
			print("  BLOCKED x0.6 z ", snapped(z, 0.01))
			blocked += 1
		z += 0.05
	print("BLOCKED_COUNT=", blocked)
	print("RESULT=", "PASS" if blocked == 0 else "FAIL")
	quit(0)
