extends SceneTree
var models := ["woman_casual", "woman_formal", "casual_2", "worker"]
var i := 0
var t := 0.0
func _process(delta: float) -> bool:
	t += delta
	if t < 0.2:
		return false
	if i >= models.size():
		return true
	var n: String = models[i]
	i += 1
	var root := (load("res://assets/people/" + n + ".glb") as PackedScene).instantiate() as Node3D
	get_root().add_child(root)
	print("=== ", n)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		print(" node=", m.name, " surfaces=", m.mesh.get_surface_count())
		for si in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(si)
			var nm := String(mat.resource_name) if mat != null else "null"
			var ab := _aabb(m.mesh, si)
			print("   s", si, " mat=", nm, " size=", ab.size.snapped(Vector3(0.001, 0.001, 0.001)), " c=", ab.get_center().snapped(Vector3(0.001, 0.001, 0.001)))
	root.queue_free()
	t = 0.0
	return false
func _aabb(mesh: Mesh, si: int) -> AABB:
	var arr: Array = mesh.surface_get_arrays(si)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if v.size() == 0:
		return AABB()
	var lo := v[0]
	var hi := v[0]
	for p in v:
		lo = lo.min(p)
		hi = hi.max(p)
	return AABB(lo, hi - lo)
