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
	await _frames(100)
	m.autopilot = false
	m._dismiss_start(true)
	m._go_to("street")
	await _frames(80)
	# قاعدة السلم: العالم = (32.5, ?, 17.4) — نقف جنوبها ونمشي ناحية -z
	m.player.global_position = Vector3(32.5, 1.30, 20.0)
	m.yaw = 0.0
	m.pitch = 0.0
	m.player.rotation.y = 0.0
	m.player.velocity = Vector3.ZERO
	await _frames(20)
	print("START y=%.3f floor=%s" % [m.player.global_position.y, str(m.player.is_on_floor())])
	m.move_input = Vector2(0, -1)
	var peak: float = m.player.global_position.y
	for i in 200:
		await process_frame
		peak = maxf(peak, m.player.global_position.y)
		if i % 40 == 0:
			print("  t=%d pos=(%.1f,%.2f,%.2f) floor=%s" % [i, m.player.global_position.x, m.player.global_position.y, m.player.global_position.z, str(m.player.is_on_floor())])
	m.move_input = Vector2.ZERO
	print("PEAK_Y=%.3f END=(%.1f,%.2f,%.2f)" % [peak, m.player.global_position.x, m.player.global_position.y, m.player.global_position.z])
	await _frames(10)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/ph_apt_stairs.png")
	quit(0)
