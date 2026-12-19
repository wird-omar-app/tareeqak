extends SceneTree
var m
var t := 0.0
var started := false
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if not started and t > 0.3:
		started = true
		m.autopilot = true
		m.ap_steps = []
		m._dismiss_start(true)
		m._go_to("street")
		return false
	if not started:
		return false
	if m.location == "street" and not m.controls_locked:
		if t > 2.0:
			m.player.global_position = Vector3(104.0, 0.86, 6.5)
			m.yaw = 0.35
			m.ap_yaw_target = 0.35
			m.pitch = 0.05
		if t > 2.5:
			root.get_viewport().get_texture().get_image().save_png("/downloads/shots/v3-row.png")
			print("SHOT v3")
			quit()
	if t > 25.0:
		print("timeout")
		quit()
	return false
