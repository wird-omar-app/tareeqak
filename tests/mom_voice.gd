extends SceneTree
var m
func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(45)
	m.autopilot = false
	var exists := ResourceLoader.exists("res://assets/sfx/mom_wakeup.wav")
	print("FILE_EXISTS=", exists)
	m._dismiss_start(true)
	await _frames(3)
	m._home_intro()
	var playing := false
	var has_stream := false
	var t := 0.0
	while t < 6.0:
		await process_frame
		t += 0.016
		if m.sfx_player != null and m.sfx_player.playing:
			playing = true
			has_stream = m.sfx_player.stream != null
			break
	print("STREAM=", has_stream, " PLAYING=", playing, " INTRO=", m.intro_done)
	print("SPAWN=", m.player.global_position)
	var ok := (has_stream and playing) if exists else (not playing)
	print("RESULT=", "PASS" if ok else "FAIL")
	quit(0)
