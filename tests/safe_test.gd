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
		print("VP=%.0fx%.0f WIN=%.0fx%.0f scale=%.4f" % [vp.x, vp.y, win.x, win.y, sc])
		for c in m.hud_root.get_children():
			if c is Control and c.visible:
				var r: Rect2 = c.get_global_rect()
				print("HUD %s l=%.1f r=%.1f t=%.1f b=%.1f  | phys right margin=%.1f" % [
					c.get_class(), r.position.x, r.position.x + r.size.x, r.position.y, r.position.y + r.size.y,
					win.x - (r.position.x + r.size.x) * sc])
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/safe_" + OS.get_environment("TAG") + ".png")
		print("DONE")
		return true
	return false
