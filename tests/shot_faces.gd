extends SceneTree
var m
var t := 0.0
var st := 0
var cur: Node3D = null
var names := ["woman_casual", "woman_formal", "casual_2", "worker"]
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 0.6:
		st = 1
		m.autopilot = true
		m._dismiss_start(true)
		for c in m.world.get_children():
			if c is Node3D and (c as Node3D).position.distance_to(Vector3(2.2, 0.0, 0.9)) < 0.05:
				c.queue_free()
	elif st >= 1:
		var i := st - 1
		var base := 1.4 + float(i) * 1.1
		if i < names.size():
			if t > base and cur == null:
				m.autopilot = false
				m.player.global_position = Vector3(2.2, 0.86, 1.62)
				m.yaw = 0.0
				m.pitch = 0.10
				cur = m._build_rigged("res://assets/people/" + String(names[i]) + ".glb", Vector3(2.2, 0.0, 0.9), 0.35, 1.62, "Idle")
				if cur == null:
					print("MISSING ", names[i])
					cur = Node3D.new()
					m.world.add_child(cur)
			if t > base + 0.7 and cur != null:
				root.get_viewport().get_texture().get_image().save_png("/downloads/shots/f_" + String(names[i]) + ".png")
				print("shot f_", names[i])
				if cur.get_parent() != null:
					cur.queue_free()
				cur = null
				st += 1
		else:
			print("DONE")
			return true
	return false
