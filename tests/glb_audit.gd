extends SceneTree
# تدقيق أي GLB قبل تركيبه: مثلثات، ميشات، خامات، تكستشرات، أبعاد.
# الاستخدام:  GLB=res://assets/facades/facade_a_cream_3f.glb godot --headless --script tests/glb_audit.gd
func _initialize() -> void:
	var p := OS.get_environment("GLB")
	if p == "":
		print("GLB env فاضي")
		quit(1)
		return
	var ab = load("res://scripts/apartment_building.gd")
	var r: Dictionary = ab.audit(p)
	print("=== AUDIT ", p)
	for k in ["ok", "error", "scene_ok", "nodes", "meshes", "triangles", "materials", "std_materials", "textures", "tex_max"]:
		print("  %s = %s" % [k, str(r.get(k))])
	print("  aabb = ", r.get("aabb"))
	print("  non_std = ", r.get("non_std_materials"))
	print("  heavy = ", r.get("heavy_meshes"))
	var ts: Array = r.get("tex_sizes", [])
	if ts.size() > 0:
		print("  tex[0..4] = ", ts.slice(0, mini(5, ts.size())))
	quit(0)
