extends SceneTree
# كام CollisionShape3D جوّه العمارة، وأبواهم مين؟
var m

func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	await _frames(40)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(4)
	m._go_to("street")
	await _frames(20)
	var n := 0
	var stack: Array = [m.apt_building]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is CollisionShape3D:
			var par := nd.get_parent()
			var gp := par.get_parent()
			print("SHAPE ", nd.name, "  parent=", par.name, " (", par.get_class(), ")  gp=", gp.name if gp else "-")
			n += 1
	print("TOTAL_SHAPES=", n)
	# كمان أي StaticBody3D تحت العمارة
	var sb := 0
	var st2: Array = [m.apt_building]
	while st2.size() > 0:
		var nd2: Node = st2.pop_back()
		for ch in nd2.get_children():
			st2.append(ch)
		if nd2 is StaticBody3D:
			print("BODY ", nd2.name, "  parent=", nd2.get_parent().name)
			sb += 1
	print("TOTAL_BODIES=", sb)
	quit(0)
