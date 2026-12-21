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
	# تفاصيل موديل الجار
	for nm in ["npc_male_2", "npc_female_2"]:
		var arr: Array = m.world.find_children(nm + "*", "Node3D", true, false)
		if arr.size() > 0:
			var root_n := arr[0] as Node3D
			print("NPC ", nm, " children:")
			for ch in root_n.get_children():
				var c3 := ch as Node3D
				var txt := "   " + String(ch.name) + " " + ch.get_class()
				if c3 != null:
					txt += " pos=" + str(c3.position)
				print(txt)
				for g in ch.get_children():
					var g3 := g as Node3D
					if g3 != null:
						print("      " + String(g.name) + " pos=" + str(g3.position))
	m.player.global_position = Vector3(0.6, 0.9, 5.0)
	m.yaw = PI
	m.player.rotation.y = PI
	await _frames(8)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/white_thing.png")
	quit(0)
