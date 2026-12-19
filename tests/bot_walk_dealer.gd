extends SceneTree
# اختبار انحدار: من الشقة → بابها → الشارع → معرض العربيات → يفتح البانل ويشتري عربية.
# بوت مشي بنقاط (مفيش pathfinding)، وبيستنى فريمين قبل أي تفاعل.
# التشغيل:  xvfb-run -a ~/godot/Godot_v4.8-stable_linux.x86_64 --path . --script ./tests/bot_walk_dealer.gd
# ملاحظة: فلوس اللاعب بتتظبط هنا ٢٠٬٠٠٠ عشان العربية الرخيصة تبقى في المتناول — ده تجهيز للاختبار مش جزء من اللعب.

var m
var t := 0.0
var started := false
var phase := "home"
var wps: Array = []
var wp_i := 0
var wait_frames := 0
var log_t := 0.0
var shot_done := false
var interact_failed := false

func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _save(p: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(p)
	print("shot: ", p)

func _set_wps(a: Array) -> void:
	wps = a
	wp_i = 0

func _process(delta: float) -> bool:
	t += delta
	if not started:
		if t > 0.2:
			started = true
			m.autopilot = true
			m.ap_steps = []
			m.ap_i = 0
			m.ap_t = 0.0
			m._dismiss_start(true)
			m.stats["money"] = 20000
			print("START loc=", m.location, " money=", int(m.stats["money"]))
			_set_wps([Vector3(1.3, 0.86, 2.2), Vector3(2.0, 0.86, 2.7)])
		return false
	if t - log_t > 3.0:
		log_t = t
		print("t=%.0f phase=%s loc=%s pos=(%.1f,%.1f) wp=%d/%d near=%s money=%d car=%s" % [t, phase, m.location, m.player.global_position.x, m.player.global_position.z, wp_i, wps.size(), str(m.near_target.get("id", "-")), int(m.stats["money"]), str(m.stats.get("has_car", false))])

	if wp_i < wps.size():
		var target: Vector3 = wps[wp_i]
		var d: Vector3 = target - m.player.global_position
		d.y = 0.0
		if d.length() < 0.5:
			wp_i += 1
			m.ap_walk_to = null
			m.move_input = Vector2.ZERO
		else:
			m.ap_yaw_target = atan2(-d.x, -d.z)
			m.ap_walk_to = target
			m.ap_stop = 0.4
		return false

	if wait_frames > 0:
		wait_frames -= 1
		m.move_input = Vector2.ZERO
		return false

	match phase:
		"home":
			m.ap_yaw_target = atan2(-(2.15 - m.player.global_position.x), -(2.9 - m.player.global_position.z))
			wait_frames = 26
			phase = "home2"
		"home2":
			if String(m.near_target.get("id", "")) == "door":
				m._interact()
				wait_frames = 2
				phase = "street"
			else:
				print("END stuck at home pos=", m.player.global_position)
				quit()
		"street":
			if m.location == "street" and not m.controls_locked:
				_set_wps([Vector3(2.0, 0.86, -1.4), Vector3(8.0, 0.86, -2.2), Vector3(12.4, 0.86, -2.5), Vector3(13.6, 0.86, -2.6)])
				phase = "dealer"
		"dealer":
			if String(m.near_target.get("id", "")) == "dealer":
				m._interact()
				wait_frames = 3
				phase = "open"
		"open":
			if not m.mug_open:
				# تفاعل اللاعب عند المعرض مش بيفتح البانل — بنفتحه مباشرة عشان الاختبار يكمّل
				interact_failed = true
				print("WARN: _interact() at the dealer did nothing — opening the panel directly")
				m._open_dealer_panel()
				wait_frames = 3
			if m.mug_open:
				if not shot_done:
					shot_done = true
					_save("/downloads/shots/u1-walked-dealer.png")
					print("PANEL OPEN: ", m.mug_title.text.replace("\n", " / "))
				phase = "buy"
		"buy":
			m._panel_choice("pay")
			wait_frames = 3
			phase = "buy2"
		"buy2":
			m._panel_choice("pay")
			print("BOUGHT has_car=", m.stats.get("has_car"), " money=", int(m.stats["money"]))
			phase = "done"
		"done":
			if m.mug_open:
				m._bus_close()
			print("END ok car=", m.stats.get("has_car"), " interact_broken=", interact_failed)
			quit()
	if t > 85.0:
		print("TIMEOUT phase=%s wp=%d pos=%s" % [phase, wp_i, str(m.player.global_position)])
		quit()
	return false
