extends SceneTree
var m
var t := 0.0
var st := 0
var f := 0
var lbl: Label
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
	var cl := CanvasLayer.new()
	cl.layer = 20
	root.add_child(cl)
	lbl = Label.new()
	lbl.add_theme_font_size_override("font_size", 40)
	lbl.add_theme_color_override("font_color", Color(1, 1, 0))
	lbl.position = Vector2(40, 40)
	cl.add_child(lbl)
func _shot(n: String, note: String) -> void:
	lbl.text = note
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/dp2_" + n + ".png")
	print("SHOT ", n, " | ", note)
func _process(delta: float) -> bool:
	t += delta
	f += 1
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 3.5:
		print("STEP to home; door_before=", m.home_door_mi)
		m._go_to("home")
		st = 2
	elif st == 2 and t > 6.0:
		print("DIAG loc=", m.location, " locked=", m.controls_locked, " door=", m.home_door_mi)
		if m.home_door_mi != null:
			print("DOORPOS=", m.home_door_mi.global_position, " rot=%.3f" % m.home_door_mi.rotation.y)
			m.player.global_position = Vector3(1.42, 0.86, 1.45)
			m.yaw = PI
			m.pitch = -0.03
		st = 3
	elif st == 3 and t > 7.0:
		if m.home_door_mi != null:
			_shot("open", "الباب مفتوح - زاوية %.2f" % m.home_door_mi.rotation.y)
			m._door_tw = m.create_tween()
			m._door_tw.tween_property(m.home_door_mi, "rotation:y", 0.0, 0.5)
			f = 0
			st = 4
	elif st == 4:
		if f % 5 == 0:
			print("DOORFRAME %d rot=%.3f" % [f, m.home_door_mi.rotation.y])
		if f == 10:
			_shot("mid", "الباب في نص الحركة - زاوية %.2f" % m.home_door_mi.rotation.y)
		if f >= 30:
			_shot("closed", "الباب مقفول - زاوية %.2f" % m.home_door_mi.rotation.y)
			st = 5
	elif st == 5 and t > 12.0:
		m._go_to("street")
		st = 6
	elif st == 6 and t > 14.0:
		m.player.global_position = Vector3(-4.2, 0.86, -2.5)
		m.yaw = 0.0
		m.pitch = 0.0
		st = 7
	elif st == 7 and t > 15.0:
		_shot("outside", "من بره الشقة - الباب مقفول")
		print("DONE")
		return true
	return false
