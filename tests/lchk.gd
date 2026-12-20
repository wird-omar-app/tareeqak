extends SceneTree
func _initialize() -> void:
	var n := 0
	for f in DirAccess.get_files_at("res://assets/models"):
		if f.ends_with(".glb"):
			var p := "res://assets/models/" + f
			var r = load(p)
			if r == null:
				print("LOADFAIL ", f)
			n += 1
	print("CHECKED ", n)
	quit(0)
