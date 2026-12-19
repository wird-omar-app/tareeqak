extends SceneTree
var m
var t := 0.0
var st := 0
var tag := "r"
var hud_root: Control = null
var still_frames := 0

func _initialize() -> void:
	tag = OS.get_environment("TAG")
	if tag == "":
		tag = "r"
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/" + tag + "_" + n + ".png")
	print("shot ", tag, "_", n, " vp=", root.get_viewport().get_visible_rect().size, " win=", DisplayServer.window_get_size())

func _find_hud() -> Control:
	for c in m.get_children():
		if c is CanvasLayer:
			for g in c.get_children():
				if g is Control and g.get_anchor(SIDE_RIGHT) == 1.0 and g.get_anchor(SIDE_BOTTOM) == 1.0:
					return g
	return null

func _dump_hud() -> void:
	if hud_root == null:
		return
	var i := 0
	for c in hud_root.get_children():
		if c is Control and c.visible:
			var r: Rect2 = c.get_global_rect()
			print("HUDCHILD %d %s l=%.1f t=%.1f r=%.1f b=%.1f w=%.1f h=%.1f" % [
				i, c.get_class(), r.position.x, r.position.y,
				r.position.x + r.size.x, r.position.y + r.size.y, r.size.x, r.size.y])
		i += 1
	var vp: Vector2 = root.get_viewport().get_visible_rect().size
	print("HUDVP w=%.1f h=%.1f" % [vp.x, vp.y])

func _dump_meshes() -> void:
	var pp: Vector3 = m.player.global_position
	print("PLAYER ", pp, " yaw=", m.yaw)
	var stack: Array = [m.world]
	while stack.size() > 0:
		var n = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
			if c is MeshInstance3D and c.mesh != null:
				var ab: AABB = c.mesh.get_aabb()
				var gt: Transform3D = c.global_transform
				var vp: Vector2 = root.get_viewport().get_visible_rect().size
				var mn := Vector2(1e9, 1e9)
				var mx := Vector2(-1e9, -1e9)
				var behind := 0
				for i in 8:
					var corner: Vector3 = gt * (ab.position + Vector3(
						ab.size.x * float(i & 1), ab.size.y * float((i >> 1) & 1), ab.size.z * float((i >> 2) & 1)))
					if m.cam.is_position_behind(corner):
						behind += 1
					var sp: Vector2 = m.cam.unproject_position(corner)
					mn = Vector2(min(mn.x, sp.x), min(mn.y, sp.y))
					mx = Vector2(max(mx.x, sp.x), max(mx.y, sp.y))
				var ctr: Vector2 = vp * 0.5
				var area: float = max(0.0, mx.x - mn.x) * max(0.0, mx.y - mn.y)
				var cover: float = area / (vp.x * vp.y)
				var tx: float = float(OS.get_environment("SX"))
				var ty: float = float(OS.get_environment("SY"))
				if tx > 0.0 and ty > 0.0:
					var tp: Vector2 = Vector2(tx * vp.x, ty * vp.y)
					if mn.x <= tp.x and mx.x >= tp.x and mn.y <= tp.y and mx.y >= tp.y:
						print("POINTMESH %s pos=%s size=%s dist=%.1f" % [c.name, gt.origin, ab.size, gt.origin.distance_to(m.cam.global_position)])
				if gt.origin.distance_to(m.cam.global_position) < 6.0 and ab.size.length() > 0.2:
					print("CENTERMESH %s pos=%s size=%s dist=%.1f cover=%.2f" % [c.name, gt.origin, ab.size, gt.origin.distance_to(m.cam.global_position), cover])
				var aabb: AABB = c.mesh.get_aabb()
				var g: Vector3 = c.global_transform.origin
				var d: float = g.distance_to(pp)
				var sz: Vector3 = aabb.size
				if d < 26.0 and (sz.x > 1.5 or sz.z > 1.5 or sz.y > 1.5):
					print("MESH %s pos=%s size=%s dist=%.1f mat=%s" % [c.name, g, sz, d, (c.material_override.resource_name if c.material_override else "-")])

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.2:
		_shot("start")
		m.autopilot = true
		m._dismiss_start(true)
		if OS.get_environment("PANEL") != "":
			m._toggle_gfx_panel()
		hud_root = _find_hud()
		st = 1
	elif st == 1 and t > 2.0:
		var g := OS.get_environment("GFX")
		if g != "":
			m.graphics_quality = int(g)
			m._apply_graphics_quality()
		var ck := OS.get_environment("CLOCK")
		if ck != "":
			m.clock_min = int(ck)
		else:
			m.clock_min = 8 * 60 + 49
		m._apply_time_of_day(true)
		m._go_to("street")
		st = 2
	elif st == 2 and t > 6.0:
		if OS.get_environment("STILL") != "":
			# كادر ساكن: نوقف الزمن والتويناين والحركة عشان المقارنة تقيس رندر مش حركة
			Engine.time_scale = 0.0
			for tw in get_processed_tweens():
				tw.kill()
			m.autopilot = false
			m.set_process(false)
			m.set_physics_process(false)
			if m.traffic != null:
				m.traffic.set_process(false)
				m.traffic.set_physics_process(false)
			still_frames = 0
			st = 5
			return false
		_shot("street")
		print("loc=", m.location, " sun_vis=", m.daylight.visible, " energy=", m.daylight.light_energy, " gfx=", m.graphics_quality, " clock=", m.clock_min)
		_dump_hud()
		if OS.get_environment("DUMPMESH") != "":
			_dump_meshes()
		if OS.get_environment("NOHUD") != "" and hud_root != null:
			hud_root.visible = false
			st = 3
			return false
		print("DONE")
		return true
	elif st == 5:
		still_frames += 1
		if still_frames > 3:
			_shot("street")
			print("STILL DONE")
			return true
	elif st == 3 and t > 6.6:
		_shot("nohud")
		print("DONE")
		return true
	return false
