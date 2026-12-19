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
		m.autopilot = true
		m._dismiss_start(true)
		m._go_to("home")
		st = 1
	elif st == 1 and t > 3.0:
		print("HOME alpha=%.3f locked=%s loc=%s" % [m.fade_rect.color.a, m.controls_locked, m.location])
		m._go_to("street")
		st = 2
	elif st == 2 and t > 5.5:
		print("STREET alpha=%.3f locked=%s loc=%s world=%s" % [m.fade_rect.color.a, m.controls_locked, m.location, (m.world != null)])
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/fade_street.png")
		# خروج متكرر سريع: الضغط مرتين على الباب
		m._go_to("home")
		m._go_to("street")
		st = 3
	elif st == 3 and t > 9.0:
		print("AFTER-DOUBLE alpha=%.3f locked=%s loc=%s" % [m.fade_rect.color.a, m.controls_locked, m.location])
		print("DONE")
		return true
	return false
