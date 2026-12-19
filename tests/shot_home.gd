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
	if st == 1 and t > 1.6:
		st = 2
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/home1.png")
		print("shot home1")
		# كاميرا تبص على السرير والشباك
		m.player.global_position = Vector3(0.4, 0.86, 2.4)
		m.player.rotation.y = PI
	if st == 2 and t > 2.4:
		st = 3
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/home2.png")
		print("shot home2")
		m.player.global_position = Vector3(-1.0, 0.86, 1.2)
		m.player.rotation.y = PI * 0.75
	if st == 3 and t > 3.2:
		st = 4
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/home3.png")
		print("shot home3")
		return true
	return false
