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
	await _frames(55)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(3)
	var c = m._car(Vector3(-6.0, 0.02, -8.4), Color("#d8d2c2"), 0.0)
	var plates: Array = c.find_children("*Plate*", "MeshInstance3D", true, false)
	print("PLATES=", plates.size())
	var cam := Camera3D.new()
	cam.top_level = true
	m.add_child(cam)
	cam.fov = 50.0
	cam.global_position = Vector3(-2.6, 1.5, -3.6)
	cam.look_at(Vector3(-6.0, 0.45, -8.4), Vector3.UP)
	cam.current = true
	await _frames(6)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/plate_check.png")
	quit(0)
