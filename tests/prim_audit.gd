extends SceneTree
# جرد التريانجلز: بيجمع عدد التريانجلز لكل ميش في الشارع ويطبع أكبر ٢٠ مصدر.
var m
var t := 0.0
var st := 0

func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _walk(n: Node, acc: Dictionary, total: Array) -> void:
	if n is MeshInstance3D and n.mesh != null:
		var tri := 0
		for s in n.mesh.get_surface_count():
			var arr = n.mesh.surface_get_arrays(s)
			if arr.size() > 0 and arr[Mesh.ARRAY_INDEX] != null:
				tri += arr[Mesh.ARRAY_INDEX].size() / 3
			else:
				var v = arr[Mesh.ARRAY_VERTEX]
				if v != null:
					tri += v.size() / 3
		var key: String = n.mesh.get_class()
		if n.mesh.resource_path != "":
			key = n.mesh.resource_path.get_file()
		acc[key] = int(acc.get(key, 0)) + tri
		total[0] += tri
		total[1] += 1
	for c in n.get_children():
		_walk(c, acc, total)

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 4.0:
		var acc := {}
		var total := [0, 0]
		_walk(root, acc, total)
		print("TOTAL tris=%d meshes=%d" % [total[0], total[1]])
		var keys := acc.keys()
		keys.sort_custom(func(a, b): return acc[a] > acc[b])
		for i in mini(20, keys.size()):
			print("TOP %2d %-42s %8d tris" % [i + 1, str(keys[i]), acc[keys[i]]])
		return true
	return false
