extends SceneTree
func _walk(nd: Node, depth: int) -> void:
	if depth > 5:
		return
	var extra := ""
	if nd is Node3D:
		var p: Vector3 = (nd as Node3D).position
		extra = " pos=(%.2f,%.2f,%.2f)" % [p.x, p.y, p.z]
	if nd is MeshInstance3D and nd.mesh != null:
		var m: Mesh = nd.mesh
		var ab: AABB = m.get_aabb()
		extra += " aabb_c=(%.2f,%.2f,%.2f) s=(%.2f,%.2f,%.2f)" % [ab.get_center().x, ab.get_center().y, ab.get_center().z, ab.size.x, ab.size.y, ab.size.z]
	print("  ".repeat(depth), nd.name, " [", nd.get_class(), "]", extra)
	for ch in nd.get_children():
		_walk(ch, depth + 1)
func _initialize() -> void:
	var p := OS.get_environment("GLB")
	var ps = load(p)
	var root = ps.instantiate()
	_walk(root, 0)
	quit(0)
