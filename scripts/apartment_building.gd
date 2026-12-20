extends RefCounted
# عمارة يدخلها اللاعب — نفس العالم، مفيش loading ومفيش مشهد جديد.
#
# الاستخدام (لما الـGLB يوصل):
#   var b := load("res://scripts/apartment_building.gd")
#   var cfg := {
#     "floors": 4,
#     "door": Vector3(0, 0, 2.6),        # مكان باب العمارة في الإحداثيات المحلية
#     "door_size": Vector3(1.1, 2.2, 0.12),
#     "stairs": [{"from": Vector3(-3, 0, 0), "to": Vector3(-3, 3.2, 4.2), "width": 1.3}],
#     "apartments": [Vector3(-4, 0, 0), Vector3(4, 0, 0), ...],   # مكان باب كل شقة
#   }
#   var node := b.spawn(world, "res://assets/buildings/apartment_4f.glb", Vector3(20, 0, -9), PI, cfg)
#
# المهم: الأبواب بتتسجّل في قايمة التارجتس اللي main بيقراها، والسلم بياخد
# كوليزر برامب مخفي لأن CharacterBody3D في Godot 4 مش بيطلع درج لوحده.

# ---------- تدقيق الأصل قبل ما نركّبه ----------
static func audit(glb_path: String) -> Dictionary:
	var out := {
		"path": glb_path, "ok": false, "error": "",
		"scene_ok": false, "meshes": 0, "nodes": 0,
		"triangles": 0, "vertices": 0,
		"materials": 0, "std_materials": 0, "non_std_materials": [],
		"textures": 0, "tex_sizes": [], "tex_max": 0,
		"aabb": Vector3.ZERO, "aabb_min": Vector3.ZERO, "aabb_max": Vector3.ZERO,
		"heavy_meshes": [],
	}
	if not ResourceLoader.exists(glb_path):
		out["error"] = "الملف مش موجود"
		return out
	var ps = load(glb_path)
	if ps == null:
		out["error"] = "Godot فشل يحمّل الملف (مش GLB سليم؟)"
		return out
	if not (ps is PackedScene):
		out["error"] = "مش PackedScene — الاستيراد مش scene واحدة"
		return out
	out["scene_ok"] = true
	var root = ps.instantiate()
	if root == null:
		out["error"] = "instantiate رجّع null"
		return out
	var mats := {}
	var texs := {}
	var amin := Vector3(INF, INF, INF)
	var amax := Vector3(-INF, -INF, -INF)
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while stack.size() > 0:
		var ent: Array = stack.pop_back()
		var nd: Node = ent[0]
		var xf: Transform3D = ent[1]
		out["nodes"] = int(out["nodes"]) + 1
		var xf2: Transform3D = xf
		if nd is Node3D:
			xf2 = xf * (nd as Node3D).transform
		for ch in nd.get_children():
			stack.append([ch, xf2])
		if nd is MeshInstance3D and nd.mesh != null:
			out["meshes"] = int(out["meshes"]) + 1
			var m: Mesh = nd.mesh
			var tris := 0
			for s in m.get_surface_count():
				var arr = m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				if idx != null:
					tris += int(idx.size()) / 3
				else:
					var v = arr[Mesh.ARRAY_VERTEX]
					if v != null:
						tris += int(v.size()) / 3
				var mm = m.surface_get_material(s)
				if mm != null:
					mats[mm] = true
			out["triangles"] = int(out["triangles"]) + tris
			var ab: AABB = xf2 * m.get_aabb()
			amin = Vector3(min(amin.x, ab.position.x), min(amin.y, ab.position.y), min(amin.z, ab.position.z))
			amax = Vector3(max(amax.x, ab.end.x), max(amax.y, ab.end.y), max(amax.z, ab.end.z))
			if tris > 20000:
				out["heavy_meshes"].append([nd.name, tris])
	for mm2 in mats.keys():
		out["materials"] = int(out["materials"]) + 1
		if mm2 is StandardMaterial3D:
			out["std_materials"] = int(out["std_materials"]) + 1
			for k in ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture"]:
				var t = mm2.get(k)
				if t != null:
					texs[t] = true
		else:
			out["non_std_materials"].append(mm2.get_class() if mm2 != null else "null")
	for t2 in texs.keys():
		out["textures"] = int(out["textures"]) + 1
		var sz: int = maxi(t2.get_width(), t2.get_height())
		out["tex_sizes"].append([t2.resource_path.get_file(), t2.get_width(), t2.get_height()])
		out["tex_max"] = maxi(int(out["tex_max"]), sz)
	if amin.x < INF:
		out["aabb_min"] = amin
		out["aabb_max"] = amax
		out["aabb"] = amax - amin
	root.queue_free()
	out["ok"] = true
	return out


