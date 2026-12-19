extends SceneTree
# اختبار: الكاميرا ما تكونش جوه أي مجسم في أي مكان في الشقة
var m
var t := 0.0
var st := 0
var spots := [
	Vector3(0, 0.86, 1.6), Vector3(-1.0, 0.86, 0.4), Vector3(1.2, 0.86, 0.6),
	Vector3(2.4, 0.86, 1.8), Vector3(-2.2, 0.86, -0.6), Vector3(0.4, 0.86, -1.2),
	Vector3(1.6, 0.86, -1.6), Vector3(-1.4, 0.86, 1.9),
]
var i := 0
var fails: Array = []
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 0.6:
		st = 1
		m.autopilot = true
		m._dismiss_start(true)
	if st == 1 and t > 1.4 + float(i) * 0.45 and i < spots.size():
		var p: Vector3 = spots[i]
		if i == 0:
			m.player.global_position = p
		else:
			m.player.global_position = p
		var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
		var shape := SphereShape3D.new()
		shape.radius = 0.14
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = Transform3D(Basis(), m.cam.global_position)
		q.exclude = [m.player.get_rid()]
		var hits := space.intersect_shape(q, 1)
		print("spot ", i, " pos=", p, " cam=", m.cam.global_position, " hits=", hits.size())
		if not hits.is_empty():
			fails.append(p)
		i += 1
	if i >= spots.size() and t > 1.4 + float(spots.size()) * 0.45 + 0.4:
		print("CAM_FAILS=", fails.size(), " ", fails)
		print("TEST_DONE")
		return true
	return false
