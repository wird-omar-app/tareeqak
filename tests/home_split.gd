extends SceneTree
# اختبار تقسيم الشقة: الحيطة مصمتة، الباب بيفتح، واللاعب بيعدي من الأودة للصالة.
var m
var results: Array = []

func _initialize() -> void:
	root.size = Vector2i(640, 360)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _ok(name: String, cond: bool, detail := "") -> void:
	results.append({"name": name, "ok": cond, "detail": detail})

func _run() -> void:
	await _frames(50)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(4)
	m._go_to("home")
	await _frames(30)
	_ok("باب الأودة موجود", m.home_door != null)
	_ok("الشقة فيها باب داخلي", m.home_door.has_method("toggle"))
	# الحيطة مصمتة: شعاع أفقي عند x=-2.5 لازم يخبط
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(-2.5, 1.2, -1.6), Vector3(-2.5, 1.2, 1.0))
	_ok("الحيطة مصمتة (شعاع بيخبط)", not space.intersect_ray(q).is_empty())
	# عند الباب: الشعاع لازم يعدي والباب مفتوح
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(0.6, 1.2, -1.6), Vector3(0.6, 1.2, 1.0))
	_ok("الباب المقفول بيسدّ", not space.intersect_ray(q2).is_empty())
	m.home_door.open()
	await _frames(40)
	var q3 := PhysicsRayQueryParameters3D.create(Vector3(0.6, 1.2, -1.6), Vector3(0.6, 1.2, 1.0))
	_ok("الباب المفتوح بيعدّي", space.intersect_ray(q3).is_empty())
	_ok("الدفة بتلف", absf(m.home_door.swing) > 1.0, str(m.home_door.swing))

	var fails := 0
	for r in results:
		if not bool(r["ok"]):
			fails += 1
	print("")
	print("=========== HOME PARTITION ===========")
	print("TOTAL:  ", results.size())
	print("PASSED: ", results.size() - fails)
	print("FAILED: ", fails)
	for r in results:
		if not bool(r["ok"]):
			print("  FAIL: ", r["name"], "  ", r["detail"])
	print("=====================================")
	quit(1 if fails > 0 else 0)
