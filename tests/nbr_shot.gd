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
	await _frames(60)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(3)
	m._go_to("street")
	await _frames(45)
	var n := 0
	for nm in ["npc_male_1", "npc_male_2", "npc_male_3", "npc_male_4", "npc_female_1", "npc_female_2"]:
		var found: Array = m.world.find_children(nm + "*", "Node3D", true, false)
		print("NODE ", nm, " count=", found.size())
		n += found.size()
	print("NPC_TOTAL=", n)
	m.player.global_position = Vector3(-6.0, 0.9, 1.4)
	m.yaw = PI
	m.player.rotation.y = m.yaw
	await _frames(10)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/nbr_players_view.png")
	# كلوز أب على واحد منهم
	m.player.global_position = Vector3(-6.5, 0.9, 4.6)
	await _frames(6)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/nbr_closeup.png")
	quit(0)
