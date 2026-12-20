extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(110)
	m.autopilot = false
	m._dismiss_start(true)
	m.clock_min = 10.0 * 60.0
	m._go_to("street")
	await _frames(90)
	# ١) الهدف الأول لسه متعلمش
	m.lesson_done[1] = false
	m.stats["obj_done"] = []
	m._obj_refresh()
	print("T1 obj=", String(m.obj_cur.get("id", "?")), " panel=", m.lbl_mission.text.replace("\n", " | "))
	# ٢) بنخلّص الدرس -> لازم ينتقل لوحده للهدف اللي بعده
	m.lesson_done[1] = true
	await _frames(30)
	print("T2 obj=", String(m.obj_cur.get("id", "?")), " panel=", m.lbl_mission.text.replace("\n", " | "))
	print("T2 done=", m.stats.get("obj_done", []))
	# ٣) بنقدّم في شركة -> لازم ينتقل للمقابلة
	m.stats["interview_company"] = "technova"
	await _frames(30)
	print("T3 obj=", String(m.obj_cur.get("id", "?")), " panel=", m.lbl_mission.text.replace("\n", " | "))
	# ٤) بنتوقف في مكان تاني -> المسافة تتحول لاسم المكان
	m._go_to("home")
	await _frames(80)
	print("T4 loc=", m.location, " obj=", String(m.obj_cur.get("id", "?")), " panel=", m.lbl_mission.text.replace("\n", " | "), " marker=", m.obj_marker.visible)
	quit(0)
