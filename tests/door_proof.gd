extends SceneTree
# إثبات إن باب الشقة بيقفل وراك وانت خارج.
# الكاميرا واقفة قصاد الباب بالظبط، وبنستخدم نفس سطر الكود اللي بيشتغل عند الخروج
# (scripts/main.gd:4186) بدل ما نعمل توين من عندنا.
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
	lbl.add_theme_font_size_override("font_size", 44)
	lbl.add_theme_color_override("font_color", Color(1, 1, 0))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lbl.add_theme_constant_override("outline_size", 10)
	lbl.position = Vector2(30, 60)
	lbl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	cl.add_child(lbl)

func _shot(n: String, note: String) -> void:
	lbl.text = note
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/dp2_" + n + ".png")
	print("shot dp2_", n, " | ", note)

func _cam_on_door() -> void:
	if m.player == null or not is_instance_valid(m.player):
		m._build_player()
	m.player.global_position = Vector3(1.42, 0.86, 1.50)
	m.yaw = PI
	m.pitch = -0.10

func _process(delta: float) -> bool:
	t += delta
	frames += 1
	# الفيد مقفول في الاختبار بس عشان الباب يبان في الكادر
	if m.fade_rect != null:
		m.fade_rect.color.a = 0.0
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("home")
		st = 1
	elif st == 1 and t > 5.0:
		print("DIAG loc=%s door=%s player=%s" % [m.location, str(m.home_door_mi), str(m.player)])
		_cam_on_door()
		st = 2
	elif st == 2 and t > 6.0:
		_cam_on_door()
		print("DOORPOS=%s cam=%s rot=%.3f" % [str(m.home_door_mi.global_position), str(m.cam.global_position), m.home_door_mi.rotation.y])
		_shot("open", "١) الباب مفتوح — زاوية %.2f rad" % m.home_door_mi.rotation.y)
		# نفس سطر main.gd:4186 اللي بينفذ عند الخروج من الشقة
		m._door_tw = m.create_tween()
		m._door_tw.tween_property(m.home_door_mi, "rotation:y", 0.0, 0.30)
		frames = 0
		st = 3
	elif st == 3:
		if frames % 5 == 0:
			print("DOORFRAME %d rot=%.3f" % [frames, m.home_door_mi.rotation.y])
		if frames == 8:
			_cam_on_door()
			_shot("mid", "٢) وسط الحركة — زاوية %.2f rad" % m.home_door_mi.rotation.y)
		elif frames >= 22:
			_cam_on_door()
			_shot("closed", "٣) الباب مقفول — زاوية %.2f rad" % m.home_door_mi.rotation.y)
			m._go_to("street")
			st = 4
			t = 0.0
	elif st == 4 and t > 4.0:
		if m.player != null and is_instance_valid(m.player):
			m.player.global_position = Vector3(1.42, 0.86, 5.20)
			m.yaw = PI
			m.pitch = -0.06
		else:
			print("NOPLAYER after go_to street")
		st = 5
	elif st == 5 and t > 5.2:
		_shot("outside", "٤) من بره الشقة — الباب مقفول")
		print("DONE")
		return true
	return false
