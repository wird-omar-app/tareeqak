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
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 3.5:
		m._go_to("home")
		st = 2
	elif st == 2 and t > 6.0:
		# نمشي ناحية السرير ٢ ثانية
		m.player.global_position = Vector3(0.6, 0.86, -1.2)
		m.yaw = 0.0
		m.move_input = Vector2(0, -1)
		st = 3
	elif st == 3 and t > 9.0:
		var p: Vector3 = m.player.global_position
		print("WALK_BED pos=(%.2f,%.2f,%.2f)  (bed x -3.4..-1.4 z -2.9..-1.4)" % [p.x, p.y, p.z])
		# نمشي ناحية الدولاب
		m.player.global_position = Vector3(1.2, 0.86, 0.55)
		m.yaw = -PI * 0.5
		m.move_input = Vector2(0, -1)
		st = 4
	elif st == 4 and t > 12.0:
		var p: Vector3 = m.player.global_position
		print("WALK_WARDROBE pos=(%.2f,%.2f,%.2f)  (wardrobe x 2.84..3.46)" % [p.x, p.y, p.z])
		print("DONE")
		return true
	return false
