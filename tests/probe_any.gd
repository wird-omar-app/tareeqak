extends SceneTree
var m
func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(55)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(3)
	m._go_to("street")
	await _frames(40)
	var out: Array = []
	var stack: Array = [m.world]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is Node3D and not (nd is MeshInstance3D):
			var n3 := nd as Node3D
			var p := n3.global_position
			if p.z > 6.5 and p.z < 10.5 and p.x > -2.0 and p.x < 3.0:
				out.append(String(nd.name) + " " + nd.get_class() + " pos=" + str(p))
		if nd is Sprite3D or nd is Label3D:
			out.append("SPR/LBL " + String(nd.name) + " " + nd.get_class())
	print("ANY=", out.size())
	for o in out:
		print("  > ", o)
	quit(0)
