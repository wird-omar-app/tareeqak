extends SceneTree
# حارة مصرية — مولّد عمارات من أجزاء حقيقية بخامة محارة وظل شمس.
# كل واجهة على z=0 والمحتوى عند z>0 (بره الحيطة).

var parts := 0
var tris := 0
var tex_sand: Texture2D
var tex_grey: Texture2D
var tex_ochre: Texture2D
var mat_cache := {}

func _init_mats() -> void:
	tex_sand = load("res://assets/textures/plaster_sand.png")
	tex_grey = load("res://assets/textures/plaster_grey.png")
	tex_ochre = load("res://assets/textures/plaster_ochre.png")

func _mat(tex: Texture2D, col: Color) -> StandardMaterial3D:
	var key := str(tex) + str(col)
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = col
	m.uv1_scale = Vector3(1, 1, 1)
	m.roughness = 0.92
	mat_cache[key] = m
	return m

# mesh من مثلثات + UV مستوية (كل ٢ متر تكرار)
func _mesh(parent: Node3D, verts: Array, uvs: Array, col: Color, tex: Texture2D) -> void:
	if verts.size() < 3:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in verts.size():
		st.set_uv(uvs[i])
		st.set_color(col)
		st.add_vertex(verts[i])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(tex, col)
	parent.add_child(mi)
	parts += 1
	tris += verts.size() / 3

func _cube(parent: Node3D, c: Vector3, s: Vector3, col: Color, tex: Texture2D) -> void:
	var h := s * 0.5
	var p := [
		c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z)]
	var faces := [
		[[0, 1, 2, 3], Vector2(s.x, s.y)], [[5, 4, 7, 6], Vector2(s.x, s.y)],
		[[4, 0, 3, 7], Vector2(s.z, s.y)], [[1, 5, 6, 2], Vector2(s.z, s.y)],
		[[3, 2, 6, 7], Vector2(s.x, s.z)], [[4, 5, 1, 0], Vector2(s.x, s.z)]]
	var v: Array = []
	var uv: Array = []
	for f in faces:
		var q: Array = f[0]
		var sz: Vector2 = f[1]
		var a: Vector3 = p[q[0]]
		var b: Vector3 = p[q[1]]
		var cc: Vector3 = p[q[2]]
		var d: Vector3 = p[q[3]]
		var u: float = sz.x / 3.5
		var w: float = sz.y / 3.5
		v.append_array([a, b, cc, a, cc, d])
		uv.append_array([Vector2(0, w), Vector2(u, w), Vector2(u, 0), Vector2(0, w), Vector2(u, 0), Vector2(0, 0)])
	_mesh(parent, v, uv, col, tex)

func _bar(parent: Node3D, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var dir := (b - a)
	var up := Vector3(0, 1, 0) if absf(dir.normalized().dot(Vector3(0, 1, 0))) < 0.9 else Vector3(1, 0, 0)
	var side := dir.normalized().cross(up).normalized() * r
	var fwd := side.cross(dir.normalized()).normalized() * r
	var corners := [a + side + fwd, a - side + fwd, a - side - fwd, a + side - fwd,
					b + side + fwd, b - side + fwd, b - side - fwd, b + side - fwd]
	var v: Array = []
	var uv: Array = []
	for pair in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7], [1, 0, 3, 2]]:
		v.append_array([corners[pair[0]], corners[pair[1]], corners[pair[2]],
						corners[pair[0]], corners[pair[2]], corners[pair[3]]])
		for k in 6:
			uv.append(Vector2(0.5, 0.5))
	_mesh(parent, v, uv, col, null)

