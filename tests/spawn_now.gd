extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _shot(path: String) -> void:
	await _frames(10)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)
func _run() -> void:
	await _frames(60)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(6)
	m._go_to("street")
	await _frames(40)
	print("SPAWN=", m.player.global_position, " yaw=", m.yaw)
	await _shot("/downloads/shots/s1_spawn.png")
	print("PERF1 dc=%d prims=%d" % [
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
	# العمارة من نص الشارع، واقف قصادها
	m.player.global_position = Vector3(12.0, 0.86, 0.5)
	m.yaw = PI
	m.pitch = -0.06
	m.player.rotation.y = m.yaw
	await _frames(24)
	await _shot("/downloads/shots/s2_apt.png")
	print("PERF2 dc=%d prims=%d" % [
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
	quit(0)
