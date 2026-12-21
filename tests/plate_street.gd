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
	m._go_to("street")
	await _frames(45)
	var plates: Array = m.world.find_children("*Plate*", "MeshInstance3D", true, false)
	print("STREET plates=", plates.size())
	for i in min(4, plates.size()):
		var pl := plates[i] as Node3D
		print("  ", pl.name, " pos=", pl.global_position)
	var cam := Camera3D.new()
	cam.top_level = true
	m.add_child(cam)
	cam.fov = 45.0
	cam.global_position = Vector3(-36.0, 1.6, 2.2)
	cam.look_at(Vector3(-34.0, 0.5, 5.95), Vector3.UP)
	cam.current = true
	await _frames(5)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/plate_street.png")
	quit(0)
