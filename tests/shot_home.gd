extends SceneTree
var m
var t := 0.0
var st := 0
var frames := [
	["gA-wide", Vector3(1.6, 0.86, 2.2), 0.744],
	["gB-bed", Vector3(-0.9, 0.86, -0.9), 0.879],
	["gC-living", Vector3(2.2, 0.86, -0.4), 2.11],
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
			if t > 1.4 + float(i) * 0.9 + 0.55:
				root.get_viewport().get_texture().get_image().save_png("/downloads/shots/" + String(f[0]) + ".png")
				print("shot ", f[0], " prompt=[", m.lbl_prompt.text, "] target=", m.near_target.get("id", "-"))
				st += 1
	if st > frames.size():
		print("DONE")
		return true
	return false
