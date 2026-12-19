extends SceneTree
# اختبار حدود العالم: كل حافة، السقوط، الخروج بالقوة، وجدران المباني.
# التشغيل: ~/godot/Godot_v4.8-stable_linux.x86_64 --headless --path . --script ./tests/bot_bounds.gd

var m
var t := 0.0
var phase := 0
var t_phase := 0.0
var i := 0
var fails: Array = []
var edges := []
var result := ""

func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _next(p: int, wait := 0.4) -> void:
	phase = p
	t_phase = t
	pass

func _process(delta: float) -> bool:
	t += delta
	if t > 90.0:
		print("TIMEOUT phase=", phase, " i=", i)
		print("TEST_DONE")
		return true
	if phase == 0 and t > 0.5:
		m.autopilot = true
		m._dismiss_start(true)
		m._go_to("street")
		_next(1, 1.2)
		return false
	if phase == 1 and t > t_phase + 1.2:
		var lo: Vector2 = m.WORLD_MIN
		var hi: Vector2 = m.WORLD_MAX
		edges = [
			["حد +x", Vector3(hi.x - 2.0, 0.86, 2.0), Vector3(hi.x + 60.0, 0.86, 2.0), "x", hi.x],
			["حد -x", Vector3(lo.x + 2.0, 0.86, 2.0), Vector3(lo.x - 60.0, 0.86, 2.0), "x", lo.x],
			["حد +z", Vector3(0.0, 0.86, hi.y - 2.0), Vector3(0.0, 0.86, hi.y + 60.0), "z", hi.y],
			["حد -z", Vector3(0.0, 0.86, lo.y + 2.0), Vector3(0.0, 0.86, lo.y - 60.0), "z", lo.y],
		]
		i = 0
		_start_edge()
		return false
	if phase == 2 and t > t_phase + 4.0:
		var p: Vector3 = m.player.global_position
		var edge: Array = edges[i]
		var v: float = p.x if edge[3] == "x" else p.z
		var lim: float = edge[4]
		var inside: bool = (v <= lim + 0.8) if String(edge[0]).contains("+") else (v >= lim - 0.8)
		print("  ", edge[0], ": وقف عند ", snappedf(v, 0.01), " (الحد ", lim, ") ", "سليم" if inside else "خرج بره!")
		if not inside:
			fails.append(String(edge[0]) + " خرج: " + str(v))
		if p.y < -1.0:
			fails.append(String(edge[0]) + " وقع: " + str(p.y))
		i += 1
		if i >= edges.size():
			# اختبار الخروج بالقوة
			m.player.global_position = Vector3(240.0, 0.86, 2.0)
			_next(3, 0.5)
			print("=== خروج بالقوة لـx=240")
		else:
			_start_edge()
		return false
	if phase == 3 and t > t_phase + 0.6:
		var p3: Vector3 = m.player.global_position
		print("  بعد الخروج بالقوة: ", p3)
		if p3.x > m.WORLD_MAX.x + 1.0:
			fails.append("الحماية ما رجعتوش: " + str(p3))
		# سقوط من 30 متر
		m.player.global_position = Vector3(0, 30.0, 2.0)
		m.player.velocity = Vector3(0, -40, 0)
		_next(4, 3.0)
		print("=== سقوط من 30 متر")
		return false
	if phase == 4 and t > t_phase + 3.0:
		var p4: Vector3 = m.player.global_position
		print("  بعد السقوط: ", p4)
		if p4.y < -1.0 or p4.y > 12.0:
			fails.append("السقوط ما اتعالجش: " + str(p4))
		# جدار مبنى: العمارة الطوب عند x -8..-1, z -8.5..-4.5
		m.player.global_position = Vector3(-4.5, 0.86, -2.2)
		m.ap_walk_to = Vector3(-4.5, 0.86, -12.0)
		_next(5, 3.5)
		print("=== جدار مبنى (المفروض يوقف عند z≈-4.5)")
		return false
	if phase == 5 and t > t_phase + 3.5:
		var p5: Vector3 = m.player.global_position
		print("  وقف عند z=", snappedf(p5.z, 0.01), " x=", snappedf(p5.x, 0.01))
		if p5.z < -4.6:
			fails.append("عدّى جوه المبنى: " + str(p5))
		print("FAILS=", fails.size(), " ", fails)
		print("TEST_DONE")
		return true
	return false

func _start_edge() -> void:
	var e: Array = edges[i]
	m.player.global_position = e[1]
	m.player.velocity = Vector3.ZERO
	m._safe_pos = e[1]
	m.ap_walk_to = e[2]
	print("=== ", e[0], " من ", e[1])
	_next(2, 4.0)
