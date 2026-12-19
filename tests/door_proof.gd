extends SceneTree
var m
var t := 0.0
var st := 0
var frames := 0
var lbl: Label
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
	var cl := CanvasLayer.new()
	cl.layer = 20
	root.add_child(cl)
	lbl = Label.new()
	lbl.add_theme_font_size_override("font_size", 42)
	lbl.add_theme_color_override("font_color", Color(1, 1, 0))
	lbl.position = Vector2(40, 40)
	cl.add_child(lbl)
func _shot(n: String, note: String) -> void:
	lbl.text = note
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/dp_" + n + ".png")
	print("shot dp_", n, " | ", note)
func _process(delta: float) -> bool:
	t += delta
	frames += 1
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 3.5:
		m._go_to("home")
		st = 2
	elif st == 2 and t > 6.2:
		print("DIAG loc=%s locked=%s door=%s world=%s" % [m.location, m.controls_locked, str(m.home_door_mi), str(m.world != null)])
		# الكاميرا قصاد الباب مباشرة — الباب على z=3.15، نقف على z=1.55 ونبص +Z
		m.player.global_position = Vector3(1.42, 0.86, 1.55)
		m.yaw = PI
		m.pitch = -0.02
		st = 3
	elif st == 3 and t > 7.2:
		var dp: Vector3 = m.home_door_mi.global_position
		print("DOORPOS=", dp, " cam=", m.cam.global_position, " rot=%.3f" % m.home_door_mi.rotation.y)
		_shot("open", "الباب مفتوح — زاوية %.2f" % m.home_door_mi.rotation.y)
		m._door_tw = m.create_tween()
		m._door_tw.tween_property(m.home_door_mi, "rotation:y", 0.0, 0.5)
		frames = 0
		st = 4
	elif st == 4:
		if frames % 5 == 0:
			print("DOORFRAME %d rot=%.3f" % [frames, m.home_door_mi.rotation.y])
		if frames >= 8:
			_shot("mid", "الباب في نص الحركة — زاوية %.2f" % m.home_door_mi.rotation.y)
			st = 5
	elif st == 5 and frames >= 26:
		_shot("closed", "الباب مقفول — زاوية %.2f" % m.home_door_mi.rotation.y)
		m._go_to("street")
		st = 6
	elif st == 6 and t > 10.0:
		m.player.global_position = Vector3(-4.2, 0.86, -2.55)
		m.yaw = 0.0
		m.pitch = 0.0
		st = 7
	elif st == 7 and t > 10.9:
		_shot("outside", "من بره الشقة — الباب مقفول")
		print("DONE")
		return true
	return false
