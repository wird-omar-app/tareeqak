extends SceneTree
var m
var t := 0.0
var st := 0
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 0.6:
		st = 1
		m.autopilot = true
		m._dismiss_start(true)
	if st == 1 and t > 3.2:
		st = 2
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/fps-home.png")
		print("home fps=", Engine.get_frames_per_second(), " label=", m.fps_label.text)
	if st == 2 and t > 3.6:
		st = 3
		m._go_to("street")
	if st == 3 and t > 7.0:
		st = 4
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/fps-street.png")
		print("street fps=", Engine.get_frames_per_second(), " label=", m.fps_label.text)
		return true
	return false
