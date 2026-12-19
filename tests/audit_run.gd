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
		m._go_to("home")
		st = 2
	elif st == 2 and t > 7.0:
		print("PLAYER_HOME pos=", m.player.global_position, " alpha=", m.fade_rect.color.a)
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/audit_home.png")
		print("DONE")
		return true
	return false
