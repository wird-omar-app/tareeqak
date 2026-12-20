extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(2400, 1080)
	root.content_scale_size = Vector2i(2400, 1080)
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
	m._apply_time_of_day(true)
	m._go_to("street")
	await _frames(100)
	# نمثّل إن اللاعب خلّص أول درس — عشان الهدف الحالي يبقى هدف في الشارع
	m.lesson_done[1] = true
	m.stats["obj_done"] = ["learn"]
	m.player.global_position = Vector3(-4.6, 0.86, -1.3)
	m.yaw = -1.259
	m.pitch = -0.02
	m.player.rotation.y = m.yaw
	await _frames(40)
	print("OBJ ", m.obj_cur)
	print("PANEL ", m.lbl_mission.text)
	print("MARKER ", m.obj_marker.visible if m.obj_marker != null else "none")
	await _frames(4)
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/ph_objective.png")
	print("shot objective")
	quit(0)
