extends SceneTree
# قياس أداء: draw calls / primitives / nodes / process time على مقاس موبايل
var m
var t := 0.0
var st := 0
var frames := 0
var acc := {"dc": 0.0, "pr": 0.0, "ob": 0.0, "proc": 0.0, "phys": 0.0, "dc_max": 0.0}
var scene_name := "street"

func _initialize() -> void:
	root.size = Vector2i(1600, 720)
	root.content_scale_size = Vector2i(1600, 720)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.5:
		m.autopilot = false
		m._dismiss_start(true)
		m.clock_min = 10.0 * 60.0
		m._apply_time_of_day(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 4.0:
		st = 2
	elif st == 2:
		frames += 1
		var dc := float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var pr := float(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var ob := float(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		acc["dc"] += dc
		acc["pr"] += pr
		acc["ob"] += ob
		acc["proc"] += float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
		acc["phys"] += float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
		acc["dc_max"] = maxf(float(acc["dc_max"]), dc)
		if frames >= 30:
			var n := float(frames)
			print("PERF scene=%s frames=%d dc_avg=%.0f dc_max=%.0f prims_avg=%.0f objs_avg=%.0f proc_ms=%.2f phys_ms=%.2f nodes=%d vram_mb=%.0f" % [
				scene_name, frames, float(acc["dc"]) / n, float(acc["dc_max"]), float(acc["pr"]) / n, float(acc["ob"]) / n,
				float(acc["proc"]) / n, float(acc["phys"]) / n,
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0])
			print("PERF msaa=%s quality=%s" % [ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", -1), m.graphics_quality])
			quit(0)
			return true
	return false
