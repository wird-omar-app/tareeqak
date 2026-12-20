extends SceneTree
# مشي مكتوب على القلبات الأربعة: القدّام +z، إزاحة x، ورا −z، إزاحة x، قدّام +z.
var m

func _initialize() -> void:
	root.size = Vector2i(512, 288)
	root.content_scale_size = Vector2i(512, 288)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _leg(tag: String, mi: Vector2, n: int) -> void:
	for i in n:
		m.move_input = mi
		await process_frame
	var p: Vector3 = m.player.global_position
	print("  %-8s y=%5.2f  world=(%.2f,%.2f)  local=(%.2f,%.2f)" % [tag, p.y, p.x, p.z, p.x - 12.0, p.z - 17.3])

func _run() -> void:
	await _frames(55)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(4)
	m._go_to("street")
	await _frames(28)
	m.controls_locked = false
	m.driving = false
	m.sitting = false
	m.joy_touch = 1
	m.yaw = PI
	m.player.rotation.y = PI
	# عند باب العمارة من بره
	m.player.global_position = Vector3(12.6, 1.0, 9.4)
	m.player.velocity = Vector3.ZERO
	await _frames(6)
	_leg("start", Vector2.ZERO, 1)
	# ١) دخول لحد أول درجة (القلبة الأولى بتبدأ محلي z=-1.4 = عالم 15.9)
	await _leg("in", Vector2(0, -1), 50)
	# ٢) القلبة ١: قدّام لحد y=3.6
	await _leg("flight1", Vector2(0, -1), 45)
	# ٣) إزاحة على القلبة التانية (x من +0.6 لـ−0.6 = عالم 12.6 → 11.4)
	await _leg("shift1", Vector2(1, 0), 22)
	# ٤) القلبة ٢: ورا لحد y=6.6
	await _leg("flight2", Vector2(0, 1), 45)
	# ٥) إزاحة رجوع
	await _leg("shift2", Vector2(-1, 0), 22)
	# ٦) القلبة ٣: قدّام لحد y=9.6
	await _leg("flight3", Vector2(0, -1), 45)
	m.move_input = Vector2.ZERO
	var p: Vector3 = m.player.global_position
	print("FINAL y=%.2f  local=(%.2f,%.2f)" % [p.y, p.x - 12.0, p.z - 17.3])
	quit(0)
