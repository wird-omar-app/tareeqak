extends SceneTree
var m
var t := 0.0
var st := 0
var frames := [
	["w-same-angle", Vector3(-1.6, 0.86, -1.9), 0.0, -0.10],
	["w-near", Vector3(-1.6, 0.86, -2.6), 0.0, -0.02],
]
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
	if st >= 1:
		var i := st - 1
		if i < frames.size():
			var f: Array = frames[i]
			if t > 1.4 + float(i) * 0.9:
				m.autopilot = false
				m.player.global_position = f[1]
				m.yaw = f[2]
				m.pitch = f[3]
			if t > 1.4 + float(i) * 0.9 + 0.6:
				root.get_viewport().get_texture().get_image().save_png("/downloads/shots/" + String(f[0]) + ".png")
				print("shot ", f[0])
				st += 1
	if st > frames.size():
		print("DONE")
		return true
	return false
