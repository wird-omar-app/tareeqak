extends SceneTree
var m
var t := 0.0
var st := 0
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/" + n)
	print("shot ", n)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 0.6:
		st = 1
		m.autopilot = true
		m._dismiss_start(true)
	if st == 1 and t > 1.5:
		st = 2
		m.player.global_position = Vector3(1.1, 0.86, 1.5)
		m.player.rotation.y = 2.5
	if st == 2 and t > 2.3:
		st = 3
		_shot("home-a.png")
		m.player.global_position = Vector3(-0.2, 0.86, -0.4)
		m.player.rotation.y = 3.4
	if st == 3 and t > 3.1:
		st = 4
		_shot("home-b.png")
		m.player.global_position = Vector3(2.2, 0.86, 0.2)
		m.player.rotation.y = 2.0
	if st == 4 and t > 3.9:
		st = 5
		_shot("home-c.png")
		return true
	return false
