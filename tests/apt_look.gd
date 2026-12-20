extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(960, 540)
	root.content_scale_size = Vector2i(960, 540)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(60)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(4)
	m._go_to("street")
	await _frames(35)
	m.player.global_position = Vector3(31.0, 3.96, 18.46)
	m.yaw = PI
	m.pitch = -0.15
	m.player.rotation.y = m.yaw
	await _frames(15)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/apt_stall.png")
	m.yaw = 0.0
	m.player.rotation.y = 0.0
	await _frames(10)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/apt_stall2.png")
	quit(0)
