extends SceneTree
# عمارة مصرية من أجزاء حقيقية: بلاطات بلكونات، درابزين، غسيل، شبابيك بعمق،
# مشربية خشب، تكييفات، ستائر، يافطة عربي، خزان مياه وطبق دش على السطح.
var parts := 0
var tris := 0

func _mesh(parent: Node3D, verts: Array, col: Color) -> void:
	if verts.size() < 3:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: Vector3 = (verts[1] - verts[0]).cross(verts[2] - verts[0]).normalized()
	for i in range(0, verts.size(), 3):
		var a: Vector3 = verts[i]
		var b: Vector3 = verts[i + 1]
		var c: Vector3 = verts[i + 2]
		var nn: Vector3 = (b - a).cross(c - a).normalized()
		for v in [a, b, c]:
			st.set_normal(nn)
			st.set_color(col)
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.85
	mi.material_override = m
	parent.add_child(mi)
	parts += 1
	tris += verts.size() / 3

# مكعب بست وجوه (واجهة مش مسطحة)
func _cube(parent: Node3D, c: Vector3, s: Vector3, col: Color) -> void:
	var h := s * 0.5
	var p := [
		c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z)]
	var f := [
		[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]
	var v: Array = []
	for q in f:
		var a: Vector3 = p[q[0]]
		var b: Vector3 = p[q[1]]
		var cc: Vector3 = p[q[2]]
		var d: Vector3 = p[q[3]]
		v.append_array([a, b, cc, a, cc, d])
	_mesh(parent, v, col)

func _bar(parent: Node3D, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var dir := (b - a)
	var up := Vector3(0, 1, 0) if absf(dir.normalized().dot(Vector3(0, 1, 0))) < 0.9 else Vector3(1, 0, 0)
	var side := dir.normalized().cross(up).normalized() * r
	var fwd := side.cross(dir.normalized()).normalized() * r
	var v: Array = []
	var corners := [a + side + fwd, a - side + fwd, a - side - fwd, a + side - fwd,
					b + side + fwd, b - side + fwd, b - side - fwd, b + side - fwd]
	for pair in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7], [1, 0, 3, 2]]:
		v.append_array([corners[pair[0]], corners[pair[1]], corners[pair[2]],
						corners[pair[0]], corners[pair[2]], corners[pair[3]]])
	_mesh(parent, v, col)

func _window(parent: Node3D, c: Vector3, w: float, h: float, z: float, lit: bool) -> void:
	# عمق: تجويف + إطار + زجاج + ستارة
	var frame_col := Color("#d9d3c4")
	_cube(parent, Vector3(c.x, c.y, z + 0.06), Vector3(w + 0.22, 0.10, 0.14), frame_col)   # عتب تحت
	_cube(parent, Vector3(c.x, c.y + h * 0.5, z + 0.06), Vector3(w + 0.22, 0.10, 0.14), frame_col)
	_cube(parent, Vector3(c.x - w * 0.5, c.y, z + 0.06), Vector3(0.10, h, 0.14), frame_col)
	_cube(parent, Vector3(c.x + w * 0.5, c.y, z + 0.06), Vector3(0.10, h, 0.14), frame_col)
	_cube(parent, Vector3(c.x, c.y, z + 0.03), Vector3(w - 0.06, h - 0.06, 0.04),
		Color("#9fc4d8") if lit else Color("#2b3a44"))
	_cube(parent, Vector3(c.x, c.y, z + 0.02), Vector3(w * 0.06, h - 0.06, 0.03), frame_col)  # قايم وسط
	# ستارة جوّه
	var cur := Color("#c9b7a0") if not lit else Color("#f0e0c0")
	_cube(parent, Vector3(c.x - w * 0.22, c.y - 0.04, z + 0.055), Vector3(w * 0.44, h * 0.92, 0.03), cur)

func _mashrabiya(parent: Node3D, c: Vector3, w: float, h: float, z: float) -> void:
	var wood := Color("#7a5230")
	_cube(parent, Vector3(c.x, c.y, z + 0.05), Vector3(w, h, 0.10), Color("#6a4628"))
	var n := 5
	for i in n:
		var x := c.x - w * 0.4 + w * 0.8 * float(i) / float(n - 1)
		_bar(parent, Vector3(x, c.y - h * 0.45, z + 0.12), Vector3(x, c.y + h * 0.45, z + 0.12), 0.018, wood)
	for j in 3:
		var y := c.y - h * 0.32 + h * 0.32 * float(j)
		_bar(parent, Vector3(c.x - w * 0.42, y, z + 0.12), Vector3(c.x + w * 0.42, y, z + 0.12), 0.016, wood.darkened(0.15))

