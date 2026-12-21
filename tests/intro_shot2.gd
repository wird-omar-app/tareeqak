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
	m._dismiss_start(false)
	# 0.8 + 3.2 = 4.0s لحد ما صوت الام يشتغل، نستنى شوية فوقهم
	var t := 0.0
	while t < 25.0:
		await process_frame
		t += 0.016
		if m.sfx_player != null and m.sfx_player.playing:
			break
	var playing: bool = m.sfx_player != null and m.sfx_player.playing
	print("SHOT pos=", m.player.global_position, " loc=", m.location, " voice_playing=", playing)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/intro_mom.png")
	quit(0)
