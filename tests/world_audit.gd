extends SceneTree
# فحص تسرّب الكوليزرات: كل عالم مخفي لازم يكون عدد أجسامه الشغالة = 0
var m
var t := 0.0
var st := 0
var locs := ["home", "shop", "office", "cafe", "garage", "mosque", "civil", "street"]
var li := 0
func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.6:
		m.autopilot = false
		m._dismiss_start(true)
		st = 1
	elif st == 1:
		if li >= locs.size():
			print("=== AUDIT ===")
			var bad := 0
			for k in m._worlds:
				var w = m._worlds[k]
				if not is_instance_valid(w):
					continue
				var on := 0
				var tot := 0
				for n in w.find_children("*", "CollisionObject3D", true, false):
					var co := n as CollisionObject3D
					tot += 1
					if co.collision_layer != 0 or co.collision_mask != 0:
						on += 1
				var leak: bool = (not w.visible) and on > 0
				if leak:
					bad += 1
				print("W %s visible=%s bodies=%d active=%d leak=%s" % [k, w.visible, tot, on, leak])
			print("LEAKY_WORLDS ", bad)
			quit(0)
			return true
		m._go_to(locs[li])
		li += 1
		t = 0.0
		st = 2
	elif st == 2 and t > 2.2:
		st = 1
		t = 0.0
	return false
