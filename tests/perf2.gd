extends SceneTree
# قياس أداء: TIME_PROCESS / TIME_PHYSICS_PROCESS / dc / prims + زمن الفريم الحقيقي.
# CFG=base | msaa0 | msaa0_scale075 | msaa0_scale075_shadow
var m
var t := 0.0
var st := 0
var n := 0
var acc_proc := 0.0
var acc_phys := 0.0
var acc_frame := 0.0
var t0 := 0
var cfg := ""

func _initialize() -> void:
	cfg = OS.get_environment("CFG")
	if cfg == "":
		cfg = "base"
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
	# الإعدادات المطلوب قياسها
	var vp := root.get_viewport()
	if cfg != "base":
		vp.msaa_3d = Viewport.MSAA_DISABLED
	if cfg == "msaa0_scale075" or cfg == "msaa0_scale075_shadow":
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 0.75
	if cfg == "msaa0_scale075_shadow":
		RenderingServer.directional_shadow_atlas_set_size(1024, true)
	print("CFG=%s msaa=%d scale=%.2f" % [cfg, vp.msaa_3d, vp.scaling_3d_scale])

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 4.0:
		st = 2
		t0 = Time.get_ticks_usec()
	elif st == 2:
		n += 1
		acc_proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		acc_phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		if n >= 40:
			var wall := float(Time.get_ticks_usec() - t0) / 1000.0 / float(n)
			print("RESULT cfg=%s frames=%d proc_ms=%.3f phys_ms=%.3f frame_ms=%.2f fps=%.1f dc=%d prims=%d" % [
				cfg, n, acc_proc / n, acc_phys / n, wall, 1000.0 / wall,
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
			return true
	return false