# ---- هدوم حقيقية على الحبل ----
func _cloth(parent: Node3D, kind: String, top: Vector3, col: Color) -> void:
	var v: Array = []
	var uv: Array = []
	match kind:
		"tee":
			var w := 0.46
			var h := 0.62
			var seg := 4
			for i in seg:
				var x0 := -w * 0.5 + w * float(i) / float(seg)
				var x1 := -w * 0.5 + w * float(i + 1) / float(seg)
				var y0 := -h + (0.05 if i % 2 == 0 else -0.02)
				var y1 := -h + (0.05 if (i + 1) % 2 == 0 else -0.02)
				v.append_array([top + Vector3(x0, 0, 0), top + Vector3(x1, 0, 0), top + Vector3(x1, y1, 0)])
				v.append_array([top + Vector3(x0, 0, 0), top + Vector3(x1, y1, 0), top + Vector3(x0, y0, 0)])
			# كمين
			v.append_array([top + Vector3(-w * 0.5, 0, 0), top + Vector3(-w * 0.5 - 0.14, -0.16, 0), top + Vector3(-w * 0.5, -0.26, 0)])
			v.append_array([top + Vector3(w * 0.5, 0, 0), top + Vector3(w * 0.5, -0.26, 0), top + Vector3(w * 0.5 + 0.14, -0.16, 0)])
		"towel":
			var w := 0.40
			var h := 0.78
			v.append_array([top + Vector3(-w * 0.5, 0, 0), top + Vector3(w * 0.5, 0, 0), top + Vector3(w * 0.5, -h, 0.03), top + Vector3(-w * 0.5, 0, 0), top + Vector3(w * 0.5, -h, 0.03), top + Vector3(-w * 0.5, -h, 0.03)])
		"galabiya":
			var w := 0.34
			var h := 1.05
			v.append_array([top + Vector3(-w * 0.5, 0, 0), top + Vector3(w * 0.5, 0, 0), top + Vector3(w * 0.85, -h, 0.02), top + Vector3(-w * 0.5, 0, 0), top + Vector3(w * 0.85, -h, 0.02), top + Vector3(-w * 0.85, -h, 0.02)])
			v.append_array([top + Vector3(-w * 0.5, 0, 0), top + Vector3(-w * 0.85, -h, 0.02), top + Vector3(-w * 0.5 - 0.16, -0.30, 0)])
			v.append_array([top + Vector3(w * 0.5, 0, 0), top + Vector3(w * 0.5 + 0.16, -0.30, 0), top + Vector3(w * 0.85, -h, 0.02)])
		_:
			v.append_array([top, top + Vector3(0.10, 0, 0), top + Vector3(0.10, -0.22, 0), top, top + Vector3(0.10, -0.22, 0), top + Vector3(0, -0.22, 0)])
	for k in v.size():
		uv.append(Vector2(0.5, 0.5))
	_mesh(parent, v, uv, col, null)

