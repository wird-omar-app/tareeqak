extends SceneTree
var m
var t := 0.0
var st := 0
var acc := 0
var n := 0
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
func _dc() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
func _process(delta: float) -> bool:
	t += delta
	if st >= 2:
		acc += _dc()
		n += 1
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 5.0:
		if OS.get_environment("NOSHADOW") != "":
			if m.daylight != null:
				m.daylight.shadow_enabled = false
			m._apply_graphics_quality()
		print("PERF street dc=%d objs=%d prim=%d" % [_dc(), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
		acc = 0
		n = 0
		st = 2
	elif st == 2 and t > 6.0:
		print("PERF street avg5 dc=%d" % int(float(acc) / float(max(n, 1))))
		m._go_to("home")
		st = 3
	elif st == 3 and t > 9.0:
		print("PERF home dc=%d objs=%d" % [_dc(), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))])
		print("DONE")
		return true
	return false