# trimesh مع استبعاد منطقة: بنشيل أي مثلث مركزه جوه واحد من البوكسات.
# بنستخدمها عشان نفضّي منطقة السلم من كوليزر الشل ونسيب البرامب لوحده.
static func _trimesh_excluding(mesh: Mesh, boxes: Array) -> ConcavePolygonShape3D:
	var faces := PackedVector3Array()
	for s in mesh.get_surface_count():
		var arr = mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if v == null:
			continue
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx != null:
			for i in range(0, idx.size(), 3):
				var a := v[idx[i]]
				var b := v[idx[i + 1]]
				var c := v[idx[i + 2]]
				if _skipped(a, boxes) or _skipped(b, boxes) or _skipped(c, boxes):
					continue
				faces.append(a)
				faces.append(b)
				faces.append(c)
		else:
			for i in range(0, v.size(), 3):
				var a2 := v[i]
				var b2 := v[i + 1]
				var c2 := v[i + 2]
				if _skipped(a2, boxes) or _skipped(b2, boxes) or _skipped(c2, boxes):
					continue
				faces.append(a2)
				faces.append(b2)
				faces.append(c2)
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(faces)
	return sh

static func _skipped(c: Vector3, boxes: Array) -> bool:
	for bx in boxes:
		if (bx as AABB).has_point(c):
			return true
	return false

