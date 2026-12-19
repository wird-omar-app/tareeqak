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
	if st == 0 and t > 0.6:
		st = 1
		m.autopilot = true
		m._dismiss_start(true)
	if st == 1 and t > 1.6:
		st = 2
		var p := Vector3(1.2, 0.86, 0.9)
		m.player.global_position = p
		m.player.rotation.y = atan2(3.8, 3.1)
	if st == 2 and t > 2.3:
		st = 3
		var fwd: Vector3 = -m.player.transform.basis.z
		print("PLAYER ", m.player.global_position, " rot=", m.player.rotation.y, " fwd=", fwd)
		print("CAM ", m.cam.global_position if m.cam else Vector3.ZERO)
		for x in m.targets:
			var to: Vector3 = x["pos"] - m.player.global_position
			var flat := Vector3(to.x, 0, to.z)
			var d := flat.length()
			if d < 3.0:
				print("  ", x["id"], " d=", snapped(d, 0.01), " dot=", snapped(fwd.dot(flat.normalized()), 0.01), " vis=", m._target_visible(x["pos"]))
		print("NEAR ", m.near_target)
		return true
	return false