func _window(parent: Node3D, c: Vector3, w: float, h: float, z: float, variant: int) -> void:
	var frame_col := Color("#e6e0d0")
	var tex: Texture2D = tex_sand
	# عتب وإطار ببروز
	_cube(parent, Vector3(c.x, c.y - h * 0.5 - 0.06, z + 0.10), Vector3(w + 0.34, 0.14, 0.26), frame_col, tex)
	_cube(parent, Vector3(c.x, c.y + h * 0.5 + 0.06, z + 0.06), Vector3(w + 0.24, 0.12, 0.18), frame_col, tex)
	_cube(parent, Vector3(c.x - w * 0.5 - 0.08, c.y, z + 0.06), Vector3(0.12, h, 0.16), frame_col, tex)
	_cube(parent, Vector3(c.x + w * 0.5 + 0.08, c.y, z + 0.06), Vector3(0.12, h, 0.16), frame_col, tex)
	# أوضة جوّه الشباك: حيطة بلون + عنصر واحد + نور
	var room_col := Color("#e8d3b0") if variant != 2 else Color("#f0e2c4")
	_cube(parent, Vector3(c.x, c.y, z + 0.004), Vector3(w - 0.02, h - 0.02, 0.01), room_col, tex)
	if variant == 0:
		_cube(parent, Vector3(c.x + w * 0.18, c.y - h * 0.30, z + 0.02), Vector3(w * 0.42, h * 0.30, 0.02), Color("#7f9a6a"), tex)   # سرير
		_cube(parent, Vector3(c.x - w * 0.20, c.y + h * 0.22, z + 0.02), Vector3(w * 0.34, h * 0.18, 0.02), Color("#b08a5a"), tex)   # رف
	elif variant == 1:
		_cube(parent, Vector3(c.x - w * 0.22, c.y - h * 0.10, z + 0.02), Vector3(w * 0.40, h * 0.70, 0.02), Color("#a8743f"), tex)   # ستارة
	else:
		_cube(parent, Vector3(c.x + w * 0.16, c.y - h * 0.18, z + 0.02), Vector3(w * 0.50, h * 0.44, 0.02), Color("#6f7f8f"), tex)
	# الزجاج قدام الأوضة
	_cube(parent, Vector3(c.x, c.y, z + 0.035), Vector3(w, h, 0.02), Color(0.55, 0.72, 0.82, 0.35) if variant == 2 else Color(0.35, 0.45, 0.52, 0.45), tex)
	if variant == 0:
		# ستارة مسدلة
		_cube(parent, Vector3(c.x - w * 0.32, c.y - 0.06, z + 0.06), Vector3(w * 0.30, h * 0.9, 0.03), Color("#d8c8b0"), tex)
		_cube(parent, Vector3(c.x + w * 0.38, c.y - 0.02, z + 0.06), Vector3(w * 0.22, h * 0.96, 0.03), Color("#c9b79c"), tex)
	elif variant == 1:
		# مشربية خشب
		var wood := Color("#7a5230")
		for i in 6:
			var x := c.x - w * 0.42 + w * 0.84 * float(i) / 5.0
			_bar(parent, Vector3(x, c.y - h * 0.46, z + 0.11), Vector3(x, c.y + h * 0.46, z + 0.11), 0.016, wood)
		for j in 4:
			var y := c.y - h * 0.36 + h * 0.24 * float(j)
			_bar(parent, Vector3(c.x - w * 0.44, y, z + 0.11), Vector3(c.x + w * 0.44, y, z + 0.11), 0.014, wood.darkened(0.18))
	else:
		# شباك مفتوح ونور جوّه
		_cube(parent, Vector3(c.x - w * 0.52, c.y + 0.02, z + 0.14), Vector3(w * 0.34, h * 0.96, 0.04), frame_col.darkened(0.08), tex)

func _balcony(parent: Node3D, c: Vector3, w: float, z: float, floor_i: int, rng: RandomNumberGenerator) -> void:
	var slab := Color("#d3c9b6")
	var tex: Texture2D = tex_sand
	var depth := 0.55
	# بلاطة ناتجة ٥٥ سم + وشها التحتاني + حيطة جانبية
	_cube(parent, Vector3(c.x, c.y, z + depth * 0.5), Vector3(w, 0.16, depth), slab, tex)
	_cube(parent, Vector3(c.x, c.y - 0.11, z + depth * 0.5), Vector3(w - 0.04, 0.06, depth - 0.04), slab.darkened(0.28), tex)
	_cube(parent, Vector3(c.x - w * 0.5 + 0.04, c.y + 0.10, z + depth * 0.5), Vector3(0.08, 0.30, depth), slab.darkened(0.12), tex)
	_cube(parent, Vector3(c.x + w * 0.5 - 0.04, c.y + 0.10, z + depth * 0.5), Vector3(0.08, 0.30, depth), slab.darkened(0.12), tex)
	# درابزين حديد
	var iron := Color("#37423d")
	var rz := z + depth - 0.04
	var n := int(maxf(4.0, w / 0.30))
	for i in n:
		var x := c.x - w * 0.47 + w * 0.94 * float(i) / float(n - 1)
		_bar(parent, Vector3(x, c.y + 0.08, rz), Vector3(x, c.y + 1.00, rz), 0.014, iron)
	_bar(parent, Vector3(c.x - w * 0.47, c.y + 1.00, rz), Vector3(c.x + w * 0.47, c.y + 1.00, rz), 0.022, iron)
	_bar(parent, Vector3(c.x - w * 0.47, c.y + 0.55, rz), Vector3(c.x + w * 0.47, c.y + 0.55, rz), 0.012, iron)
	_bar(parent, Vector3(c.x - w * 0.47, c.y + 0.08, rz), Vector3(c.x - w * 0.47, c.y + 1.00, z + 0.02), 0.014, iron)
	_bar(parent, Vector3(c.x + w * 0.47, c.y + 0.08, rz), Vector3(c.x + w * 0.47, c.y + 1.00, z + 0.02), 0.014, iron)
	# حبل غسيل مايل شوية وهدوم حقيقية
	var y0 := c.y + 1.42
	var sag := 0.10
	_bar(parent, Vector3(c.x - w * 0.44, y0, rz - 0.22), Vector3(c.x, y0 - sag, rz - 0.22), 0.006, Color("#ddd6c6"))
	_bar(parent, Vector3(c.x, y0 - sag, rz - 0.22), Vector3(c.x + w * 0.44, y0, rz - 0.22), 0.006, Color("#ddd6c6"))
	var kinds := ["tee", "towel", "galabiya", "sock"]
	var cols := [Color("#b8483c"), Color("#e8e2d2"), Color("#4a6f8a"), Color("#c9a83f"), Color("#6f8f5f")]
	var count := rng.randi_range(3, 4)
	for k in count:
		var t := (float(k) + 1.0) / float(count + 1)
		var x2 := c.x - w * 0.40 + w * 0.80 * t
		var yy := y0 - sag * (1.0 - absf(2.0 * t - 1.0))
		_cloth(parent, kinds[(floor_i + k) % kinds.size()], Vector3(x2, yy - 0.02, rz - 0.24), cols[(floor_i + k) % cols.size()])

