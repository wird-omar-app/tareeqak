extends SceneTree
# إثبات الباب بالحالة الساكنة: ٠٫٩٠ → ٠٫٤٥ → ٠٫٠٠، والزاوية مكتوبة على الكادر.
# الكاميرا مستقلة (top_level) لأن كاميرا اللعبة بتتكتب كل فريم.
# النص بيتكتب فريم قبل الكادر لأن الـLabel بيتحدث في الفريم اللي بعده.
var m
var t := 0.0
var st := 0
var f := 0
var lbl: Label
var proof_cam: Camera3D
const ANGLES := [0.90, 0.45, 0.00]
const NAMES := ["open", "mid", "closed"]
const NOTES := ["١) الباب مفتوح — زاوية %.2f rad", "٢) وسط الحركة — زاوية %.2f rad", "٣) الباب مقفول — زاوية %.2f rad"]

func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
	var cl := CanvasLayer.new()
	cl.layer = 120
	root.add_child(cl)
	lbl = Label.new()
	lbl.add_theme_font_size_override("font_size", 40)
	lbl.add_theme_color_override("font_color", Color(1, 1, 0))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lbl.add_theme_constant_override("outline_size", 12)
	lbl.position = Vector2(20, 700)
	lbl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	cl.add_child(lbl)
	proof_cam = Camera3D.new()
	proof_cam.top_level = true
	proof_cam.fov = 68.0
	proof_cam.near = 0.05
	proof_cam.far = 200.0
	root.add_child(proof_cam)

func _cam() -> void:
	var dp: Vector3 = m.home_door_mi.global_position
	proof_cam.global_position = Vector3(dp.x - 1.95, dp.y + 0.35, dp.z - 2.30)
	proof_cam.look_at(Vector3(dp.x, dp.y - 0.05, dp.z), Vector3.UP)
	proof_cam.current = true

func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/dp4_" + n + ".png")
	print("shot dp4_", n, " | ", lbl.text)

func _process(delta: float) -> bool:
	t += delta
	if m.fade_rect != null:
		m.fade_rect.color.a = 0.0
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("home")
		st = 1
	elif st == 1 and t > 4.5:
		if m.home_door_mi == null:
			print("NO_DOOR")
			return true
		var dp: Vector3 = m.home_door_mi.global_position
		print("DOOR at %s" % str(dp))
		var fl := FileAccess.open("res://scripts/main.gd", FileAccess.READ)
		var ln := 0
		while not fl.eof_reached():
			ln += 1
			var s := fl.get_line()
			if ln >= 4183 and ln <= 4187:
				print("SRC %d: %s" % [ln, s.strip_edges()])
		fl.close()
		st = 2
		f = 0
	elif st >= 2 and st <= 4:
		var i: int = st - 2
		if f == 0:
			_cam()
			m.home_door_mi.rotation.y = ANGLES[i]
			lbl.text = NOTES[i] % ANGLES[i]
			f = 1
		elif f == 1:
			_cam()
			_shot(NAMES[i])
			f = 2
		elif f == 2:
			# فريم إضافي للكاميرا قبل الحالة اللي بعدها
			st += 1
			f = 0
	if st > 4:
		print("DONE")
		return true
	return false
