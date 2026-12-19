extends SceneTree
var m
var t := 0.0
var st := 0
var tag := "r"
func _initialize() -> void:
	tag = OS.get_environment("TAG")
	if tag == "":
		tag = "r"
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/" + tag + "_" + n + ".png")
	print("shot ", tag, "_", n, " vp=", root.get_viewport().get_visible_rect().size, " win=", DisplayServer.window_get_size())
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.2:
		_shot("start")
		m.autopilot = true
		m._dismiss_start(true)
		st = 1
	elif st == 1 and t > 2.0:
		var g := OS.get_environment("GFX")
		if g != "":
			m.graphics_quality = int(g)
			m._apply_graphics_quality()
		m.clock_min = 8 * 60 + 49
		m._apply_time_of_day(true)
		m._go_to("street")
		st = 2
	elif st == 2 and t > 6.0:
		_shot("street")
		print("loc=", m.location, " sun_vis=", m.daylight.visible, " energy=", m.daylight.light_energy, " gfx=", m.graphics_quality, " clock=", m.clock_min)
		print("DONE")
		return true
	return false