func _ac(parent: Node3D, c: Vector3, z: float) -> void:
	var tex: Texture2D = tex_sand
	_cube(parent, Vector3(c.x, c.y, z + 0.24), Vector3(0.78, 0.52, 0.36), Color("#e9ebe8"), tex)
	_cube(parent, Vector3(c.x, c.y, z + 0.43), Vector3(0.62, 0.36, 0.02), Color("#a9ada9"), tex)
	_bar(parent, Vector3(c.x + 0.24, c.y - 0.10, z + 0.44), Vector3(c.x + 0.24, c.y + 0.10, z + 0.44), 0.14, Color("#8b8f8b"))

func _sign(parent: Node3D, pos: Vector3, w: float, h: float, text: String, bg: Color, fg: Color) -> void:
	var tex: Texture2D = tex_sand
	_cube(parent, pos, Vector3(w, h, 0.10), bg, tex)
	_cube(parent, pos + Vector3(0, 0, 0.06), Vector3(w + 0.08, h + 0.08, 0.04), bg.darkened(0.3), tex)
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 96
	lb.pixel_size = h / 150.0
	lb.modulate = fg
	lb.outline_size = 0
	lb.no_depth_test = false
	lb.position = pos + Vector3(0, 0, 0.10)
	lb.double_sided = false
	parent.add_child(lb)

