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
func _run() -> void:
	await _frames(70)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(6)
	m._go_to("street")
	await _frames(45)
	m.controls_locked = false
	m.driving = false
	m.sitting = false
	print("SPAWN=(%.2f,%.2f,%.2f) yaw=%.2f" % [m.player.global_position.x, m.player.global_position.y, m.player.global_position.z, m.yaw])
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/walk_start.png")
	m.joy_touch = 1
	# خطوة ١: ناحية +x
	m.move_input = Vector2(0, -1)
	for i in 220:
		await process_frame
		if i % 55 == 0:
			print("  خطوة %d: (%.1f,%.2f,%.1f)" % [i, m.player.global_position.x, m.player.global_position.y, m.player.global_position.z])
	print("  بعد المشي للأمام: (%.1f,%.2f,%.1f)" % [m.player.global_position.x, m.player.global_position.y, m.player.global_position.z])
	m.move_input = Vector2.ZERO
	m.joy_touch = -1
	# نظرة على العمارة
	m.player.global_position = Vector3(31.0, 0.86, 4.0)
	m.yaw = PI
	m.pitch = 0.02
	m.player.rotation.y = m.yaw
	await _frames(25)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/walk_apt.png")
	print("APT_FROM_ROAD ok")
	quit(0)
