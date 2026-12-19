extends SceneTree
var m
var t := 0.0
var st := 0
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/door_" + n + ".png")
	print("shot door_", n)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 3.5:
		m._go_to("home")
		st = 2
	elif st == 2 and t > 6.0:
		m.player.global_position = Vector3(1.5, 0.86, 1.4)
		m.yaw = 0.0
		m.pitch = -0.05
		st = 3
	elif st == 3 and t > 6.8:
		print("DOOR_IN open rotation=%.2f valid=%s" % [m.home_door_mi.rotation.y, is_instance_valid(m.home_door_mi)])
		_shot("open")
		# نفس تويين الإغلاق اللي بيشتغل وانت خارج
		m._door_tw = m.create_tween()
		m._door_tw.tween_property(m.home_door_mi, "rotation:y", 0.0, 0.5)
		st = 4
	elif st == 4 and t > 7.05:
		_shot("closing")
		print("DOOR_MID rotation=%.2f" % m.home_door_mi.rotation.y)
		st = 5
	elif st == 5 and t > 7.8:
		_shot("closed_inside")
		print("DOOR_CLOSED rotation=%.2f" % m.home_door_mi.rotation.y)
		m._go_to("street")
		st = 6
	elif st == 6 and t > 10.0:
		m.player.global_position = Vector3(-4.2, 0.86, -1.9)
		m.yaw = 0.0
		st = 7
	elif st == 7 and t > 10.8:
		_shot("closed_from_street")
		print("DONE")
		return true
	return false
