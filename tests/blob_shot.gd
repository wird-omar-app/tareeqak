extends SceneTree
var m
var t := 0.0
var st := 0
var cam: Camera3D
func _initialize() -> void:
	root.size = Vector2i(1200, 800)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.6:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 2.6:
		cam = Camera3D.new()
		cam.top_level = true
		cam.fov = 45.0
		var pp: Vector3 = m.player.global_position
		cam.position = Vector3(pp.x, pp.y + 3.4, pp.z + 2.2)
		cam.rotation = Vector3(-1.15, 0.0, 0.0)
		m.add_child(cam)
		cam.current = true
		st = 2
	elif st == 2 and t > 3.4:
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/_blob_check.png")
		print("blob shot saved")
		quit(0)
		return true
	return false