# ---------- التركيب في العالم ----------
static func spawn(world: Node3D, glb_path: String, pos: Vector3, yaw: float, cfg: Dictionary) -> Node3D:
	var ps = load(glb_path)
	if ps == null:
		push_error("apartment_building: مش قادر يحمّل " + glb_path)
		return null
	var holder := Node3D.new()
	holder.name = "ApartmentBuilding"
	holder.position = pos
	holder.rotation.y = yaw
	world.add_child(holder)
	var vis = ps.instantiate()
	holder.add_child(vis)
	# ===== مسارين =====
	# (أ) ملف كوليزر منفصل: المرئي من غير أي كوليزر، والفيزيكس من ملف box/ramp خفيف.
	# (ب) لو مفيش ملف كوليزر: كوليزر trimesh من المرئي نفسه (الوضع القديم).
	var cpath := String(cfg.get("collision_path", ""))
	var bodies := 0
	if cpath != "" and ResourceLoader.exists(cpath):
		var cps = load(cpath)
		if cps != null:
			var cvis = cps.instantiate()
			cvis.name = "CollisionMesh"
			holder.add_child(cvis)
			var cst: Array = [cvis]
			while cst.size() > 0:
				var cnd: Node = cst.pop_back()
				for ch in cnd.get_children():
					cst.append(ch)
				if cnd is MeshInstance3D and cnd.mesh != null:
					var sb0 := StaticBody3D.new()
					sb0.name = "col_" + String(cnd.name)
					var cs0 := CollisionShape3D.new()
					var sh0: ConcavePolygonShape3D = cnd.mesh.create_trimesh_shape()
					# الكوليزر بيجي من برنامج مودلينج ولفّه مش مضمون — من غير ده
					# اللاعب بيقع من فوق البلاطة لو اللف معكوس
					sh0.backface_collision = true
					cs0.shape = sh0
					sb0.add_child(cs0)
					cnd.add_child(sb0)
					bodies += 1
			holder.set_meta("bodies", bodies)
			holder.set_meta("doors", [])
			# MultiMesh لازم يتنفّذ قبل الرجوع — الأثاث المتكرر في ٨ شقق
			if bool(cfg.get("multimesh", true)):
				holder.set_meta("mm_saved", collapse_furniture(holder))
			return holder
	# كوليزر لكل ميش: floors وحيطان وسلالم — من غيرها اللاعب بيقع من غير ما يمشي جوه
	var stack: Array = [vis]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and nd.mesh != null:
			var only := String(cfg.get("collide_only", ""))
			if only != "" and not String(nd.name).contains(only):
				continue
			var sb := StaticBody3D.new()
			sb.name = "col_" + String(nd.name)
			var cs := CollisionShape3D.new()
			var ex: Array = cfg.get("exclude", [])
			if ex.size() > 0:
				cs.shape = _trimesh_excluding(nd.mesh, ex)
			else:
				cs.shape = nd.mesh.create_trimesh_shape()
			sb.add_child(cs)
			nd.add_child(sb)
			bodies += 1
	# برامب مخفي فوق كل سلم — CharacterBody3D مش بيطلع درجة لوحده
	for st in cfg.get("stairs", []):
		var a: Vector3 = st["from"]
		var b: Vector3 = st["to"]
		var w: float = float(st.get("width", 1.3))
		var flat := Vector3(b.x - a.x, 0, b.z - a.z)
		var run := flat.length()
		if run < 0.2:
			continue
		var rise: float = b.y - a.y
		var slope := atan2(rise, run)
		var length := sqrt(run * run + rise * rise)
		var sb2 := StaticBody3D.new()
		var cs2 := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(w, 0.10, length)
		cs2.shape = bs
		# المحور المحلي Z للبوكس يتبع اتجاه السلم بالظبط — أدق من تركيب زوايا أويلر
		var dir := (b - a).normalized()
		var right := dir.cross(Vector3.UP).normalized()
		if right.length() < 0.01:
			right = Vector3.RIGHT
		var realup := right.cross(dir).normalized()
		cs2.transform = Transform3D(Basis(right, realup, dir), (a + b) * 0.5)
		sb2.add_child(cs2)
		holder.add_child(sb2)
	# بساطات البسطة بين القلبات — من غيرها اللاعب بيطلع قلبة ويلاقي فراغ
	for ld in cfg.get("landings", []):
		var lp: Vector3 = ld["pos"]
		var ls: Vector3 = ld["size"]
		var sb4 := StaticBody3D.new()
		var cs4 := CollisionShape3D.new()
		var bs4 := BoxShape3D.new()
		bs4.size = ls
		cs4.shape = bs4
		cs4.position = lp
		sb4.add_child(cs4)
		holder.add_child(sb4)
	# أبواب: باب العمارة + باب كل شقة. كل باب ليه محور بيلف حوله.
	var doors := []
	var add_door := func(local_pos: Vector3, label: String, did: String, panel: Vector3):
		var pivot := Node3D.new()
		pivot.position = local_pos
		holder.add_child(pivot)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = panel
		mi.mesh = bm
		mi.position = Vector3(panel.x * 0.5, panel.y * 0.5, 0.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#6b4a2f")
		mat.roughness = 0.8
		mi.material_override = mat
		pivot.add_child(mi)
		var sb3 := StaticBody3D.new()
		var cs3 := CollisionShape3D.new()
		var bs3 := BoxShape3D.new()
		bs3.size = panel
		cs3.shape = bs3
		cs3.position = Vector3(panel.x * 0.5, panel.y * 0.5, 0.0)
		sb3.add_child(cs3)
		pivot.add_child(sb3)
		doors.append({"id": did, "label": label, "pivot": pivot, "open": false})
	if cfg.has("door"):
		var ds: Vector3 = cfg.get("door_size", Vector3(1.1, 2.2, 0.12))
		add_door.call(cfg["door"], "باب العمارة", "apt_building_door", ds)
	var i := 0
	for ap in cfg.get("apartments", []):
		add_door.call(ap, "شقة " + str(i + 1), "apt_door_%d" % i, Vector3(1.0, 2.1, 0.10))
		i += 1
	holder.set_meta("doors", doors)
	holder.set_meta("bodies", bodies)
	if bool(cfg.get("multimesh", true)):
		holder.set_meta("mm_saved", collapse_furniture(holder))
	return holder

# الأثاث نفسه متكرر في ٨ شقق = ٨ draw calls لنفس الميش. MultiMesh بيحوّلهم لواحد.
# الشل (solid) مش بيدخل هنا لأنه محتاج كوليزر لكل مثلث.
static func collapse_furniture(holder: Node3D) -> int:
	var inv: Transform3D = holder.global_transform.affine_inverse()
	var groups := {}
	var doomed := []
	var stack: Array = [holder]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and nd.mesh != null:
			if String(nd.name).contains("solid"):
				continue
			if nd.get_child_count() > 0:
				continue
			var key: int = nd.mesh.get_instance_id()
			if not groups.has(key):
				groups[key] = {"mesh": nd.mesh, "xs": []}
			groups[key]["xs"].append(inv * (nd as MeshInstance3D).global_transform)
			doomed.append(nd)
	var saved := 0
	for k in groups.keys():
		var g: Dictionary = groups[k]
		var xs: Array = g["xs"]
		if xs.size() < 2:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = g["mesh"]
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "MM_" + str(g["mesh"].get_instance_id())
		mmi.multimesh = mm
		holder.add_child(mmi)
		saved += xs.size() - 1
	for d in doomed:
		if is_instance_valid(d) and d.get_parent() != null:
			d.get_parent().remove_child(d)
			d.queue_free()
	return saved

# كل باب بيلف ٩٠ درجة حول محوره. بترجّع تارجتس جاهزة لـmain.
static func door_targets(holder: Node3D) -> Array:
	var out := []
	if holder == null or not holder.has_meta("doors"):
		return out
	for d in holder.get_meta("doors"):
		var pv: Node3D = d["pivot"]
		out.append({
			"id": d["id"],
			"label": d["label"],
			"pos": pv.global_position + Vector3(0, 1.0, 0),
			"pivot": pv,
			"open": false,
		})
	return out

static func toggle_door(t: Dictionary) -> void:
	var pv: Node3D = t["pivot"]
	t["open"] = not bool(t["open"])
	var tw := pv.create_tween()
	tw.tween_property(pv, "rotation:y", -PI * 0.5 if bool(t["open"]) else 0.0, 0.35)
