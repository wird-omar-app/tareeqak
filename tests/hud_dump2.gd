extends SceneTree
var m
var t := 0.0
var st := 0
func _initialize() -> void:
	root.size = Vector2i(2400, 1080)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.6:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 3.6:
		var ls := []
		for n in m.get_children():
			if n is CanvasLayer:
				ls.append(n)
		print("VP ", root.size)
		var reg := Rect2(0, 555, 230, 165)
		for n in (ls[0] as CanvasLayer).find_children("*", "Control", true, false):
			var c := n as Control
			var r := c.get_global_rect()
			if not r.intersects(reg):
				continue
			var col := ""
			if c is Panel:
				var sb = (c as Panel).get_theme_stylebox("panel")
				if sb is StyleBoxFlat:
					col = (sb as StyleBoxFlat).bg_color.to_html()
			elif c is ColorRect:
				col = (c as ColorRect).color.to_html()
			print("C %s cls=%s rect=(%.0f,%.0f,%.0f,%.0f) vis=%s col=%s" % [c.name, c.get_class(), r.position.x, r.position.y, r.size.x, r.size.y, c.visible, col])
		quit(0)
		return true
	return false
