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
	await _frames(40)
	var ramps: Array = m.world.find_children("ExtStair*", "StaticBody3D", true, false)
	print("EXT_RAMPS=", ramps.size())
	for r in ramps:
		print("  ramp at ", (r as Node3D).global_position, " rotz ", (r as Node3D).rotation.z)
	var cams := [
		["a", Vector3(14.6, 1.65, 2.2), Vector3(10.6, 3.0, 9.9)],
		["b", Vector3(6.4, 1.65, 2.2), Vector3(11.2, 2.6, 9.9)],
		["c", Vector3(17.2, 1.65, 5.0), Vector3(10.8, 3.2, 9.9)],
	]
	for c in cams:
		var cam := Camera3D.new()
		cam.top_level = true
		m.add_child(cam)
		cam.fov = 58.0
		cam.global_position = c[1]
		cam.look_at(c[2], Vector3.UP)
		cam.current = true
		await _frames(6)
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/stairs_%s.png" % c[0])
		cam.queue_free()
		await _frames(2)
	quit(0)