func _building(parent: Node3D, origin: Vector3, kind: int, rng: RandomNumberGenerator) -> void:
	var W := 9.0
	var FH := 3.0
	var floors := 5 if kind != 1 else 4
	if kind == 2:
		W = 7.0
	var tex: Texture2D = tex_sand if kind == 0 else (tex_grey if kind == 1 else tex_ochre)
	var body := Color("#ffffff") if kind == 0 else (Color("#f2efe8") if kind == 1 else Color("#f6e6c8"))
	var zf := origin.z
	var cx := origin.x
	var node := Node3D.new()
	parent.add_child(node)
	node.position = Vector3.ZERO
	# جسم العمارة
	_cube(node, Vector3(cx, floors * FH * 0.5, zf - 4.0), Vector3(W, floors * FH, 8.0), body, tex)
	for f in floors + 1:
		_cube(node, Vector3(cx, f * FH, zf - 0.02), Vector3(W + 0.18, 0.16, 0.24), body.darkened(0.10), tex)
	# الدور الأرضي: محل
	var shop_col := Color("#6d5643")
	_cube(node, Vector3(cx - W * 0.18, 1.45, zf + 0.05), Vector3(W * 0.44, 2.5, 0.12), shop_col, tex)
	var nsl := 11
	for i in nsl:
		var x := cx - W * 0.18 - W * 0.20 + W * 0.40 * float(i) / float(nsl - 1)
		_bar(node, Vector3(x, 0.32, zf + 0.14), Vector3(x, 2.62, zf + 0.14), 0.028, Color("#8a6d52"))
	var signs := [["بقالة الحاج سيد", Color("#1f6b4a"), Color("#f6ecd6")],
				  ["ورشة النجارة", Color("#7a4a2a"), Color("#f2e2c4")],
				  ["قهوة الأمانة", Color("#25455f"), Color("#f0e0b8")]]
	var sg: Array = signs[kind % signs.size()]
	_sign(node, Vector3(cx - W * 0.18, 2.95, zf + 0.22), W * 0.46, 0.52, sg[0], sg[1], sg[2])
	# باب عمارة
	_cube(node, Vector3(cx + W * 0.28, 1.25, zf + 0.06), Vector3(1.1, 2.1, 0.12), Color("#4a3a28"), tex)
	_cube(node, Vector3(cx + W * 0.28, 2.36, zf + 0.10), Vector3(1.3, 0.14, 0.20), Color("#d9d3c4"), tex)
	# الأدوار
	for f in range(1, floors):
		var y := float(f) * FH + 1.35
		for k in 2:
			var x := cx - W * 0.24 + float(k) * W * 0.52
			var variant := (f + k + kind) % 3
			_window(node, Vector3(x, y, zf), 1.35, 1.75, zf, variant)
			_balcony(node, Vector3(x, float(f) * FH + 0.10, zf), 2.9, zf, f + k, rng)
			if (f + k + kind) % 2 == 0:
				_ac(node, Vector3(x + W * 0.17, y + 0.55, zf), zf)
	# السطح
	_cube(node, Vector3(cx, floors * FH + 0.34, zf - 0.02), Vector3(W + 0.24, 0.68, 0.22), body.darkened(0.16), tex)
	_cube(node, Vector3(cx - W * 0.22, floors * FH + 0.86, zf - 3.0), Vector3(1.4, 1.2, 1.4), Color("#2f5f8a"), tex)
	_cube(node, Vector3(cx + W * 0.24, floors * FH + 0.52, zf - 2.2), Vector3(1.2, 0.12, 1.2), Color("#cfcabf"), tex)

func _initialize() -> void:
	_init_mats()
	var root3 := Node3D.new()
	root.add_child(root3)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#a9cbe6")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#cfe0ee")
	e.ambient_light_energy = 0.18
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	root3.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, 62, 0)
	sun.light_energy = 0.78
	sun.light_color = Color("#fff2dc")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	sun.shadow_bias = 0.02
	root3.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#8f8878")
	gm.roughness = 1.0
	g.material_override = gm
	root3.add_child(g)

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	_building(root3, Vector3(-5.6, 0, 0), 0, rng)
	_building(root3, Vector3(4.6, 0, 0), 1, rng)
	_building(root3, Vector3(13.4, 0, 0), 2, rng)

	var cam := Camera3D.new()
	cam.position = Vector3(4.0, 8.0, 42.0)
	cam.fov = 52.0
	cam.rotation_degrees = Vector3(-6, 8, 0)
	root3.add_child(cam)
	cam.current = true
	print("BUILD parts=%d tris=%d" % [parts, tris])

var shots := [
	[Vector3(4.0, 8.0, 42.0), Vector3(-6, 8, 0), 52.0],
	[Vector3(0.5, 2.0, 24.0), Vector3(-7, 0, 0), 58.0],
	[Vector3(19.0, 5.0, 27.0), Vector3(-5, 26, 0), 52.0],
	[Vector3(-0.5, 3.6, 13.5), Vector3(-4.8, 20.7, 0), 52.0]]

func _process(delta: float) -> bool:
	var f := Engine.get_process_frames()
	if f == 6:
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/harah_a.png")
		_apply(1)
	elif f == 9:
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/harah_b.png")
		_apply(2)
	elif f == 12:
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/harah_c.png")
		_apply(3)
	elif f == 15:
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/harah_close.png")
		print("saved 4")
		return true
	return false

func _apply(i: int) -> void:
	var c: Camera3D = get_cam()
	if c == null:
		return
	c.position = shots[i][0]
	c.rotation_degrees = shots[i][1]
	c.fov = shots[i][2]

var _cam_ref: Camera3D = null
func get_cam() -> Camera3D:
	if _cam_ref != null:
		return _cam_ref
	for n in root.find_children("*", "Camera3D", true, false):
		_cam_ref = n as Camera3D
		return _cam_ref
	return null
