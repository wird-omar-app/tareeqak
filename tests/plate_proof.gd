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
	m._go_to("street")
	await _frames(45)
	var plates: Array = m.world.find_children("*Plate*", "MeshInstance3D", true, false)
	print("PLATES=", plates.size())
	for i in min(6, plates.size()):
		var pl := plates[i] as Node3D
		print("  ", pl.name, " ", pl.global_position)
	var cam := Camera3D.new()
	cam.top_level = true
	m.add_child(cam)
	cam.fov = 40.0
	# ورا العربية اللي عند x=-20 (الرصيف 5.95)
	cam.global_position = Vector3(-15.6, 1.25, 5.95)
	cam.look_at(Vector3(-20.0, 0.55, 5.95), Vector3.UP)
	await _shot(cam, "/downloads/shots/plate_rear2.png")
	# قدام العربية اللي عند x=-34
	cam.global_position = Vector3(-38.6, 1.25, 5.95)
	cam.look_at(Vector3(-34.0, 0.55, 5.95), Vector3.UP)
	await _shot(cam, "/downloads/shots/plate_front2.png")
	quit(0)
