extends SceneTree
var m
var t := 0.0
var st := 0
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 4.0:
		m._ask_confirm("تقديم على وظيفة", "هل أنت متأكد إنك عايز تقدم على TechNova؟", func(): print("YES_PRESSED"))
		st = 2
	elif st == 2 and t > 4.8:
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/confirm.png")
		# ندوس «نعم»
		var layer = m.start_root.get_node_or_null("ConfirmLayer")
		if layer != null:
			var card = layer.get_child(1)
			var yes = card.get_child(2)
			print("BTN yes text=", yes.text)
			yes.pressed.emit()
		st = 3
	elif st == 3 and t > 5.4:
		print("DONE")
		return true
	return false