func _balcony(parent: Node3D, c: Vector3, w: float, z: float, floor_i: int) -> void:
	var slab := Color("#cfc6b4")
	_cube(parent, Vector3(c.x, c.y, z + 0.62), Vector3(w, 0.16, 1.24), slab)     # بلاطة
	_cube(parent, Vector3(c.x, c.y + 0.10, z + 0.02), Vector3(w, 0.10, 0.12), slab.darkened(0.1))
	# درابزين حديد
	var iron := Color("#3d4a44")
	var n := int(maxf(4.0, w / 0.34))
	for i in n:
		var x := c.x - w * 0.47 + w * 0.94 * float(i) / float(n - 1)
		_bar(parent, Vector3(x, c.y + 0.12, z + 1.18), Vector3(x, c.y + 1.02, z + 1.18), 0.016, iron)
	_bar(parent, Vector3(c.x - w * 0.47, c.y + 1.02, z + 1.18), Vector3(c.x + w * 0.47, c.y + 1.02, z + 1.18), 0.022, iron)
	# جوانب الدرابزين
	_bar(parent, Vector3(c.x - w * 0.47, c.y + 0.12, z + 1.18), Vector3(c.x - w * 0.47, c.y + 1.02, z - 0.06), 0.016, iron)
	_bar(parent, Vector3(c.x + w * 0.47, c.y + 0.12, z + 1.18), Vector3(c.x + w * 0.47, c.y + 1.02, z - 0.06), 0.016, iron)
	# حبل غسيل وهـدوم
	if floor_i % 2 == 1:
		_bar(parent, Vector3(c.x - w * 0.42, c.y + 1.55, z + 0.75), Vector3(c.x + w * 0.42, c.y + 1.52, z + 0.75), 0.008, Color("#d8d2c4"))
		var cols := [Color("#c4553f"), Color("#3f6f8a"), Color("#d9c27a"), Color("#7a9a6a")]
		for k in 3:
			var x2 := c.x - w * 0.28 + w * 0.28 * float(k)
			var cc: Color = cols[(floor_i + k) % cols.size()]
			_cube(parent, Vector3(x2, c.y + 1.28, z + 0.75), Vector3(0.34, 0.52, 0.02), cc)

func _ac(parent: Node3D, c: Vector3, z: float) -> void:
	_cube(parent, Vector3(c.x, c.y, z + 0.26), Vector3(0.78, 0.52, 0.36), Color("#e6e8e6"))
	_cube(parent, Vector3(c.x, c.y, z + 0.45), Vector3(0.62, 0.36, 0.03), Color("#b9bcb8"))
	_bar(parent, Vector3(c.x + 0.2, c.y, z + 0.46), Vector3(c.x + 0.2, c.y, z + 0.45), 0.12, Color("#8f938f"))

func _initialize() -> void:
	var root3 := Node3D.new()
	root.add_child(root3)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#a8c8e0")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#dbe7f0")
	e.ambient_light_energy = 1.0
	env.environment = e
	root3.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 52, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	root3.add_child(sun)

	# الأرض
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#b9b0a0")
	g.material_override = gm
	root3.add_child(g)

	var W := 9.0
	var FH := 3.0
	var floors := 5
	var zf := 0.0
	var body := Color("#d9cbb0")
	# جسم العمارة
	_cube(root3, Vector3(0, floors * FH * 0.5, zf - 4.0), Vector3(W, floors * FH, 8.0), body)
	# كسوة/إفريز بين الأدوار
	for f in floors + 1:
		_cube(root3, Vector3(0, f * FH, zf - 0.06), Vector3(W + 0.14, 0.18, 0.2), body.darkened(0.12))
	# الدور الأرضي: محل بشيش ومظلة ويافطة
	_cube(root3, Vector3(-1.6, 1.5, zf + 0.03), Vector3(3.6, 2.6, 0.12), Color("#6d5643"))
	for i in 11:
		_bar(root3, Vector3(-3.2 + float(i) * 0.32, 0.35, zf + 0.12), Vector3(-3.2 + float(i) * 0.32, 2.7, zf + 0.12), 0.03, Color("#8a6d52"))
	_cube(root3, Vector3(-1.6, 2.95, zf - 0.35), Vector3(4.2, 0.55, 0.9), Color("#2f6f52"))     # يافطة
	_cube(root3, Vector3(2.3, 1.3, zf + 0.02), Vector3(1.5, 2.2, 0.12), Color("#4a3a28"))       # باب المحل
	# الشبابيك والبلكونات
	for f in range(1, floors):
		var y := float(f) * FH + 1.35
		for k in 2:
			var x := -2.4 + float(k) * 4.8
			_window(root3, Vector3(x, y, zf + 0.02), 1.3, 1.7, zf, (f + k) % 3 == 0)
			_balcony(root3, Vector3(x, float(f) * FH + 0.10, zf), 2.9, zf, f)
			if (f + k) % 2 == 0:
				_ac(root3, Vector3(x + 1.9, y + 0.55, zf), zf)
		_mashrabiya(root3, Vector3(3.2, y, zf), 1.1, 1.6, zf)
	# السطح: سور + خزان + طبق
	_cube(root3, Vector3(0, floors * FH + 0.35, zf - 0.06), Vector3(W + 0.2, 0.7, 0.2), body.darkened(0.18))
	_cube(root3, Vector3(-2.2, floors * FH + 0.85, zf - 3.2), Vector3(1.4, 1.2, 1.4), Color("#2f5f8a"))
	_cube(root3, Vector3(2.6, floors * FH + 0.5, zf - 2.4), Vector3(1.2, 0.12, 1.2), Color("#c9c4b8"))

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 6.0, 26.0)
	cam.fov = 52.0
	cam.rotation_degrees = Vector3(-3, 0, 0)
	root3.add_child(cam)
	cam.current = true
	print("BUILD parts=%d tris=%d" % [parts, tris])

func _process(delta: float) -> bool:
	if Engine.get_process_frames() > 6:
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/harah_building1.png")
		print("saved")
		return true
	return false
