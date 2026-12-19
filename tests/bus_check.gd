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
		# نقف جنب المحطة الجديدة
		m.player.global_position = Vector3(9.4, 0.86, -1.35)
		st = 2
	elif st == 2 and t > 5.0:
		print("NEAR=", m.near_target.get("id", "none"), " label=", m.near_target.get("label", ""))
		m._interact()
		st = 3
	elif st == 3 and t > 12.0:
		print("PANEL_MODE=", m._panel_mode, " mug_open=", m.mug_open)
		m.player.global_position = Vector3(-4.6, 0.86, -1.3)
		st = 4
	elif st == 4 and t > 7.0:
		print("OLD_SPOT_NEAR=", m.near_target.get("id", "none"))
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/street_nobillboard.png")
		print("DONE")
		return true
	return false
