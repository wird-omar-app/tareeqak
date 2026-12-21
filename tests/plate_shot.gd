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
func _shot(cam: Camera3D, path: String) -> void:
	cam.current = true
	await _frames(5)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)
func _run() -> void:
	await _frames(55)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(3)
	var c1 = m._car(Vector3(-6.0, 0.02, -8.4), Color("#d8d2c2"), 0.0)
	var c2 = m._car(Vector3(2.0, 0.02, -8.4), Color("#8f2f2f"), 0.0)
	for c in [c1, c2]:
		for k in c.get_children():
			if String(k.name).begins_with("Plate"):
				print("PLATE ", k.name, " pos=", (k as Node3D).position)
	var cam := Camera3D.new()
	cam.top_level = true
	m.add_child(cam)
	cam.fov = 45.0
	cam.global_position = Vector3(-4.4, 1.35, -4.0)
	cam.look_at(Vector3(-6.0, 0.5, -6.2), Vector3.UP)
	await _shot(cam, "/downloads/shots/plate_front.png")
	cam.global_position = Vector3(0.4, 1.35, -12.6)
	cam.look_at(Vector3(2.0, 0.5, -10.6), Vector3.UP)
	await _shot(cam, "/downloads/shots/plate_rear.png")
	quit(0)
