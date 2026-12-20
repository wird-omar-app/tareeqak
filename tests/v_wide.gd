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
	# كاميرا مستقلة من فوق بتشوف الشارع كله
	var c := Camera3D.new()
	c.top_level = true
	c.fov = 62.0
	m.add_child(c)
	c.global_position = Vector3(6.0, 26.0, 26.0)
	c.look_at(Vector3(6.0, 0.0, 6.0), Vector3.UP)
	c.current = true
	await _frames(15)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/v_wide.png")
	quit(0)
