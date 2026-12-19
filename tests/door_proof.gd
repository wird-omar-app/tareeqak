extends SceneTree
# إثبات الباب بالحالة الساكنة: ٠٫٩٠ → ٠٫٤٥ → ٠٫٠٠ مع الزاوية مكتوبة على الكادر،
# + سطر لوج بيقرأ من الكود نفسه إن _go_to() بتنادي نفس التويين عند الخروج.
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
	lbl.add_theme_font_size_override("font_size", 46)
	lbl.add_theme_color_override("font_color", Color(1, 1, 0))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lbl.add_theme_constant_override("outline_size", 10)
	lbl.position = Vector2(24, 60)
	lbl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	cl.add_child(lbl)

func _cam() -> void:
	if m.player != null and is_instance_valid(m.player):
		m.player.global_position = Vector3(1.42, 0.86, 1.50)
	var d: Vector3 = m.home_door_mi.global_position - Vector3(1.42, 0.86, 1.50)
	var flat := Vector2(d.x, d.z).length()
	m.yaw = atan2(-d.x, -d.z)
	m.pitch = atan2(d.y, flat) * -1.0

func _shot(n: String, note: String) -> void:
	lbl.text = note
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/dp3_" + n + ".png")
	print("shot dp3_", n, " | ", note)

func _process(delta: float) -> bool:
	t += delta
	if m.fade_rect != null:
		m.fade_rect.color.a = 0.0
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("home")
		st = 1
	elif st == 1 and t > 5.0:
		print("DIAG loc=%s door=%s player=%s" % [m.location, str(m.home_door_mi), str(m.player)])
		if m.home_door_mi == null:
			print("NO_DOOR")
			return true
		# نقرأ سطور الكود اللي بتنفذ الإغلاق عند الخروج
		var f := FileAccess.open("res://scripts/main.gd", FileAccess.READ)
		var ln := 0
		while not f.eof_reached():
			ln += 1
			var s := f.get_line()
			if s.contains("leaving_home") or (ln > 4180 and ln < 4192):
				print("SRC %d: %s" % [ln, s.strip_edges()])
		f.close()
		_cam()
		st = 2
	elif st == 2:
		if frames == 0:
			_cam()
			m.home_door_mi.rotation.y = 0.90
			_shot("open", "١) الباب مفتوح — زاوية %.2f rad" % m.home_door_mi.rotation.y)
		elif frames == 2:
			_cam()
			m.home_door_mi.rotation.y = 0.45
			_shot("mid", "٢) وسط الحركة — زاوية %.2f rad" % m.home_door_mi.rotation.y)
		elif frames == 4:
			_cam()
			m.home_door_mi.rotation.y = 0.00
			_shot("closed", "٣) الباب مقفول — زاوية %.2f rad" % m.home_door_mi.rotation.y)
			print("DONE")
			return true
		frames += 1
	return false
