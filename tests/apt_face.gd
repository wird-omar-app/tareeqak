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
func _cam(pos: Vector3, look: Vector3, fov: float) -> Camera3D:
	var c := Camera3D.new()
	c.top_level = true
	c.fov = fov
	c.near = 0.05
	c.far = 400.0
	m.add_child(c)
	c.global_position = pos
	c.look_at(look, Vector3.UP)
	c.current = true
	return c
func _run() -> void:
	await _frames(55)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(5)
	m._go_to("street")
	await _frames(35)
	var c1 := _cam(Vector3(12.0, 1.75, 1.0), Vector3(12.0, 5.2, 10.0), 76.0)
	await _shot("/downloads/shots/s3_face.png")
	c1.global_position = Vector3(12.0, 1.65, 5.6)
	c1.look_at(Vector3(12.0, 1.75, 9.4), Vector3.UP)
	c1.fov = 70.0
	await _shot("/downloads/shots/s4_door.png")
	c1.global_position = Vector3(11.0, 1.75, -2.0)
	c1.look_at(Vector3(13.0, 5.0, 11.0), Vector3.UP)
	c1.fov = 74.0
	await _shot("/downloads/shots/s5_fromspawn.png")
	print("PERF dc=%d prims=%d" % [
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
	quit(0)
