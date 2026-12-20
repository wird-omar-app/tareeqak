extends SceneTree
# فحص المشي على الرصيف: بنحط اللاعب قبل الحدّ بالظبط ونمشي ناحية الرصيف
var m
var t := 0.0
var st := 0
var t0 := 0.0
var leg := 0
var start := 0.0
var legs := [[6.2, 1], [8.0, 1], [8.6, 1], [9.6, 1], [9.9, 1]]
var last_z := 0.0

func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)

func _start_leg() -> void:
	var L: Array = legs[leg]
	m.player.global_position = Vector3(0.0, 1.2, float(L[0]))
	m.player.velocity = Vector3.ZERO
	m.yaw = 0.0
	m.joy_touch = 1
	m.move_input = Vector2(0, float(L[1]))
	start = float(L[0])
	t0 = t

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.8:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		m.clock_min = 10.0 * 60.0
		m._apply_time_of_day(true)
		st = 1
		_start_leg()
	elif st == 1:
		m.move_input = Vector2(0, float(legs[leg][1]))
		if t - t0 > 5.0:
			var z: float = m.player.global_position.z
			print("LEG from_z=%.2f to_z=%.2f moved=%.2f floor=%s y=%.2f" % [start, z, z - start, str(m.player.is_on_floor()), m.player.global_position.y])
			leg += 1
			if leg >= legs.size():
				quit(0)
				return true
			_start_leg()
	return false
