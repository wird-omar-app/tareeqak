extends SceneTree
# قياس زمن الانتقال: شقة -> شارع -> شقة -> شارع
var m
var t := 0.0
var st := 0
var t0 := 0

func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		st = 1
	elif st == 1 and t > 2.0:
		t0 = Time.get_ticks_msec()
		m._go_to("home")
		st = 2
	elif st == 2 and not m.controls_locked and m.location == "home":
		print("TIME home_first=%d ms" % (Time.get_ticks_msec() - t0))
		st = 3
		t = 0.0
	elif st == 3 and t > 1.5:
		t0 = Time.get_ticks_msec()
		m._go_to("street")
		st = 4
	elif st == 4 and not m.controls_locked and m.location == "street":
		print("TIME street_first=%d ms" % (Time.get_ticks_msec() - t0))
		st = 5
		t = 0.0
	elif st == 5 and t > 1.5:
		t0 = Time.get_ticks_msec()
		m._go_to("home")
		st = 6
	elif st == 6 and not m.controls_locked and m.location == "home":
		print("TIME home_again=%d ms" % (Time.get_ticks_msec() - t0))
		st = 7
		t = 0.0
	elif st == 7 and t > 1.5:
		t0 = Time.get_ticks_msec()
		m._go_to("street")
		st = 8
	elif st == 8 and not m.controls_locked and m.location == "street":
		print("TIME street_again=%d ms" % (Time.get_ticks_msec() - t0))
		print("DONE")
		return true
	return false
