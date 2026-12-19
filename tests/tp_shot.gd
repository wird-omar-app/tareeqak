extends SceneTree
# كادر التالت-بيرسون: بنحط اللاعب في مكان ونبصّ عليه من ورا
var m
var t := 0.0
var st := 0
var tag := "tp"
var shots := []
var si := 0
var settle := 0.0

func _initialize() -> void:
	tag = OS.get_environment("TAG")
	if tag == "":
		tag = "tp"
	var spec := OS.get_environment("SHOTS")
	if spec == "":
		spec = "14,4,1.34"
	for part in spec.split(";"):
		var f := part.split(",")
		shots.append([float(f[0]), float(f[1]), float(f[2])])
	var res := OS.get_environment("RES")
	if res != "":
		var r := res.split("x")
		root.size = Vector2i(int(r[0]), int(r[1]))
		root.content_scale_size = Vector2i(int(r[0]), int(r[1]))
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/" + tag + "_" + n + ".png")
	print("shot ", tag, "_", n, " vp=", root.get_viewport().get_visible_rect().size)

func _place(i: int) -> void:
	if OS.get_environment("TRAFFIC") == "0" and m.traffic != null:
		m.traffic.visible = false
	var s = shots[i]
	m.player.global_position = Vector3(s[0], 0.86, s[1])
	m.yaw = s[2]
	m.pitch = -0.03
	m.player.rotation.y = s[2]

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.2:
		m.autopilot = false
		m._dismiss_start(true)
		m.clock_min = float(OS.get_environment("CLOCK")) if OS.get_environment("CLOCK") != "" else 8.0 * 60.0 + 40.0
		m._apply_time_of_day(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 5.0:
		_place(si)
		settle = 0.0
		st = 2
	elif st == 2:
		settle += delta
		if settle > 1.4:
			_shot("s%d" % si)
			print("player=", m.player.global_position, " yaw=", m.yaw, " cam=", m.cam.global_position)
			si += 1
			if si >= shots.size():
				print("DONE")
				return true
			_place(si)
			settle = 0.0
	return false
