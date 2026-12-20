extends SceneTree
var m

func _initialize() -> void:
	root.size = Vector2i(640, 360)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	await _frames(50)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(5)
	m._go_to("street")
	await _frames(25)
	print("=== IN FRONT OF BUILDING ===")
	var stack: Array = [m.world]
	var n := 0
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is Node3D and nd != m.apt_building:
			var p: Vector3 = (nd as Node3D).global_position
			if p.x > 1.0 and p.x < 22.0 and p.z > 6.0 and p.z < 11.0 and p.y < 4.0:
				if nd is MeshInstance3D or nd is Label3D or nd is StaticBody3D:
					var par := nd.get_parent()
					print("  ", nd.name, " pos=", p, " parent=", par.name if par else "-")
					n += 1
	print("count=", n)
	print("=== APT NODE NAMES ===")
	var k := 0
	var st2: Array = [m.apt_building]
	while st2.size() > 0:
		var nd2: Node = st2.pop_back()
		for ch in nd2.get_children():
			st2.append(ch)
		if nd2 is MeshInstance3D:
			print("  ", nd2.name, " parent=", nd2.get_parent().name)
			k += 1
	quit(0)
