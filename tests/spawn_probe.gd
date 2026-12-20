extends SceneTree
var m
var t := 0.0
var st := 0
func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.6:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 4.0:
		var sp: Vector3 = m.player.global_position
		var shape := CapsuleShape3D.new()
		shape.radius = 0.34
		shape.height = 1.6
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = Transform3D(Basis(), sp)
		q.collision_mask = 0xFFFFFFFF
		var hits: Array = m.get_world_3d().direct_space_state.intersect_shape(q, 32)
		var names := []
		for h in hits:
			names.append(str(h.collider.name))
		print("SPAWN ", sp, " overlaps=", hits.size(), " ", names)
		# وحركة فعلية لقدام نص متر
		var before: Vector3 = sp
		m.player.velocity = Vector3(0, 0, 2.0)
		st = 2
	elif st == 2 and t > 5.6:
		print("MOVED ", m.player.global_position - Vector3(-4.6, 0.86, -1.3))
		quit(0)
		return true
	return false
