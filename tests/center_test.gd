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
		var vp: Vector2 = root.get_viewport().get_visible_rect().size
		var win: Vector2 = Vector2(DisplayServer.window_get_size())
		var sc: float = win.x / vp.x
		# مركز الكاميرا 3D لازم يبقى مركز الشاشة
		var fwd: Vector3 = -m.cam.global_transform.basis.z
		var p3: Vector2 = m.cam.unproject_position(m.cam.global_position + fwd * 8.0)
		print("VP=%.0fx%.0f WIN=%.0fx%.0f scale=%.4f  cam3Dcenter=(%.1f,%.1f) screenCenter=(%.1f,%.1f) off=(%.2f,%.2f)" % [
			vp.x, vp.y, win.x, win.y, sc, p3.x, p3.y, vp.x * 0.5, vp.y * 0.5, p3.x - vp.x * 0.5, p3.y - vp.y * 0.5])
		var minl := 1e9
		var maxr := -1e9
		var who_l := ""
		var who_r := ""
		for c in m.hud_root.get_children():
			if c is Control and c.visible:
				var r: Rect2 = c.get_global_rect()
				if r.position.x < minl:
					minl = r.position.x
					who_l = c.get_class()
				if r.position.x + r.size.x > maxr:
					maxr = r.position.x + r.size.x
					who_r = c.get_class()
		print("EDGE left=%.1f (%s) right=%.1f (%s) | phys left margin=%.1f right margin=%.1f" % [
			minl, who_l, maxr, who_r, minl * sc, (vp.x - maxr) * sc])
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/center_" + OS.get_environment("TAG") + ".png")
		print("DONE")
		return true
	return false
