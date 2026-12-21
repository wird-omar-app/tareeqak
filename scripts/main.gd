extends Node3D
# «Simulator : Programming Life» (حياة مبرمج) — الشقة والشارع: منظور أول، مشي باللمس، وقت، مهمة، محرر كود، حفظ.

var clock_min: float = 8.0 * 60.0      # دقايق اليوم
var day: int = 1
var day_names := ["السبت", "الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة"]
var stats := {"id_expiry": 0, "id_no": "", "health": 84, "energy": 62, "mood": 70, "money": 2500, "has_car": false, "license": false, "car_license": false, "insurance": false, "car_name": "", "installment": 0, "installment_left": 0}
var minutes_per_second := 2.6

var player: CharacterBody3D
const FACADE_TEST := true
var facade_test_ref: Node3D = null
var cam: Camera3D
var _cam_settle := 0.0
var yaw := 0.0
var pitch := -0.04
var move_input := Vector2.ZERO
var controls_locked := false

const PyRunner = preload("res://systems/py_runner.gd")
const LessonScreen = preload("res://scripts/lesson_screen.gd")
const Lessons = preload("res://data/lessons.gd")
const BuildFlags = preload("res://data/build_flags.gd")
const CrashLog = preload("res://systems/crash_log.gd")
var lesson_scr: Control = null
var lesson_done: Array = [true, false, false, false, false, false]
var lesson_idx: int = 0
var lesson_open_id: String = "vars"
const SaveSystem = preload("res://systems/save_system.gd")
const SalaryScreen = preload("res://scripts/salary_screen.gd")
const InterviewScreen = preload("res://scripts/interview_screen.gd")
const PlacePanel = preload("res://scripts/place_panel.gd")
const PlacesData = preload("res://data/places.gd")
const Economy = preload("res://systems/economy.gd")
const Tasks = preload("res://data/tasks.gd")

var xp := 0
var task_index := 0
var work_layer: CanvasLayer
var editor: TextEdit
var out_label: Label
var run_ok := false
var current_task: Dictionary = {}

var font_r: Font
var font_b: Font
var font_m: Font

var lbl_clock: Label
var lbl_date: Label
var lbl_name: Label
var lbl_level: Label
var lbl_wanted: Label
var sitting := false
var id_panel: Panel
var lbl_id: Label
var journey_panel: Panel
var lbl_journey: Label
var mission_panel: Panel
var lbl_mission: Label
var goal_panel: Panel
var goal_title: Label
var goal_sub: Label
var goal_bar: Control
var lbl_money: Label
var bars := {}
var lbl_prompt: Label
var lbl_toast: Label
var fade_rect: ColorRect
var btn_interact: Button
var ctx_glyph: Control
var ctx_label: Label
var joy_base: Panel
var joy_knob: Panel

var world: Node3D
var location := "home"
var daylight: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var _sun_slot: int = -999
var env_ref: Environment
var graphics_quality: int = 1   # 0 منخفض · 1 متوسط · 2 عالي
const STEP_UP_H := 0.60
# إخفاء العمارات القديمة: الشارع يبقى فيه العمارة الجديدة بس (الأصول في الريبو زي ما هي)
const HIDE_OLD_BUILDINGS := true
var apt_building: Node3D = null
var gfx_panel: Panel
var start_layer: CanvasLayer
var refl_probe: ReflectionProbe
var vehicle: VehicleBody3D
var driving := false
var car_fuel := 1.0
var car_pos := Vector3(6.50, 0.34, 1.35)
var drive_panel: Panel
var lbl_speed: Label
var fuel_bar: Control
var start_root: Control
var crashed_last_time := false
var crash_layer: CanvasLayer
var gfx_buttons := {}
var btn_gfx: Button
var targets := []
var near_target: Dictionary = {}
var fps_panel: PanelContainer
var fps_label: Label
var perf_file: FileAccess
var perf_acc := 0.0
var perf_frames := 0
var perf_ms := 0.0
var perf_dc := 0
var perf_prim := 0
var perf_worst_ms := 0.0

var map_view := false
var map_cam: Camera3D = null
var ceil_mi: MeshInstance3D = null
var joy_touch := -1
var joy_origin := Vector2.ZERO
var look_touch := -1
var look_last := Vector2.ZERO
var joy_area: Control

var autopilot := false
var ap_t := 0.0
var ap_i := 0
var ap_yaw_target := 0.0
var ap_walk_to = null
var ap_stop := 0.75
var ap_pitch_target := -0.04
var ap_steps := []

func _ready() -> void:
	Engine.max_fps = 60   # سقف ٦٠ عشان ما يحرقش بطارية على شاشات ٩٠/١٢٠
	_log("BOOT ver=%s win=%s vp=%s screen=%s scale=%.2f dpi=%.1f renderer=%s" % [
		APP_VER, DisplayServer.window_get_size(), get_viewport().get_visible_rect().size,
		DisplayServer.screen_get_size(), DisplayServer.screen_get_scale(),
		DisplayServer.screen_get_dpi(), ProjectSettings.get_setting("rendering/renderer/rendering_method", "?")])
	crashed_last_time = CrashLog.start_session()
	CrashLog.note("boot", CrashLog.device_line())
	_wd("ready:start")
	get_viewport().size_changed.connect(_on_viewport_resized)
	_fill_company_sites()
	if "--autopilot" in OS.get_cmdline_user_args():
		autopilot = true
	_load_fonts()
	_load()
	_init_id()
	_build_sky()
	_build_home()
	_build_player()
	_build_hud()
	sfx = load("res://scripts/sfx.gd").new()
	sfx.name = "Sfx"
	add_child(sfx)
	sfx.setup()
	_build_start()
	_apply_graphics_quality()
	_wd("ready:done")
	if autopilot or "--no-splash" in OS.get_cmdline_user_args():
		_dismiss_start(true)
	_setup_targets()
	if autopilot:
		_setup_autopilot()

# ============ لوج على الجهاز + watchdog ============
# كل خطوة مهمة بتتكتب في user://perf.log أول ما تحصل. لو اللعبة علّقت،
# آخر سطر في اللوج بيقول آخر خطوة وصلها الكود بالظبط.
# مصدر واحد للنسخة: application/config/version في project.godot
# (نفس اللي بيستخدمه الـexport في versionName) — ممنوع نسختين يتفرقوا
var APP_VER: String = str(ProjectSettings.get_setting("application/config/version", "0.0"))

func _log(msg: String) -> void:
	var line := "%s | %s" % [Time.get_datetime_string_from_system(false, true), msg]
	print("[log] ", line)
	var f := FileAccess.open("user://perf.log", FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open("user://perf.log", FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(line)
	f.flush()
	f.close()
	CrashLog.note("app", msg)

# ===== تدقيق تقاطع الـAABB (يتنادى بعد كل بناء لما AUDIT=1) =====
# فحص نقطة البداية بعد ما اللاعب يتحط: لازم مفيش مجسم بيلامس كبسولته
func _spawn_check(tag: String) -> void:
	if world == null or player == null:
		return
	var pp: Vector3 = player.global_position
	# من فوق الأرض بشبر (الأرض مش عقبة) لغاية فوق الراس
	var body := AABB(pp + Vector3(-0.32, -0.76, -0.32), Vector3(0.64, 1.56, 0.64))
	var blocked := 0
	var stack: Array = [world]
	while stack.size() > 0:
		var n = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
			if c is MeshInstance3D and c.mesh != null:
				var ab: AABB = c.global_transform * c.mesh.get_aabb()
				# قشرة الأوضة/المبنى اللي بتحوط اللاعب مش عقبة، ولا المساحات المدمجة الضخمة
				if ab.encloses(body):
					continue
				if ab.size.x * ab.size.y * ab.size.z > 400.0:
					continue
				if not ab.intersects(body):
					continue
				var iv: AABB = ab.intersection(body)
				if iv.size.x * iv.size.y * iv.size.z > 0.02:
					blocked += 1
					if blocked <= 5:
						_log("SPAWN HIT %s [%.2f,%.2f,%.2f|%.2f,%.2f,%.2f]" % [tag, ab.position.x, ab.position.y, ab.position.z, ab.size.x, ab.size.y, ab.size.z])
	_log("SPAWN %s pos=(%.2f,%.2f,%.2f) blocked=%d" % [tag, pp.x, pp.y, pp.z, blocked])

func _audit_overlaps(tag: String) -> void:
	if world == null:
		return
	var items: Array = []
	var stack: Array = [world]
	while stack.size() > 0:
		var n = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
			if c is MeshInstance3D and c.mesh != null:
				var ab: AABB = c.global_transform * c.mesh.get_aabb()
				if ab.size.x > 0.001 and ab.size.y > 0.001 and ab.size.z > 0.001:
					# الأوضة بس: من غير منظر الشارع اللي تحت الشباك
					if tag == "home" and (ab.get_center().y < -0.1 or absf(ab.get_center().x) > 4.0 or absf(ab.get_center().z) > 3.6):
						continue
					items.append(ab)
	var hits := 0
	var furn_hits := 0
	var n_items := items.size()
	for i in n_items:
		var a: AABB = items[i]
		for j in range(i + 1, n_items):
			var b: AABB = items[j]
			if not a.intersects(b):
				continue
			var inter: AABB = a.intersection(b)
			var v: float = inter.size.x * inter.size.y * inter.size.z
			if v < 0.012:
				continue
			# الأرضيات والحيطان الضخمة مش تقاطع، ده طبيعي
			if a.size.x * a.size.z > 45.0 or b.size.x * b.size.z > 45.0:
				continue
			# المساحات المدمجة (بلاكات الأسفلت/المباني المدمجة) مش قطع أثاث
			var va0: float = a.size.x * a.size.y * a.size.z
			var vb0: float = b.size.x * b.size.y * b.size.z
			if va0 > 400.0 or vb0 > 400.0:
				continue
			# احتواء: الجسم جوه صندوق أوسع منه (قشرة الأوضة) مش تقاطع
			var va: float = a.size.x * a.size.y * a.size.z
			var vb: float = b.size.x * b.size.y * b.size.z
			if v > 0.85 * minf(va, vb):
				continue
			# تلامس نايم: تقاطع رفيع في Y (حاجة قاعدة على التانية) مش تداخل
			if inter.size.y < 0.06:
				continue
			hits += 1
			# فلتر الأثاث: القطعتين صغيرتين (أقل من ٨ م³) — ده الرقم اللي يهم
			var ca: Vector3 = a.get_center()
			var cb: Vector3 = b.get_center()
			var near_facade := false
			if tag == "street":
				# حليات الشبابيك والأبواب جوه واجهات المباني مش أثاث — الواجهات على z≈-4.4 و z≈9.5
				var fa := absf(ca.z + 4.4) < 0.9 or absf(ca.z - 9.5) < 0.9
				var fb := absf(cb.z + 4.4) < 0.9 or absf(cb.z - 9.5) < 0.9
				near_facade = fa and fb
			# تداخل حقيقي: القطعتين من نفس الحجم تقريبًا (فرق أقل من ١٠×) والتقاطع
			# أكتر من ١٥٪ من الصغيرة. ده بيستثني حليات الشبابيك المدموجة في الحيطة.
			var real := maxf(va0, vb0) <= 10.0 * minf(va0, vb0) and v > 0.15 * minf(va0, vb0)
			if va0 < 8.0 and vb0 < 8.0 and not near_facade and real:
				furn_hits += 1
				if furn_hits <= 25:
					_log("FURNHIT %s v=%.3f A[%.2f,%.2f,%.2f|%.2f,%.2f,%.2f] B[%.2f,%.2f,%.2f|%.2f,%.2f,%.2f]" % [tag, v,
						a.position.x, a.position.y, a.position.z, a.size.x, a.size.y, a.size.z,
						b.position.x, b.position.y, b.position.z, b.size.x, b.size.y, b.size.z])
			if hits <= 60:
				_log("AABBHIT %s v=%.3f A[%.2f,%.2f,%.2f|%.2f,%.2f,%.2f] B[%.2f,%.2f,%.2f|%.2f,%.2f,%.2f]" % [tag, v,
					a.position.x, a.position.y, a.position.z, a.size.x, a.size.y, a.size.z,
					b.position.x, b.position.y, b.position.z, b.size.x, b.size.y, b.size.z])
	# نقطة البداية: لازم تكون فاضية — مفيش مجسم بيلمس كبسولة اللاعب
	var blocked := 0
	if player != null:
		var pp: Vector3 = player.global_position
		var body := AABB(pp + Vector3(-0.32, -0.55, -0.32), Vector3(0.64, 1.5, 0.64))
		for it in items:
			var ab2: AABB = it
			if ab2.intersects(body):
				var iv: AABB = ab2.intersection(body)
				if iv.size.x * iv.size.y * iv.size.z > 0.02:
					blocked += 1
					if blocked <= 6:
						_log("SPAWN HIT %s [%.2f,%.2f,%.2f|%.2f,%.2f,%.2f]" % [tag, ab2.position.x, ab2.position.y, ab2.position.z, ab2.size.x, ab2.size.y, ab2.size.z])
		_log("SPAWN %s pos=%s blocked=%d" % [tag, pp, blocked])
	_log("AUDIT %s meshes=%d hits=%d furn=%d" % [tag, n_items, hits, furn_hits])

var _wd_last := ""
func _wd(step: String) -> void:
	if step == _wd_last:
		return
	_wd_last = step
	_log("STEP " + step)

# حدود الشاشة الآمنة (نوتش/حافة عرضية على أندرويد) بالوحدات الافتراضية
func _safe_insets() -> Vector4:
	var win := DisplayServer.window_get_size()
	if win.x <= 0 or win.y <= 0:
		return Vector4.ZERO
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return Vector4.ZERO
	var vp := get_viewport().get_visible_rect().size
	var sc := vp.x / float(win.x)
	var l := clampf(float(safe.position.x) * sc, 0.0, vp.x * 0.08)
	var t := clampf(float(safe.position.y) * sc, 0.0, vp.y * 0.08)
	var r := clampf(float(win.x - (safe.position.x + safe.size.x)) * sc, 0.0, vp.x * 0.08)
	var b := clampf(float(win.y - (safe.position.y + safe.size.y)) * sc, 0.0, vp.y * 0.08)
	return Vector4(l, t, r, b)

func _apply_safe_area() -> void:
	if hud_root == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var i := _safe_insets()
	# هامش أدنى ثابت: ٢٫٥٪ من عرض الشاشة (مش أقل من ٢٤ وحدة) + الـsafe inset
	var min_pad: float = maxf(24.0, 0.025 * vp.x)
	var extra: float = maxf(0.0, min_pad - 24.0)
	# SAFE_R/SAFE_L للتجربة: محاكاة inset من الجهاز بالبكسل الحقيقي
	var win := DisplayServer.window_get_size()
	var sc: float = vp.x / float(win.x) if win.x > 0 else 1.0
	var fake_r: float = float(OS.get_environment("SAFE_R")) * sc
	var fake_l: float = float(OS.get_environment("SAFE_L")) * sc
	var fake_b: float = float(OS.get_environment("SAFE_B")) * sc
	hud_root.offset_left = i.x + extra + fake_l
	hud_root.offset_top = i.y + extra
	hud_root.offset_right = -(i.z + extra + fake_r)
	hud_root.offset_bottom = -(i.w + extra + fake_b)
	_log("SAFE pad=%.1f inset(l=%.1f t=%.1f r=%.1f b=%.1f) fake(l=%.1f r=%.1f b=%.1f) vp=%.0fx%.0f" % [
		extra, i.x, i.y, i.z, i.w, fake_l, fake_r, fake_b, vp.x, vp.y])

func _on_viewport_resized() -> void:
	var vp := get_viewport().get_visible_rect().size
	_log("RESIZE win=%s vp=%s" % [DisplayServer.window_get_size(), vp])
	# أندرويد بيدّي المقاس الصح بعد الدوران، وممكن Godot يحسب الـstretch على مقاس قبل الدوران.
	# بنعيد ضبط الـcontent scale كل مرة عشان الإرساء يتحسب على المقاس الحقيقي.
	var w := get_window()
	if w != null:
		w.content_scale_size = Vector2i(1280, 720)
		w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	_layout_spec_cards()
	_apply_safe_area()

func _load_fonts() -> void:
	font_r = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	font_b = load("res://assets/fonts/NotoSansArabic-Bold.ttf")
	font_m = load("res://assets/fonts/NotoSansArabic-Medium.ttf")
	# لو الخطوط مش موجودة: خط Godot الافتراضي بدل null (add_theme_font_override بيرفض null)
	var fb: Font = ThemeDB.fallback_font
	if font_r == null: font_r = fb
	if font_b == null: font_b = fb
	if font_m == null: font_m = fb

func ar_num(s: String) -> String:
	var out := ""
	for i in s.length():
		var ch := s[i]
		match ch:
			"0": out += "٠"
			"1": out += "١"
			"2": out += "٢"
			"3": out += "٣"
			"4": out += "٤"
			"5": out += "٥"
			"6": out += "٦"
			"7": out += "٧"
			"8": out += "٨"
			"9": out += "٩"
			_: out += ch
	return out

var _tex_cache := {}

func _grain(freq := 0.45, lo := 0.88) -> NoiseTexture2D:
	var key := "%s_%s" % [freq, lo]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.noise = n
	var g := Gradient.new()
	g.set_color(0, Color(lo, lo, lo))
	g.set_color(1, Color(1, 1, 1))
	t.color_ramp = g
	_tex_cache[key] = t
	return t

func _mat(c: Color, glow := false, kind := "") -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.78
	m.metallic = 0.0
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.32
		m.roughness = 0.42
		return m
	match kind:
		"metal":
			m.metallic = 0.9
			m.roughness = 0.26
			m.metallic_specular = 0.65
			return m
		"chrome":
			m.metallic = 1.0
			m.roughness = 0.12
			m.metallic_specular = 0.8
			return m
		"glass":
			m.roughness = 0.05
			m.metallic = 0.25
			m.metallic_specular = 0.95
			return m
		"plastic":
			m.roughness = 0.34
			m.metallic_specular = 0.55
			return m
		"ceramic":
			m.roughness = 0.16
			m.metallic_specular = 0.7
			return m
		"fabric":
			m.roughness = 0.96
			m.metallic_specular = 0.1
			return m
	# خشب: تعريق طولي + لمعة خفيفة
	var warm := c.r - c.b
	if c.r > 0.28 and warm > 0.12:
		m.albedo_texture = _grain(0.9, 0.72)
		m.uv1_scale = Vector3(14, 2.5, 14)
		m.roughness = 0.46
		m.metallic_specular = 0.5
	else:
		m.albedo_texture = _grain(0.35, 0.9)
		m.uv1_scale = Vector3(6, 6, 6)
		m.roughness = 0.8
	return m

# ===== الظل المرسوم (blob shadow) =====
# مستطيل أفقي تحت اللاعب/العربية بتدرّج دائري شفاف — بديل رخيص لخريطة الظل
var _blob_tex: Texture2D

func _blob_texture() -> Texture2D:
	if _blob_tex != null:
		return _blob_tex
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.52))
	g.set_color(1, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_blob_tex = gt
	return _blob_tex

func _add_blob(parent: Node3D, radius := 0.5, y := 0.03) -> MeshInstance3D:
	# ظل مخبوز على شكل مروحة بألوان فيرتكس (التكستشر المتدرّج بيطلع شفاف تمامًا في الريندرر ده)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 18
	for i in seg:
		var t0 := TAU * float(i) / float(seg)
		var t1 := TAU * float(i + 1) / float(seg)
		st.set_normal(Vector3.UP)
		st.set_color(Color(0, 0, 0, 0.30))
		st.add_vertex(Vector3.ZERO)
		st.set_normal(Vector3.UP)
		st.set_color(Color(0, 0, 0, 0.0))
		st.add_vertex(Vector3(cos(t0) * radius, 0, sin(t0) * radius))
		st.set_normal(Vector3.UP)
		st.set_color(Color(0, 0, 0, 0.0))
		st.add_vertex(Vector3(cos(t1) * radius, 0, sin(t1) * radius))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	mi.material_override = mat
	mi.position = Vector3(0, y, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "blob_shadow"
	parent.add_child(mi)
	return mi

func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, collide := true, glow := false, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(color, glow)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		sb.position = pos
		sb.rotation = rot
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		parent.add_child(sb)
	return mi


# كرة موبايل: ١٢×٦ بدل ٦٤×٣٢ (٤٠٩٦ تريانجل → ١٤٤). الكرة الافتراضية كانت أكبر مصدر تريانجلز.
func _sm() -> SphereMesh:
	var s := SphereMesh.new()
	s.radial_segments = 12
	s.rings = 6
	return s

func cyl(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	mi.mesh = cm
	mi.material_override = _mat(color, glow)
	mi.position = pos
	parent.add_child(mi)
	return mi


# ============ تكستشرات مولّدة ============
var _mtex := {}

func _img(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGB8)

func _wood_tex(base: Color, dark: float) -> ImageTexture:
	var key := "wood%s%s" % [base.to_html(), dark]
	if _mtex.has(key):
		return _mtex[key]
	var w := 256
	var h := 256
	var img := _img(w, h)
	var plank_h := 26
	for y in h:
		var row := int(y / plank_h)
		var tone := 1.0 + (float((row * 37) % 11) / 11.0 - 0.5) * dark
		for x in w:
			var n := sin(float(x) * 0.7 + float(row) * 3.1) * 0.5 + sin(float(x) * 0.13 + float(row)) * 0.5
			var streak := 1.0 + n * 0.05 * dark
			var edge := 1.0
			if y % plank_h == 0:
				edge = 0.9
			var c := Color(base.r * tone * streak * edge, base.g * tone * streak * edge, base.b * tone * streak * edge)
			img.set_pixel(x, y, c)
	# فواصل الألواح الرأسية
	for row in range(0, h / plank_h):
		var off := int((row * 73) % w)
		for y in range(row * plank_h, (row + 1) * plank_h):
			img.set_pixel(off, y, base.darkened(0.18))
	var t := ImageTexture.create_from_image(img)
	_mtex[key] = t
	return t

func _fabric_tex(base: Color) -> ImageTexture:
	var key := "fab%s" % base.to_html()
	if _mtex.has(key):
		return _mtex[key]
	var w := 128
	var img := _img(w, w)
	for y in w:
		for x in w:
			var weave := 1.0 + (0.06 if (x + y) % 4 == 0 else 0.0) + (0.04 if x % 4 == 0 else 0.0)
			var n := 1.0 + (float((x * 7 + y * 13) % 9) / 9.0 - 0.5) * 0.07
			var c := Color(base.r * weave * n, base.g * weave * n, base.b * weave * n)
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_mtex[key] = t
	return t

func _tile_tex(base: Color, grout: Color) -> ImageTexture:
	var key := "tile%s" % base.to_html()
	if _mtex.has(key):
		return _mtex[key]
	var w := 128
	var img := _img(w, w)
	for y in w:
		for x in w:
			var c := base
			if x % 32 < 2 or y % 32 < 2:
				c = grout
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_mtex[key] = t
	return t

# منظر برا الشباك: سما بتدرج + شمس + سيلويت عمارات — بدل السواد
func _window_view_tex() -> ImageTexture:
	if _mtex.has("winview"):
		return _mtex["winview"]
	var w := 256
	var h := 256
	var img := _img(w, h)
	for y in h:
		var t := float(y) / float(h - 1)
		var c := Color("#9fd0ef").lerp(Color("#f7e3bd"), t * t)
		for x in w:
			img.set_pixel(x, y, c)
	# شمس
	for y in h:
		for x in w:
			var dx := float(x) - 196.0
			var dy := float(y) - 66.0
			var d := sqrt(dx * dx + dy * dy)
			if d < 34.0:
				var g: float = clampf(1.0 - d / 34.0, 0.0, 1.0)
				var base := img.get_pixel(x, y)
				img.set_pixel(x, y, base.lerp(Color(1.0, 0.96, 0.82), g * 0.9))
	# سيلويت عمارات
	var rng := RandomNumberGenerator.new()
	rng.seed = 4411
	var x2 := 0
	while x2 < w:
		var bw: int = rng.randi_range(18, 34)
		var bh: int = rng.randi_range(40, 96)
		var top := h - bh
		var tone := Color("#7d93a8").lerp(Color("#5d7286"), rng.randf())
		for yy in range(top, h):
			for xx in range(x2, mini(x2 + bw, w)):
				img.set_pixel(xx, yy, tone)
		# شبابيك مضيئة
		for wy in range(top + 6, h - 6, 9):
			for wx in range(x2 + 4, mini(x2 + bw - 3, w), 8):
				if rng.randf() > 0.45:
					img.set_pixel(wx, wy, Color("#ffe9b0"))
		x2 += bw + rng.randi_range(2, 6)
	_mtex["winview"] = ImageTexture.create_from_image(img)
	return _mtex["winview"]

# لوحة فنية متولّدة للحيطة (مش مستطيل مسطح)
func _art_tex() -> ImageTexture:
	if _mtex.has("art1"):
		return _mtex["art1"]
	var w := 192
	var h := 128
	var img := _img(w, h)
	for y in h:
		var t := float(y) / float(h - 1)
		var c := Color("#3a5f8a").lerp(Color("#e8b878"), t)
		for x in w:
			img.set_pixel(x, y, c)
	# شمس
	for y in h:
		for x in w:
			var dx := float(x) - 138.0
			var dy := float(y) - 44.0
			if sqrt(dx * dx + dy * dy) < 18.0:
				img.set_pixel(x, y, Color("#ffe9a8"))
	# تلال
	for x in w:
		var hill := int(92.0 + sin(float(x) * 0.035) * 12.0)
		for y in range(hill, h):
			img.set_pixel(x, y, Color("#2f4a3a"))
		var hill2 := int(106.0 + sin(float(x) * 0.022 + 1.7) * 9.0)
		for y in range(hill2, h):
			img.set_pixel(x, y, Color("#1f3328"))
	_mtex["art1"] = ImageTexture.create_from_image(img)
	return _mtex["art1"]

func _texmat(tex: Texture2D, c: Color, scale := 1.0, rough := 0.75, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = tex
	m.uv1_scale = Vector3(scale, scale, scale)
	m.roughness = rough
	m.metallic = metal
	if metal > 0.0:
		m.metallic_specular = 0.7
	return m

func boxm(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, collide := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		sb.position = pos
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		parent.add_child(sb)
	return mi


# ============ إضاءة مخبوزة (تدرّجات مرسومة، بدون حساب على الجهاز) ============
func _radial_tex(inner: Color, outer: Color) -> ImageTexture:
	var key := "rad%s%s" % [inner.to_html(), outer.to_html()]
	if _mtex.has(key):
		return _mtex[key]
	var n := 64
	var img := _img(n, n)
	for y in n:
		for x in n:
			var d := Vector2(x - n / 2.0, y - n / 2.0).length() / (n / 2.0)
			var t: float = clamp(d, 0.0, 1.0)
			t = t * t
			img.set_pixel(x, y, inner.lerp(outer, t))
	var tx := ImageTexture.create_from_image(img)
	_mtex[key] = tx
	return tx

func _striped_tex(inner: Color, outer: Color, stripes: int) -> ImageTexture:
	var key := "stripe%s%d" % [inner.to_html(), stripes]
	if _mtex.has(key):
		return _mtex[key]
	var n := 96
	var img := _img(n, n)
	for y in n:
		for x in n:
			var d := Vector2(x - n / 2.0, y - n / 2.0).length() / (n / 2.0)
			var t: float = clamp(d, 0.0, 1.0)
			var c := inner.lerp(outer, t * t)
			var band := int(float(x) / n * stripes)
			if x % int(n / stripes) < 3:
				c = c.lerp(outer, 0.65)
			img.set_pixel(x, y, c)
	var tx := ImageTexture.create_from_image(img)
	_mtex[key] = tx
	return tx

func _bake(p: Vector3, size: Vector2, tex: Texture2D, alpha: float, face := "up", tint := Color(1, 1, 1)) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = Color(tint.r, tint.g, tint.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mi.material_override = m
	mi.position = p
	match face:
		"up":
			mi.rotation_degrees = Vector3(-90, 0, 0)
		"left":
			mi.rotation_degrees = Vector3(0, 90, 0)
		"right":
			mi.rotation_degrees = Vector3(0, -90, 0)
		"front":
			mi.rotation_degrees = Vector3(0, 0, 0)
	world.add_child(mi)

func _build_sky() -> void:
	var env := Environment.new()
	# سما حقيقية بتدرّج، والضوء المحيط جاي منها
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#4d82b8")
	sky_mat.sky_horizon_color = Color("#cfe0ea")
	sky_mat.sky_curve = 0.12
	sky_mat.sky_energy_multiplier = 1.0
	sky_mat.ground_bottom_color = Color("#b0a695")
	sky_mat.ground_horizon_color = Color("#d6ccbc")
	sky_mat.sun_angle_max = 5.0
	sky_mat.sun_curve = 0.06
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	# السما بتتحدّث بالتدريج مش كل فريم: نفس الشكل بتكلفة أقل
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# الضوء المحيط لونه ثابت (مش معتمد على السما): لو توليد السما فشل على تليفون،
	# الشارع كان بيبقى أسود. اللون بيتغيّر مع الوقت في _apply_time_of_day.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dfe7ef")
	env.ambient_light_sky_contribution = 0.0
	env.ambient_light_energy = 0.62
	# ضباب بلون الأرضية عشان الأفق ميبقاش خط فاصل
	env.fog_enabled = true
	env.fog_light_color = Color("#b6a996")
	env.fog_density = 0.0082
	env.fog_sky_affect = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 1.0
	env.tonemap_exposure = 0.74
	# SSAO مش شغال في رندر Compatibility (اتجرب: مفيش تعتيم بيطلع، تكلفة بس)
	env.ssao_enabled = false
	# بلوم خفيف جدًا
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_strength = 0.9
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.05
	# تصحيح ألوان بسيط
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.02
	env.adjustment_brightness = 1.0
	env_ref = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.position = Vector3(9, 6.5, 0)
	sun.rotation_degrees = Vector3(-42, 70, 0)
	sun.light_color = Color("#fff2e2")
	sun.light_energy = 1.15
	sun.light_angular_distance = 0.5
	# الظل الحقيقي مقفول على الموبايل: أغلى pass في الرندر.
	# بداله ظل مرسوم (blob) تحت اللاعب والعربيات — شوف _add_blob()
	sun.shadow_enabled = false
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.6
	sun.shadow_opacity = 0.9
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 28.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.2
	sun.directional_shadow_split_3 = 0.5
	add_child(sun)
	daylight = sun
	daylight.visible = location != "home"
	_apply_time_of_day(true)

func _apply_time_of_day(force := false) -> void:
	if daylight == null or sky_mat == null:
		return
	var slot := int(clock_min / 5.0)
	if not force and slot == _sun_slot:
		return
	_sun_slot = slot
	var h := clock_min / 60.0
	# ٦ص الشمس بتطلع، ١٢ضهر، ٦م بتغرب
	var t: float = clamp((h - 6.0) / 12.0, 0.0, 1.0)
	var elev: float = lerp(3.0, 78.0, sin(t * PI))
	var azim: float = lerp(78.0, 282.0, t)
	daylight.rotation_degrees = Vector3(-elev, azim, 0)
	var e01: float = clamp(elev / 55.0, 0.0, 1.0)
	var warm := Color("#ffb06a")
	var noon := Color("#fff9f0")
	var dusk := Color("#ff9050")
	if h < 6.0 or h > 19.5:
		# ليل: قمر بارد وخفيف
		daylight.light_color = Color("#9fb6d8")
		daylight.light_energy = 0.18
		env_ref.ambient_light_color = Color("#2e3a4e")
		env_ref.ambient_light_energy = 0.30
		sky_mat.sky_top_color = Color("#111c2e")
		sky_mat.sky_horizon_color = Color("#2b3a4d")
		sky_mat.ground_horizon_color = Color("#3a4149")
		sky_mat.ground_bottom_color = Color("#20262d")
		sky_mat.sky_energy_multiplier = 0.35
		env_ref.fog_light_color = Color("#2a2f38")
	else:
		var base_c := warm.lerp(noon, e01)
		if t > 0.78:
			base_c = base_c.lerp(dusk, (t - 0.78) / 0.22)
		daylight.light_color = base_c
		daylight.light_energy = lerp(0.7, 1.3, e01) * (1.25 if location == "street" else 1.0)
		env_ref.ambient_light_color = Color("#cfd9e4").lerp(Color("#eef3f8"), e01)
		env_ref.ambient_light_energy = (0.72 if location == "street" else 0.30)
		var top := Color("#3f74ac").lerp(Color("#5d8fc4"), e01)
		var hor := Color("#e9c8a4").lerp(Color("#d3e2ec"), e01)
		if t > 0.8:
			top = top.lerp(Color("#7a6f9e"), (t - 0.8) / 0.2)
			hor = hor.lerp(Color("#f0a86a"), (t - 0.8) / 0.2)
		sky_mat.sky_top_color = top
		sky_mat.sky_horizon_color = hor
		sky_mat.ground_horizon_color = hor.lerp(Color("#9aa0a5"), 0.5)
		sky_mat.ground_bottom_color = Color("#b0a695")
		sky_mat.sky_energy_multiplier = 1.0
		env_ref.fog_light_color = hor.lerp(Color("#b6a996"), 0.65)

const SPECS := [
	{"id": "data", "name": "تحليل البيانات", "sal": 9000, "tools": "Excel · Jupyter", "tasks": "تقارير وتنظيف داتا", "col": "#4f8fe8"},
	{"id": "front", "name": "ويب — واجهات", "sal": 8000, "tools": "VS Code · متصفح", "tasks": "صفحات وتصميم", "col": "#4fc47a"},
	{"id": "back", "name": "ويب — خلفية", "sal": 10000, "tools": "terminal · VS Code", "tasks": "APIs وقواعد بيانات", "col": "#3fa9a0"},
	{"id": "mobile", "name": "تطبيقات موبايل", "sal": 11000, "tools": "Android Studio", "tasks": "شاشات وبناء APK", "col": "#e8ac5c"},
	{"id": "ai", "name": "الذكاء الاصطناعي", "sal": 14000, "tools": "Python · نوتبوك", "tasks": "تدريب موديلات", "col": "#b06fe0"},
	{"id": "sec", "name": "الأمن السيبراني", "sal": 12000, "tools": "terminal", "tasks": "فحص وتأمين", "col": "#e26060"},
	{"id": "games", "name": "تطوير الألعاب", "sal": 9500, "tools": "Godot", "tasks": "ميكانيكس وبناء", "col": "#ffc940"},
	{"id": "ux", "name": "تصميم UI/UX", "sal": 8500, "tools": "Figma", "tasks": "واجهات وتجربة", "col": "#e88fb0"},
	{"id": "auto", "name": "الأتمتة", "sal": 6500, "tools": "سكربتات", "tasks": "بوتات وسكربتات", "col": "#9aa8b8"},
	{"id": "db", "name": "قواعد البيانات", "sal": 11500, "tools": "SQL", "tasks": "جداول وأداء", "col": "#6f9fd8"},
]

var spec_grid: Control
var id_stage: Control
var spec_cards: Array = []
var spec_head: Array = []
var spec_foot: Label
var fade_lbl: Label
var fade_timer: Timer
var hud_root: Control
var fade_stuck_t := 0.0
var perf_big: PanelContainer = null
var perf_big_lbl: Label = null
var _fade_tw: Tween = null

func _build_start() -> void:
	start_layer = CanvasLayer.new()
	start_layer.layer = 5
	add_child(start_layer)
	start_root = Control.new()
	start_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	start_layer.add_child(start_root)

	var bg := ColorRect.new()
	bg.color = Color("#12203a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_root.add_child(bg)

	var band := ColorRect.new()
	band.color = Color("#1b2a4a")
	band.anchor_right = 1.0
	band.offset_bottom = 120
	start_root.add_child(band)

	var logo := TextureRect.new()
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture = load("res://assets/ui/app_icon_192.png")
	logo.position = Vector2(34, 8)
	logo.size = Vector2(96, 96)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_root.add_child(logo)
	var vw0: float = get_viewport().get_visible_rect().size.x
	var t1 := _label(start_root, "Simulator : Programming Life", font_b, 36, Color("#ffc940"), Vector2(0, 6), Vector2(vw0, 44), true, HORIZONTAL_ALIGNMENT_CENTER)
	var t1b := _label(start_root, "حياة مبرمج", font_b, 20, Color("#e8eef8"), Vector2(0, 50), Vector2(vw0, 26), true, HORIZONTAL_ALIGNMENT_CENTER)
	var t1c := _label(start_root, "اختار تخصصك — ده اللي هيحدد شغلك وشركاتك", font_r, 16, Color("#9fb3c8"), Vector2(0, 84), Vector2(vw0, 26), true, HORIZONTAL_ALIGNMENT_CENTER)
	spec_head = [t1, t1b, t1c]

	spec_grid = Control.new()
	spec_grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spec_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_root.add_child(spec_grid)

	var cw := 236.0
	var ch := 208.0
	for i in SPECS.size():
		var sp: Dictionary = SPECS[i]
		var card := Button.new()
		var cn := _panel_style(Color("#1d3050"), 18, Color(1, 1, 1, 0.20))
		cn.shadow_color = Color(0, 0, 0, 0.45)
		cn.shadow_size = 10
		cn.shadow_offset = Vector2(0, 4)
		var chv := _panel_style(Color("#26406b"), 18, Color("#ffc940"))
		chv.shadow_color = Color(0, 0, 0, 0.5)
		chv.shadow_size = 14
		chv.shadow_offset = Vector2(0, 4)
		var cpr := _panel_style(Color("#1a2b47"), 18, Color("#ffc940"))
		card.add_theme_stylebox_override("normal", cn)
		card.add_theme_stylebox_override("hover", chv)
		card.add_theme_stylebox_override("pressed", cpr)
		card.size = Vector2(cw, ch)
		spec_cards.append(card)
		var cgrad := TextureRect.new()
		cgrad.texture = _rounded_grad_tex(int(cw) - 4, int(ch) - 4, 16, Color("#24406b"), Color("#101b2e"))
		cgrad.position = Vector2(2, 2)
		cgrad.size = Vector2(cw - 4, ch - 4)
		cgrad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cgrad.stretch_mode = TextureRect.STRETCH_SCALE
		cgrad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(cgrad)
		var accent := Panel.new()
		var acs := _panel_style(Color(String(sp["col"])), 3, Color(0, 0, 0, 0))
		accent.add_theme_stylebox_override("panel", acs)
		accent.position = Vector2(14, 0)
		accent.size = Vector2(cw - 28, 4)
		accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(accent)
		var sid := String(sp["id"])
		card.pressed.connect(func(): _pick_spec(sid))
		spec_grid.add_child(card)

		var dot := Panel.new()
		var ds := _panel_style(Color(String(sp["col"])), 22, Color(1, 1, 1, 0.35))
		dot.add_theme_stylebox_override("panel", ds)
		dot.position = Vector2(cw - 54, 12)
		dot.size = Vector2(42, 42)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(dot)
		_label(dot, ar_num(str(i + 1)), font_b, 20, Color("#12203a"), Vector2(0, 0), Vector2(42, 42), false, HORIZONTAL_ALIGNMENT_CENTER)

		_label(card, String(sp["name"]), font_b, 19, Color("#f6f0e4"), Vector2(8, 60), Vector2(cw - 16, 28), true, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(card, "متوسط السوق: " + ar_num(str(int(sp["sal"]))) + " ج/شهر", font_b, 14, Color("#ffc940"), Vector2(8, 94), Vector2(cw - 16, 22), true, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(card, String(sp["tasks"]), font_r, 14, Color("#c9d4e6"), Vector2(8, 122), Vector2(cw - 16, 22), true, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(card, String(sp["tools"]), font_r, 13, Color("#8fa2bd"), Vector2(8, 148), Vector2(cw - 16, 22), true, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(card, "المهام: " + String(sp["tasks"]), font_r, 1, Color(0, 0, 0, 0), Vector2(0, 0), Vector2(1, 1), true, HORIZONTAL_ALIGNMENT_RIGHT)

	_label(start_root, "v" + APP_VER, font_r, 13, Color("#5b6d85"), Vector2(14, 6), Vector2(90, 20))
	spec_foot = _label(start_root, "الأرقام دي متوسط السوق — راتبك الفعلي بيتحدد في المقابلة على سلم الرواتب (أول وظيفة ١٥٬٠٠٠ صافي). التخصص بيحدد مهامك وشركاتك.", font_r, 15, Color("#8fa2bd"), Vector2(0, 660), Vector2(vw0, 24), true, HORIZONTAL_ALIGNMENT_CENTER)
	if spec_foot != null:
		spec_foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		spec_foot.size = Vector2(spec_foot.size.x, 52)
	_layout_spec_cards()
	_build_crash_ui()

# زرار سجل الأعطال + بانر لو الجلسة اللي فاتت قفلت فجأة
func _build_crash_ui() -> void:
	if start_root == null:
		return
	var b := Button.new()
	b.text = "سجل الأعطال"
	b.add_theme_font_override("font", font_r)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color("#cfe0f5"))
	b.add_theme_stylebox_override("normal", _panel_style(Color("#1a2a44"), 10, Color(1, 1, 1, 0.22)))
	b.add_theme_stylebox_override("hover", _panel_style(Color("#243a5c"), 10, Color("#3f9be0")))
	b.add_theme_stylebox_override("pressed", _panel_style(Color("#132238"), 10, Color("#3f9be0")))
	var vsz := get_viewport().get_visible_rect().size
	b.position = Vector2(14, vsz.y - 52)
	b.size = Vector2(160, 38)
	b.pressed.connect(_open_crash_panel)
	start_root.add_child(b)
	if crashed_last_time:
		var vp := get_viewport().get_visible_rect().size
		var warn := Panel.new()
		warn.add_theme_stylebox_override("panel", _panel_style(Color("#4a1620"), 12, Color("#e0555f")))
		warn.position = Vector2(vp.x * 0.5 - 330.0, vp.y - 104.0)
		warn.size = Vector2(660, 42)
		warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		start_root.add_child(warn)
		_label(warn, "المرة اللي فاتت اللعبة قفلت فجأة — دوس «سجل الأعطال» وابعت اللوج", font_b, 15, Color("#ffd9d9"), Vector2(8, 5), Vector2(644, 32), true, HORIZONTAL_ALIGNMENT_CENTER)

func _open_crash_panel() -> void:
	if crash_layer != null:
		return
	crash_layer = CanvasLayer.new()
	crash_layer.layer = 14
	add_child(crash_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crash_layer.add_child(root)
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, 0.78)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(veil)
	var vp := get_viewport().get_visible_rect().size
	var cw: float = minf(920.0, vp.x - 40.0)
	var ch: float = minf(600.0, vp.y - 60.0)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _panel_style(Color("#101d2e"), 18, Color("#3f9be0")))
	card.position = Vector2((vp.x - cw) * 0.5, (vp.y - ch) * 0.5)
	card.size = Vector2(cw, ch)
	root.add_child(card)
	_label(card, "سجل الأعطال", font_b, 22, Color("#ffc940"), Vector2(16, 12), Vector2(cw - 32, 30), true, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(card, "انسخ الكلام ده وابعته على واتساب — أول سطر فيه نوع الجهاز وإصدار اللعبة", font_r, 14, Color("#9fb3c8"), Vector2(16, 44), Vector2(cw - 32, 24), true, HORIZONTAL_ALIGNMENT_RIGHT)
	var box := Panel.new()
	box.add_theme_stylebox_override("panel", _panel_style(Color("#0a1526"), 12, Color(1, 1, 1, 0.12)))
	box.position = Vector2(16, 74)
	box.size = Vector2(cw - 32, ch - 150)
	card.add_child(box)
	var txt := RichTextLabel.new()
	txt.bbcode_enabled = false
	txt.scroll_active = true
	txt.autowrap_mode = TextServer.AUTOWRAP_OFF
	if font_m:
		txt.add_theme_font_override("normal_font", font_m)
	txt.add_theme_font_size_override("normal_font_size", 13)
	txt.add_theme_color_override("default_color", Color("#cfe0f5"))
	txt.text_direction = Control.TEXT_DIRECTION_LTR
	txt.position = Vector2(10, 8)
	txt.size = Vector2(cw - 52, ch - 166)
	var tail_txt := CrashLog.tail(80)
	txt.text = tail_txt
	box.add_child(txt)
	var copy := Button.new()
	copy.text = "انسخ السجل"
	copy.add_theme_font_override("font", font_b)
	copy.add_theme_font_size_override("font_size", 17)
	copy.add_theme_stylebox_override("normal", _panel_style(Color("#1f9d45"), 10))
	copy.add_theme_stylebox_override("hover", _panel_style(Color("#28b352"), 10))
	copy.position = Vector2(16, ch - 64)
	copy.size = Vector2(240, 46)
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(tail_txt)
		_show_toast("السجل اتنسخ — الصقه في واتساب وابعته.", 4.0))
	card.add_child(copy)
	var clr := Button.new()
	clr.text = "امسح السجل"
	clr.add_theme_font_override("font", font_r)
	clr.add_theme_font_size_override("font_size", 16)
	clr.add_theme_stylebox_override("normal", _panel_style(Color("#2a3d55"), 10, Color(1, 1, 1, 0.18)))
	clr.position = Vector2(268, ch - 64)
	clr.size = Vector2(180, 46)
	clr.pressed.connect(func():
		CrashLog.clear()
		CrashLog.note("app", "السجل اتمسح من عند اللاعب")
		txt.text = CrashLog.tail(80))
	card.add_child(clr)
	var close := Button.new()
	close.text = "إقفال"
	close.add_theme_font_override("font", font_b)
	close.add_theme_font_size_override("font_size", 17)
	close.add_theme_stylebox_override("normal", _panel_style(Color("#1b3350"), 10, Color(1, 1, 1, 0.18)))
	close.position = Vector2(cw - 176, ch - 64)
	close.size = Vector2(160, 46)
	close.pressed.connect(func():
		if crash_layer != null:
			crash_layer.queue_free()
			crash_layer = null)
	card.add_child(close)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		CrashLog.end_session()

# شبكة التخصصات بتتحسب من مقاس الشاشة الحقيقي (مش ١٢٨٠ ثابتة) وبتتوسّط
func _layout_spec_cards() -> void:
	if spec_cards.is_empty():
		return
	var vp := get_viewport().get_visible_rect().size
	var margin := 16.0
	var gap := 12.0
	var vgap := 14.0
	var top := 128.0
	var avail_w := vp.x - margin * 2.0
	var avail_h := vp.y - top - 132.0
	var cols := 5
	if vp.y > vp.x:
		cols = 2
	elif vp.x < 1200.0:
		cols = 3
	var rows := int(ceil(float(spec_cards.size()) / float(cols)))
	# الكروت بتتكبر بنسبة واحدة تملأ الشاشة — على الموبايل الطولي ٢ في السطر
	var k_w := (avail_w - float(cols - 1) * gap) / (float(cols) * 236.0)
	var k_h := (avail_h - float(rows - 1) * vgap) / (float(rows) * 208.0)
	var k := clampf(minf(k_w, k_h), 0.55, 2.3)
	var cw := 236.0 * k
	var ch := 208.0 * k
	var total_w := float(cols) * cw + float(cols - 1) * gap
	var total_h := float(rows) * ch + float(rows - 1) * vgap
	var x0 := (vp.x - total_w) * 0.5
	var y0 := top + (0.0 if vp.y > vp.x else maxf(0.0, (avail_h - total_h) * 0.5))
	for i in spec_cards.size():
		var c := spec_cards[i] as Control
		var col_i := i % cols
		var row_i := i / cols
		c.scale = Vector2(k, k)
		c.position = Vector2(x0 + float(cols - 1 - col_i) * (cw + gap), y0 + float(row_i) * (ch + vgap))
	for l in spec_head:
		var lb := l as Control
		lb.position.x = 0.0
		lb.size.x = vp.x
	if spec_foot != null:
		spec_foot.position = Vector2(0, minf(vp.y - 96.0, y0 + total_h + 12.0))
		spec_foot.size = Vector2(vp.x, 52)
	_log("LAYOUT vp=%s cols=%d rows=%d k=%.2f" % [vp, cols, rows, k])

func _pick_spec(id: String) -> void:
	for sp in SPECS:
		if String(sp["id"]) == id:
			stats["spec"] = id
			stats["spec_name"] = String(sp["name"])
			stats["spec_salary"] = int(sp["sal"])
			break
	_show_id_card()

func _show_id_card() -> void:
	_ensure_start_root()
	if spec_grid != null:
		spec_grid.visible = false
	if id_stage != null:
		id_stage.queue_free()
	id_stage = Control.new()
	id_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_root.add_child(id_stage)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.07, 0.11, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	id_stage.add_child(dim)
	var card := Panel.new()
	var cs2 := _panel_style(Color("#f2ecdd"), 18, Color("#c9b98a"))
	cs2.shadow_color = Color(0, 0, 0, 0.45)
	cs2.shadow_size = 18
	card.add_theme_stylebox_override("panel", cs2)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -290
	card.offset_right = 290
	card.offset_top = -150
	card.offset_bottom = 150
	id_stage.add_child(card)
	_label(card, "جمهورية مصر العربية", font_b, 20, Color("#2b4a63"), Vector2(16, 14), Vector2(548, 26), true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(card, "بطاقة تحقيق شخصية", font_r, 15, Color("#5d6b78"), Vector2(16, 40), Vector2(548, 22), true, HORIZONTAL_ALIGNMENT_CENTER)
	var sep := ColorRect.new()
	sep.color = Color("#c9b98a")
	sep.position = Vector2(20, 68)
	sep.size = Vector2(540, 2)
	card.add_child(sep)
	_label(card, "الاسم: عمر هاني", font_b, 19, Color("#1e2a36"), Vector2(20, 80), Vector2(540, 26), true, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(card, "الرقم القومي: " + ar_num(str(stats.get("id_no", ""))), font_r, 17, Color("#1e2a36"), Vector2(20, 110), Vector2(540, 24), true, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(card, "تاريخ الميلاد: ١٩٨٧/١١/٠٤", font_r, 16, Color("#1e2a36"), Vector2(20, 138), Vector2(540, 24), true, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(card, "تاريخ الانتهاء: بعد " + ar_num(str(_id_days_left())) + " يوم", font_r, 16, Color("#8a3a30"), Vector2(20, 166), Vector2(540, 24), true, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(card, "التخصص: " + String(stats.get("spec_name", "")), font_b, 16, Color("#2b4a63"), Vector2(20, 194), Vector2(540, 24), true, HORIZONTAL_ALIGNMENT_RIGHT)
	var b := Button.new()
	b.text = "خد البطاقة وكمّل"
	b.add_theme_font_override("font", font_b)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color("#12203a"))
	b.add_theme_stylebox_override("normal", _panel_style(Color("#ffc940"), 12))
	b.add_theme_stylebox_override("hover", _panel_style(Color("#ffd76b"), 12))
	b.add_theme_stylebox_override("pressed", _panel_style(Color("#e0ac2c"), 12))
	b.anchor_left = 0.5
	b.anchor_right = 0.5
	b.anchor_top = 0.5
	b.anchor_bottom = 0.5
	b.offset_left = -130
	b.offset_right = 130
	b.offset_top = 172
	b.offset_bottom = 220
	id_stage.add_child(b)
	b.pressed.connect(func(): _dismiss_start())

const COMPANIES := [
	# شركة البداية — تقبل كل التخصصات (سهلة لكل تخصص)
	{"id": "technova", "en": "TechNova", "name": "تك نوفا", "field": "تطوير برمجيات", "sal": 15000, "exp": 0, "hard": "متوسط", "col": "#2f6fe4", "specs": ["data", "front", "back", "mobile", "ai", "sec", "games", "ux", "auto", "db"]},
	# front
	{"id": "frontlab", "en": "FrontLab", "name": "فرونت لاب", "field": "واجهات ويب", "sal": 22000, "exp": 1, "hard": "صعب", "col": "#e88fb0", "specs": ["front"]},
	# back
	{"id": "serverhouse", "en": "ServerHouse", "name": "سيرفر هاوس", "field": "سيرفرات وخدمات", "sal": 15000, "exp": 0, "hard": "سهل", "col": "#3fa9a0", "specs": ["back"]},
	{"id": "nilecloud", "en": "NileCloud", "name": "نايل كلاود", "field": "سحابة وبنية تحتية", "sal": 22000, "exp": 1, "hard": "صعب", "col": "#4f8fe8", "specs": ["back"]},
	# data
	{"id": "baitdata", "en": "BaitElData", "name": "بيت البيانات", "field": "تحليل بيانات", "sal": 15000, "exp": 0, "hard": "سهل", "col": "#65b7b2", "specs": ["data"]},
	{"id": "delta", "en": "DeltaTech", "name": "دلتا تيك", "field": "تحليل بيانات", "sal": 22000, "exp": 1, "hard": "صعب", "col": "#4fc47a", "specs": ["data"]},
	# mobile
	{"id": "mobilemisr", "en": "MobileMisr", "name": "موبايل مصر", "field": "تطبيقات موبايل", "sal": 15000, "exp": 0, "hard": "سهل", "col": "#e8ac5c", "specs": ["mobile"]},
	{"id": "gizapps", "en": "GizaApps", "name": "تطبيقات الجيزة", "field": "تطبيقات موبايل", "sal": 22000, "exp": 1, "hard": "صعب", "col": "#f0938c", "specs": ["mobile"]},
	# ai
	{"id": "zakaa", "en": "ZakaaTech", "name": "ذكاء الشرق", "field": "ذكاء اصطناعي", "sal": 15000, "exp": 0, "hard": "متوسط", "col": "#b06fe0", "specs": ["ai"]},
	{"id": "neuro", "en": "NeuroEast", "name": "نيورو الشرق", "field": "ذكاء اصطناعي", "sal": 22000, "exp": 1, "hard": "صعب", "col": "#7d5bd0", "specs": ["ai"]},
	# sec
	{"id": "hisn", "en": "HisnNet", "name": "حصن نت", "field": "أمن سيبراني", "sal": 15000, "exp": 0, "hard": "متوسط", "col": "#8b8f93", "specs": ["sec"]},
	{"id": "smart", "en": "SmartSystems", "name": "سمارت سيستمز", "field": "أمن سيبراني", "sal": 22000, "exp": 1, "hard": "صعب", "col": "#e26060", "specs": ["sec"]},
	# games
	{"id": "studio9", "en": "Studio9", "name": "استوديو ٩", "field": "ألعاب", "sal": 15000, "exp": 0, "hard": "متوسط", "col": "#ffc940", "specs": ["games"]},
	{"id": "pixel", "en": "PixelMedia", "name": "بيكسل ميديا", "field": "ألعاب", "sal": 22000, "exp": 1, "hard": "صعب", "col": "#e08a3c", "specs": ["games"]},
	# ux
	{"id": "uxstudio", "en": "UXStudio", "name": "يو إكس ستوديو", "field": "تصميم واجهات", "sal": 15000, "exp": 0, "hard": "سهل", "col": "#e88fb0", "specs": ["ux"]},
	{"id": "designhouse", "en": "DesignHouse", "name": "ديزاين هاوس", "field": "تصميم واجهات", "sal": 22000, "exp": 1, "hard": "صعب", "col": "#c96fa0", "specs": ["ux"]},
	# auto
	{"id": "autotek", "en": "AutoTek", "name": "أوتو تك", "field": "أتمتة وسكربتات", "sal": 15000, "exp": 0, "hard": "سهل", "col": "#6fb3ad", "specs": ["auto"]},
	{"id": "scripts", "en": "ScriptsMisr", "name": "سكربتس مصر", "field": "أتمتة وسكربتات", "sal": 22000, "exp": 1, "hard": "متوسط", "col": "#3fa9a0", "specs": ["auto"]},
	# db
	{"id": "dpro", "en": "DatabasePro", "name": "داتابيز برو", "field": "قواعد بيانات", "sal": 15000, "exp": 0, "hard": "سهل", "col": "#4f8fe8", "specs": ["db"]},
	{"id": "oracle_e", "en": "OracleEast", "name": "أوراكل الشرق", "field": "قواعد بيانات", "sal": 22000, "exp": 1, "hard": "صعب", "col": "#2f6fe4", "specs": ["db"]},
]

# مكان كل شركة: نقطة الأرض عند بابها + اتجاه الواجهة (0 = الواجهة على +z، زي الضلع الشمالي للشارع)
const COMPANY_PLACES := {
	"technova": {"pos": Vector3(48.0, 1.1, -3.90), "yaw": 0.0},
	"frontlab": {"pos": Vector3(60.0, 1.1, -3.90), "yaw": 0.0},
	"serverhouse": {"pos": Vector3(72.0, 1.1, -3.90), "yaw": 0.0},
	"nilecloud": {"pos": Vector3(84.0, 1.1, -3.90), "yaw": 0.0},
	"baitdata": {"pos": Vector3(96.0, 1.1, -3.90), "yaw": 0.0},
	"delta": {"pos": Vector3(108.0, 1.1, -3.90), "yaw": 0.0},
	"mobilemisr": {"pos": Vector3(120.0, 1.1, -3.90), "yaw": 0.0},
	"gizapps": {"pos": Vector3(138.7, 1.1, -18.0), "yaw": -1.5707963},
	"zakaa": {"pos": Vector3(125.3, 1.1, -18.0), "yaw": 1.5707963},
	"neuro": {"pos": Vector3(138.7, 1.1, -34.0), "yaw": -1.5707963},
	"hisn": {"pos": Vector3(48.0, 1.1, 10.60), "yaw": 3.14159265},
	"smart": {"pos": Vector3(60.0, 1.1, 10.60), "yaw": 3.14159265},
	"studio9": {"pos": Vector3(72.0, 1.1, 10.60), "yaw": 3.14159265},
	"pixel": {"pos": Vector3(84.0, 1.1, 10.60), "yaw": 3.14159265},
	"uxstudio": {"pos": Vector3(96.0, 1.1, 10.60), "yaw": 3.14159265},
	"designhouse": {"pos": Vector3(108.0, 1.1, 10.60), "yaw": 3.14159265},
	"autotek": {"pos": Vector3(120.0, 1.1, 10.60), "yaw": 3.14159265},
	"scripts": {"pos": Vector3(166.7, 1.1, -18.0), "yaw": -1.5707963},
	"dpro": {"pos": Vector3(153.3, 1.1, -18.0), "yaw": 1.5707963},
	"oracle_e": {"pos": Vector3(166.7, 1.1, -34.0), "yaw": -1.5707963},
}

# محطات الأتوبيس — كلها على الرصيف وموصولة مشي
const BUS_STOPS := [
	{"id": "bus_home", "name": "محطة البيت", "pos": Vector3(6.0, 1.1, -3.45)},
	{"id": "bus_start", "name": "محطة حي البداية", "pos": Vector3(80.0, 1.1, -3.45)},
	{"id": "bus_maadi", "name": "محطة المعادي الجديدة", "pos": Vector3(132.0, 1.1, -9.0)},
	{"id": "bus_mokattam", "name": "محطة المقطم", "pos": Vector3(160.0, 1.1, -9.0)},
]
# ===== المتجر: باقات جنيه بفلوس حقيقية + اشتراك شهري =====
# الدفع نفسه مش موصول — الخطوة الأخيرة stub مستنية بوابة دفع (Play Billing أو بوابة مصرية).
const STORE_PACKS := [
	{"id": "p1", "coins": 5000, "price": 12},
	{"id": "p2", "coins": 10000, "price": 20},
	{"id": "p3", "coins": 30000, "price": 50},
]
const SUB_PRICE := 45
const SUB_DAYS := 30
const SUB_DAILY := 500

const BUS_FARE_STOP := 8
const BUS_MINUTES_STOP := 8.0

var COMPANY_SITES := {}

func _fill_company_sites() -> void:
	COMPANY_SITES.clear()
	for k in COMPANY_PLACES.keys():
		COMPANY_SITES[k] = COMPANY_PLACES[k]["pos"]

const SKILLS := {
	"data": ["Excel", "SQL", "Python", "pandas", "تحليل إحصائي", "عرض تقارير"],
	"front": ["HTML", "CSS", "JavaScript", "responsive", "Git", "أداء الصفحة"],
	"back": ["Python", "APIs", "SQL", "Git", "أمان أساسي", "Docker"],
	"mobile": ["Kotlin", "Android", "واجهات", "تخزين محلي", "Git", "اختبار"],
	"ai": ["Python", "numpy", "تدريب موديلات", "تنظيف داتا", "تقييم", "Git"],
	"sec": ["شبكات", "Linux", "تحليل ثغرات", "تشفير", "تسجيل وتحليل", "Git"],
	"games": ["Godot", "GDScript", "فيزياء", "تحسين أداء", "تصميم مستويات", "Git"],
	"ux": ["Figma", "wireframe", "اختبار مستخدمين", "design system", "ألوان وخطوط", "بروتوتايب"],
	"auto": ["Python", "bash", "جداول", "معالجة أخطاء", "Git", "توثيق"],
	"db": ["SQL", "فهارس", "normalization", "backup", "أداء", "Git"],
}

var cv_skills: Array = []
var cv_lang := 0
var cv_bio := 0
var cv_quality_lbl: Label
var cv_stage: Control
var cv_fields := {}

func _cv_quality() -> int:
	var q := 25
	q += cv_skills.size() * 8
	q += cv_lang * 7
	q += cv_bio * 7
	q += mini(int(stats.get("experience", 0)) * 10, 20)
	return clampi(q, 0, 100)

func _show_cv_screen() -> void:
	_ensure_start_root()
	if id_stage != null:
		id_stage.queue_free()
		id_stage = null
	cv_stage = Control.new()
	cv_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_root.add_child(cv_stage)
	var dim := ColorRect.new()
	dim.color = Color("#12203a")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cv_stage.add_child(dim)
	# كل المحتوى جوه هولدر ١٢٨٠×٧٠٠ في نص الشاشة
	var holder := Control.new()
	holder.anchor_left = 0.5
	holder.anchor_right = 0.5
	holder.anchor_top = 0.5
	holder.anchor_bottom = 0.5
	holder.offset_left = -640.0
	holder.offset_right = 640.0
	holder.offset_top = -350.0
	holder.offset_bottom = 350.0
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	cv_stage.add_child(holder)
	_label(holder, "السيرة الذاتية", font_b, 34, Color("#ffc940"), Vector2(0, 18), Vector2(1280, 40), true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(holder, "املأ الخانات — كل خانة بتنزّل جودة السيرة", font_r, 16, Color("#9fb4d8"), Vector2(0, 58), Vector2(1280, 24), true, HORIZONTAL_ALIGNMENT_CENTER)

	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _panel_style(Color("#1b2a4a"), 18, Color(1, 1, 1, 0.16)))
	card.position = Vector2(40, 96)
	card.size = Vector2(760, 540)
	holder.add_child(card)

	var y := 16.0
	for row in [["الاسم", "عمر هاني"], ["الرقم القومي", ar_num(str(stats.get("id_no", "")))], ["التخصص", String(stats.get("spec_name", ""))], ["الخبرة", ar_num(str(int(stats.get("experience", 0)))) + " سنة"]]:
		_label(card, String(row[0]), font_r, 15, Color("#8fa2bd"), Vector2(20, y), Vector2(150, 26), true, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(card, String(row[1]), font_b, 17, Color("#e8eef8"), Vector2(180, y), Vector2(540, 26), true, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 34.0

	y += 10.0
	_label(card, "المهارات (اختار ٤ على الأقل)", font_b, 17, Color("#ffc940"), Vector2(20, y), Vector2(720, 26), true, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 32.0
	var skills: Array = SKILLS.get(String(stats.get("spec", "data")), SKILLS["data"])
	var sx := 20.0
	var sy := y
	for i in skills.size():
		var sk := String(skills[i])
		var b := Button.new()
		b.text = sk
		b.add_theme_font_override("font", font_r)
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_color", Color("#dbe4f2"))
		b.add_theme_stylebox_override("normal", _panel_style(Color("#22345a"), 10, Color(1, 1, 1, 0.18)))
		b.add_theme_stylebox_override("hover", _panel_style(Color("#2b4470"), 10, Color("#ffc940")))
		b.add_theme_stylebox_override("pressed", _panel_style(Color("#3d7be0"), 10, Color("#ffc940")))
		b.position = Vector2(sx, sy)
		b.size = Vector2(168, 34)
		b.pressed.connect(func(): _toggle_skill(sk, b))
		card.add_child(b)
		sx += 176.0
		if sx > 700:
			sx = 20.0
			sy += 42.0
	y = sy + 52.0

	_label(card, "اللغات", font_b, 17, Color("#ffc940"), Vector2(20, y), Vector2(720, 26), true, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 30.0
	var lx := 20.0
	for i in 3:
		var lv: String = ["عربي فقط", "عربي + إنجليزي متوسط", "عربي + إنجليزي جيد"][i]
		var b2 := Button.new()
		b2.text = String(lv)
		b2.add_theme_font_override("font", font_r)
		b2.add_theme_font_size_override("font_size", 15)
		b2.add_theme_color_override("font_color", Color("#dbe4f2"))
		b2.add_theme_stylebox_override("normal", _panel_style(Color("#22345a"), 10, Color(1, 1, 1, 0.18)))
		b2.add_theme_stylebox_override("pressed", _panel_style(Color("#3d7be0"), 10, Color("#ffc940")))
		b2.position = Vector2(lx, y)
		b2.size = Vector2(220, 34)
		var li := i
		b2.pressed.connect(func(): _set_cv_lang(li))
		card.add_child(b2)
		lx += 236.0
	y += 48.0

	_label(card, "نبذة قصيرة", font_b, 17, Color("#ffc940"), Vector2(20, y), Vector2(720, 26), true, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 30.0
	var bios := ["مبتدئ متحمس وعايز أتعلم", "اتعلمت بنفسي وعملت مشاريع صغيرة", "خبرة عملية في مشاريع جامعية"]
	var bx := 20.0
	for i in bios.size():
		var b3 := Button.new()
		b3.text = String(bios[i])
		b3.add_theme_font_override("font", font_r)
		b3.add_theme_font_size_override("font_size", 14)
		b3.add_theme_color_override("font_color", Color("#dbe4f2"))
		b3.add_theme_stylebox_override("normal", _panel_style(Color("#22345a"), 10, Color(1, 1, 1, 0.18)))
		b3.add_theme_stylebox_override("pressed", _panel_style(Color("#3d7be0"), 10, Color("#ffc940")))
		b3.position = Vector2(bx, y)
		b3.size = Vector2(230, 38)
		var bi := i
		b3.pressed.connect(func(): _set_cv_bio(bi))
		card.add_child(b3)
		bx += 242.0

	# المشاريع المسلَّمة (بتتحفظ بتاريخ ونتيجة — مش بمجرد المشاهدة)
	y += 54.0
	_label(card, "المشاريع", font_b, 17, Color("#ffc940"), Vector2(20, y), Vector2(720, 26), true, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 28.0
	var projs: Array = stats.get("projects", [])
	if projs.is_empty():
		_label(card, "لسه مفيش مشروع مسلَّم — خلّص مشروع الدرس الأول وهو هيظهر هنا", font_r, 14, Color("#8fa2bd"), Vector2(20, y), Vector2(720, 24), true, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		var shown := 0
		for p in projs:
			if shown >= 3:
				break
			var pd: Dictionary = p
			_label(card, "• " + String(pd.get("title", "")) + " — " + String(pd.get("date", "")) + " — " + String(pd.get("result", "")), font_b, 14, Color("#a9ffcb"), Vector2(20, y), Vector2(720, 22), true, HORIZONTAL_ALIGNMENT_RIGHT)
			y += 24.0
			shown += 1

	# جودة السيرة + زرار التقديم
	var qp := Panel.new()
	qp.add_theme_stylebox_override("panel", _panel_style(Color("#1b2a4a"), 18, Color("#ffc940")))
	qp.position = Vector2(824, 96)
	qp.size = Vector2(416, 200)
	holder.add_child(qp)
	_label(qp, "جودة السيرة", font_b, 20, Color("#ffc940"), Vector2(12, 14), Vector2(392, 28), true, HORIZONTAL_ALIGNMENT_CENTER)
	cv_quality_lbl = _label(qp, ar_num(str(_cv_quality())), font_b, 62, Color("#4fc47a"), Vector2(12, 46), Vector2(392, 78), false, HORIZONTAL_ALIGNMENT_CENTER)
	_label(qp, "من ١٠٠", font_r, 15, Color("#9fb4d8"), Vector2(12, 122), Vector2(392, 24), true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(qp, "كل خانة فاضية بتنزّل الرقم", font_r, 14, Color("#8fa2bd"), Vector2(12, 150), Vector2(392, 24), true, HORIZONTAL_ALIGNMENT_CENTER)

	var go2 := Button.new()
	go2.text = "قدّم على الشركات"
	go2.add_theme_font_override("font", font_b)
	go2.add_theme_font_size_override("font_size", 22)
	go2.add_theme_color_override("font_color", Color("#12203a"))
	go2.add_theme_stylebox_override("normal", _panel_style(Color("#ffc940"), 14))
	go2.add_theme_stylebox_override("hover", _panel_style(Color("#ffd76b"), 14))
	go2.add_theme_stylebox_override("pressed", _panel_style(Color("#e0ac2c"), 14))
	go2.position = Vector2(824, 316)
	go2.size = Vector2(416, 54)
	go2.pressed.connect(_show_companies)
	holder.add_child(go2)

	# ===== بيانات السيرة اللي اللاعب بيكتبها بنفسه (اسم/تعليم/خبرات/مهارات) =====
	var ep := Panel.new()
	ep.add_theme_stylebox_override("panel", _panel_style(Color("#1b2a4a"), 18, Color(1, 1, 1, 0.16)))
	ep.position = Vector2(824, 380)
	ep.size = Vector2(416, 312)
	ep.layout_direction = Control.LAYOUT_DIRECTION_LTR
	holder.add_child(ep)
	_label(ep, "بياناتك في السيرة", font_b, 18, Color("#ffc940"), Vector2(12, 8), Vector2(392, 24), true, HORIZONTAL_ALIGNMENT_CENTER)
	cv_fields.clear()
	# قيم مبدئية من اللعب الفعلي — الخانات مش بتفضل فاضية
	var sk_txt := "Python · Git · SQL"
	if cv_skills.size() > 0:
		var names: Array = []
		for sk in cv_skills:
			names.append(String(sk))
		sk_txt = " · ".join(names)
	var spec_n := String(stats.get("spec_name", ""))
	var defaults := {
		"cv_name": String(stats.get("player_name", "عمر هاني")),
		"cv_edu": ("بكالوريوس حاسبات ومعلومات — " + spec_n) if spec_n != "" else "بكالوريوس حاسبات ومعلومات",
		"cv_exp": ar_num(str(int(stats.get("experience", 0)))) + " سنة خبرة",
		"cv_skills_txt": sk_txt,
	}
	var fy := 30.0
	for f in [["cv_name", "الاسم"], ["cv_edu", "التعليم"], ["cv_exp", "الخبرات"], ["cv_skills_txt", "المهارات"]]:
		var key := String(f[0])
		_label(ep, String(f[1]), font_r, 14, Color("#8fa2bd"), Vector2(12, fy), Vector2(392, 18), true, HORIZONTAL_ALIGNMENT_RIGHT)
		var le := LineEdit.new()
		var val := String(stats.get(key, ""))
		if val.strip_edges() == "":
			val = String(defaults.get(key, ""))
		le.text = val
		le.placeholder_text = String(f[1])
		le.add_theme_font_override("font", font_r)
		le.add_theme_font_size_override("font_size", 15)
		le.add_theme_color_override("font_color", Color("#e8eef8"))
		le.add_theme_color_override("font_placeholder_color", Color("#6f8199"))
		le.add_theme_stylebox_override("normal", _panel_style(Color("#0e1c30"), 10, Color(1, 1, 1, 0.16)))
		le.add_theme_stylebox_override("focus", _panel_style(Color("#12233a"), 10, Color("#3f9be0")))
		le.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		le.position = Vector2(12, fy + 26)
		le.size = Vector2(392, 30)
		ep.add_child(le)
		cv_fields[key] = le
		fy += 58.0
	var sv := Button.new()
	sv.text = "احفظ بياناتك"
	sv.add_theme_font_override("font", font_b)
	sv.add_theme_font_size_override("font_size", 19)
	sv.add_theme_color_override("font_color", Color("#12203a"))
	sv.add_theme_stylebox_override("normal", _panel_style(Color("#4fc47a"), 12))
	sv.add_theme_stylebox_override("hover", _panel_style(Color("#63d98c"), 12))
	sv.add_theme_stylebox_override("pressed", _panel_style(Color("#3fae68"), 12))
	sv.position = Vector2(12, fy + 2)
	sv.size = Vector2(392, 40)
	sv.pressed.connect(_save_cv_fields)
	ep.add_child(sv)

# حفظ بيانات السيرة اللي اللاعب كتبها — بتتحفظ في ملف الحفظ وبتظهر بعدين في اللعبة
func _save_cv_fields() -> void:
	var n := 0
	for k in cv_fields:
		var le: LineEdit = cv_fields[k]
		stats[k] = le.text.strip_edges()
		if String(stats[k]) != "":
			n += 1
	_save()
	if cv_quality_lbl != null:
		cv_quality_lbl.text = ar_num(str(_cv_quality()))
	_show_toast("بياناتك اتحفظت (" + ar_num(str(n)) + " من ٤).", 3.0)
	_log("CV saved fields=%d" % n)

func _toggle_skill(sk: String, b: Button) -> void:
	if cv_skills.has(sk):
		cv_skills.erase(sk)
		b.modulate = Color(1, 1, 1)
	else:
		if cv_skills.size() >= 4:
			cv_skills.pop_front()
		cv_skills.append(sk)
		b.modulate = Color(0.65, 0.9, 1.0)
	if cv_quality_lbl != null:
		cv_quality_lbl.text = ar_num(str(_cv_quality()))

func _set_cv_lang(i: int) -> void:
	cv_lang = i + 1
	if cv_quality_lbl != null:
		cv_quality_lbl.text = ar_num(str(_cv_quality()))

func _set_cv_bio(i: int) -> void:
	cv_bio = i + 1
	if cv_quality_lbl != null:
		cv_quality_lbl.text = ar_num(str(_cv_quality()))

var companies_stage: Control

func _show_companies() -> void:
	_ensure_start_root()
	if cv_stage != null:
		cv_stage.queue_free()
		cv_stage = null
	stats["cv_quality"] = _cv_quality()
	companies_stage = Control.new()
	companies_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_root.add_child(companies_stage)
	var dim := ColorRect.new()
	dim.color = Color("#12203a")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	companies_stage.add_child(dim)
	_label(companies_stage, "الشركات", font_b, 32, Color("#ffc940"), Vector2(0, 14), Vector2(1280, 38), true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(companies_stage, "جودة سيرتك: " + ar_num(str(int(stats.get("cv_quality", 0)))) + " من ١٠٠ — لازم تخصص مناسب", font_r, 15, Color("#9fb4d8"), Vector2(0, 52), Vector2(1280, 22), true, HORIZONTAL_ALIGNMENT_CENTER)
	var y2 := 88.0
	var my_spec := String(stats.get("spec", ""))
	for c in COMPANIES:
		var comp: Dictionary = c
		var match_spec: bool = Array(comp["specs"]).has(my_spec)
		var row := Panel.new()
		row.add_theme_stylebox_override("panel", _panel_style(Color("#1b2a4a"), 14, Color(1, 1, 1, 0.16)))
		row.position = Vector2(60, y2)
		row.size = Vector2(1160, 76)
		companies_stage.add_child(row)
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", _panel_style(Color(String(comp["col"])), 8, Color(1, 1, 1, 0.3)))
		dot.position = Vector2(16, 18)
		dot.size = Vector2(8, 40)
		row.add_child(dot)
		_label(row, String(comp["name"]), font_b, 22, Color("#f6f0e4"), Vector2(40, 8), Vector2(240, 30), true, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(row, String(comp["field"]), font_r, 15, Color("#9fb4d8"), Vector2(40, 40), Vector2(240, 24), true, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(row, "الراتب " + ar_num(str(int(comp["sal"]))) + " ج", font_b, 18, Color("#ffc940"), Vector2(300, 10), Vector2(220, 26), true, HORIZONTAL_ALIGNMENT_RIGHT)
		var exp_txt := ("مفيش شرط خبرة" if int(comp["exp"]) <= 0 else "خبرة " + ar_num(str(int(comp["exp"]))) + " سنة")
		_label(row, exp_txt + " · " + String(comp["hard"]), font_r, 14, Color("#c9d4e6"), Vector2(300, 40), Vector2(240, 22), true, HORIZONTAL_ALIGNMENT_RIGHT)
		var b4 := Button.new()
		b4.text = "قدّم" if match_spec else "تخصص تاني"
		b4.disabled = not match_spec
		b4.add_theme_font_override("font", font_b)
		b4.add_theme_font_size_override("font_size", 18)
		b4.add_theme_color_override("font_color", Color("#12203a"))
		b4.add_theme_stylebox_override("normal", _panel_style(Color("#ffc940") if match_spec else Color("#41506b"), 12))
		b4.add_theme_stylebox_override("hover", _panel_style(Color("#ffd76b"), 12))
		b4.add_theme_stylebox_override("pressed", _panel_style(Color("#e0ac2c"), 12))
		b4.add_theme_stylebox_override("disabled", _panel_style(Color("#33405a"), 12, Color("#5b6b8a")))
		b4.add_theme_color_override("font_disabled_color", Color("#d6dfef"))
		b4.position = Vector2(1000, 16)
		b4.size = Vector2(140, 44)
		var cid := String(comp["id"])
		b4.pressed.connect(func(): _ask_confirm("تقديم على وظيفة", "هل أنت متأكد إنك عايز تقدم على " + String(comp["name"]) + "؟", func(): _apply_company(cid)))
		row.add_child(b4)
		y2 += 86.0

# تأكيد قبل أي قرار مهم: نعم/لا — مفيش تثبيت غير بعد «نعم»
func _ask_confirm(title: String, body: String, on_yes: Callable) -> void:
	_ensure_start_root()
	var res := Control.new()
	res.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	res.name = "ConfirmLayer"
	start_root.add_child(res)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.07, 0.11, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	res.add_child(dim)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _panel_style(Color("#16233a"), 18, Color("#ffc940")))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -300
	card.offset_right = 300
	card.offset_top = -120
	card.offset_bottom = 120
	card.layout_direction = Control.LAYOUT_DIRECTION_LTR
	res.add_child(card)
	_label(card, title, font_b, 24, Color("#ffc940"), Vector2(16, 18), Vector2(568, 32), true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(card, body, font_r, 18, Color("#e8eef8"), Vector2(16, 60), Vector2(568, 60), true, HORIZONTAL_ALIGNMENT_CENTER)
	var yes := Button.new()
	yes.text = "نعم"
	yes.add_theme_font_override("font", font_b)
	yes.add_theme_font_size_override("font_size", 22)
	yes.add_theme_color_override("font_color", Color("#0f2a1a"))
	yes.add_theme_stylebox_override("normal", _panel_style(Color("#4fc47a"), 12))
	yes.add_theme_stylebox_override("hover", _panel_style(Color("#63d98c"), 12))
	yes.add_theme_stylebox_override("pressed", _panel_style(Color("#3fae68"), 12))
	yes.anchor_left = 0.5
	yes.anchor_right = 0.5
	yes.anchor_top = 1.0
	yes.anchor_bottom = 1.0
	yes.offset_left = -220
	yes.offset_right = -30
	yes.offset_top = -78
	yes.offset_bottom = -24
	yes.pressed.connect(func():
		res.queue_free()
		on_yes.call())
	card.add_child(yes)
	var no := Button.new()
	no.text = "لا"
	no.add_theme_font_override("font", font_b)
	no.add_theme_font_size_override("font_size", 22)
	no.add_theme_color_override("font_color", Color("#f2e6e6"))
	no.add_theme_stylebox_override("normal", _panel_style(Color("#5a2b2b"), 12))
	no.add_theme_stylebox_override("hover", _panel_style(Color("#733636"), 12))
	no.add_theme_stylebox_override("pressed", _panel_style(Color("#482222"), 12))
	no.anchor_left = 0.5
	no.anchor_right = 0.5
	no.anchor_top = 1.0
	no.anchor_bottom = 1.0
	no.offset_left = 30
	no.offset_right = 220
	no.offset_top = -78
	no.offset_bottom = -24
	no.pressed.connect(func(): res.queue_free())
	card.add_child(no)
	_log("CONFIRM asked: " + title)

func _apply_company(cid: String) -> void:
	var comp: Dictionary = {}
	for c in COMPANIES:
		if String(c["id"]) == cid:
			comp = c
			break
	if comp.is_empty():
		return
	var q := int(stats.get("cv_quality", 0))
	var exp_need := int(comp["exp"])
	var my_exp := int(stats.get("experience", 0))
	var reason := ""
	if q < 60:
		reason = "الـCV ناقص — محتاجين مهارات ولغات أكتر"
	elif exp_need > my_exp:
		reason = "محتاجين خبرة " + ar_num(str(exp_need)) + " سنة"
	if reason != "":
		_show_result(false, String(comp["name"]), reason, 0)
		return
	# مقابلة بعد ٩٠ دقيقة من ساعة اللعبة (موعد حقيقي على الساعة)
	var when: float = _now_abs() + 90.0
	stats["interview_company"] = cid
	stats["interview_at"] = when
	stats["interview_company_name"] = String(comp["name"])
	_show_result(true, String(comp["name"]), "مقابلتك في " + _clock_text(when) + " — روح المبنى في الميعاد", 0)

func _now_abs() -> float:
	return float(day) * 1440.0 + clock_min

func _interview_when_text() -> String:
	var at := float(stats.get("interview_at", -1.0))
	if at < 0.0:
		return ""
	var mins := int(round(at)) % 1440
	return _clock_text(float(mins))

# "" مفيش ميعاد | "early" بدري | "ontime" في الميعاد | "late" متأخر | "cancel" اتلغت
func _interview_state(cid: String) -> String:
	if String(stats.get("interview_company", "")) != cid:
		return ""
	var at := float(stats.get("interview_at", -1.0))
	if at < 0.0:
		return ""
	var d := _now_abs() - at
	if d < -5.0:
		return "early"
	if d <= 5.0:
		return "ontime"
	if d <= 20.0:
		return "late"
	return "cancel"

func _ban_company(cid: String) -> void:
	stats["rejected_" + cid] = day + 7
	stats["interview_at"] = -1.0

func _check_interview_no_show() -> void:
	var at := float(stats.get("interview_at", -1.0))
	if at < 0.0:
		return
	if _now_abs() - at > 20.0:
		var cid := String(stats.get("interview_company", ""))
		_ban_company(cid)
		_show_toast("فات ميعاد المقابلة — الشركة لغت الطلب. تقدر تقدم تاني بعد أسبوع.", 5.0)

func _arrive_company(cid: String) -> void:
	_iv_company = cid
	var cname := ""
	for c in COMPANIES:
		if String(c["id"]) == cid:
			cname = String(c["name"])
			break
	if int(stats.get("rejected_" + cid, 0)) > day:
		_show_toast(cname + ": مش بيقبلوا طلباتك دلوقتي — ارجع بعد " + ar_num(str(int(stats.get("rejected_" + cid, 0)) - day)) + " يوم.", 4.0)
		return
	match _interview_state(cid):
		"early":
			_show_toast("لسه بدري على المقابلة. الميعاد " + _interview_when_text() + " — استنى بره شوية.", 4.0)
		"ontime":
			stats["interview_late"] = false
			stats["interview_early"] = _now_abs() <= float(stats.get("interview_at", 0.0)) - 5.0
			_start_interview()
		"late":
			stats["interview_late"] = true
			stats["interview_early"] = false
			_start_interview()
		"cancel":
			_ban_company(cid)
			_show_toast("فات الميعاد بأكتر من ٢٠ دقيقة — " + cname + " لغوا المقابلة. مش هتقدر تقدم لهم أسبوع.", 5.0)
		_:
			_show_toast("مفيش ميعاد مقابلة هنا. قدّم من شاشة الشركات الأول.", 3.5)

const QBANK := preload("res://scripts/qbank.gd")

var iv_stage: Control
var iv_qs: Array = []
var iv_i := 0
var iv_correct := 0
var iv_secs := 30
var iv_timer: Timer
var iv_time_lbl: Label
var iv_ring_num: Label
var iv_ring_lbl: Label
var iv_bar: ColorRect
var iv_answered := false
var iv_screen: Control = null

func _manager_say(host: Control, who: String, role: String, lines: Array, on_done: Callable) -> void:
	var box := Panel.new()
	box.add_theme_stylebox_override("panel", _panel_style(Color("#1b2a4a"), 16, Color("#ffc940")))
	box.position = Vector2(120, 486)
	box.size = Vector2(1040, 168)
	host.add_child(box)
	var av := Panel.new()
	av.add_theme_stylebox_override("panel", _panel_style(Color("#243a63"), 44, Color("#ffc940")))
	av.position = Vector2(930, 20)
	av.size = Vector2(88, 88)
	box.add_child(av)
	var ini := _label(av, who.substr(0, 1), font_b, 34, Color("#ffc940"), Vector2(0, 20), Vector2(88, 48), true, HORIZONTAL_ALIGNMENT_CENTER)
	ini.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label(box, who, font_b, 20, Color("#ffc940"), Vector2(660, 20), Vector2(250, 26), true, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(box, role, font_r, 14, Color("#9fb4d8"), Vector2(660, 48), Vector2(250, 20), true, HORIZONTAL_ALIGNMENT_RIGHT)
	var txt := _label(box, String(lines[0]), font_r, 18, Color("#f6f0e4"), Vector2(36, 96), Vector2(966, 56), true, HORIZONTAL_ALIGNMENT_RIGHT)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var st := {"i": 0}
	var btn := Button.new()
	btn.text = "التالي ▸" if lines.size() > 1 else "تمام"
	btn.add_theme_font_override("font", font_b)
	btn.add_theme_font_size_override("font_size", 17)
	btn.add_theme_color_override("font_color", Color("#12203a"))
	btn.add_theme_stylebox_override("normal", _panel_style(Color("#ffc940"), 10))
	btn.position = Vector2(36, 118)
	btn.size = Vector2(150, 40)
	box.add_child(btn)
	btn.pressed.connect(func():
		st["i"] = int(st["i"]) + 1
		var i2 := int(st["i"])
		if i2 < lines.size():
			txt.text = String(lines[i2])
			btn.text = "التالي ▸" if i2 < lines.size() - 1 else "تمام"
		else:
			box.queue_free()
			if on_done.is_valid():
				on_done.call())
	if ini != null:
		ini.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ensure_start_root() -> void:
	if start_root != null and is_instance_valid(start_root):
		return
	var lay := CanvasLayer.new()
	lay.layer = 4
	add_child(lay)
	start_root = Control.new()
	start_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	lay.add_child(start_root)

func _start_interview() -> void:
	var cvn: String = String(stats.get("cv_name", "")).strip_edges()
	if cvn != "":
		_log("INTERVIEW cv_name=" + cvn)
	_ensure_start_root()
	if companies_stage != null:
		companies_stage.queue_free()
		companies_stage = null
	var spec := String(stats.get("spec", "data"))
	var all: Array = Array(QBANK.BANK.get(spec, QBANK.BANK["data"])).duplicate()
	var rng := RandomNumberGenerator.new()
	# كل شركة ليها بذرة ثابتة: نفس الشركة بتسأل نفس الأسئلة، وشركتين مختلفتين بيسألوا مختلف
	var cidx := 0
	for i in COMPANIES.size():
		if String(COMPANIES[i]["id"]) == _iv_company:
			cidx = i
			break
	if _iv_company != "":
		rng.seed = hash(_iv_company)
	else:
		rng.randomize()
	var studied := bool(stats.get("studied_notes", false))
	var pool: Array = []
	if studied:
		pool = all.slice(0, 10)
	else:
		pool = all.duplicate()
	pool.shuffle()
	# ٣ من بنك التخصص + ٢ بتخص الشركة نفسها
	var spec_part: Array = pool.slice(0, mini(3, pool.size()))
	var comp_part: Array = []
	if _iv_company != "":
		comp_part = Array(QBANK.company_questions(cidx, 2))
	iv_qs = spec_part + comp_part
	iv_i = 0
	iv_correct = 0
	iv_stage = Control.new()
	iv_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_root.add_child(iv_stage)
	var comp_sal := 0
	for c in COMPANIES:
		if String(c["id"]) == _iv_company:
			comp_sal = int(c.get("sal", 0))
			break
	_hud_hide_for_lesson()
	iv_screen = InterviewScreen.new()
	iv_stage.add_child(iv_screen)
	iv_screen.build(font_r, font_b, font_m, {
		"company": String(stats.get("interview_company_name", "TechNova")),
		"title": _spec_title(),
		"salary": ar_money(comp_sal) + " ج.م",
		"banner": "Join Our Team",
		"note": "لو جاوبت الخمسة صح، الشغل ليك وراتبك أعلى ١٠٪.",
		"intro": "أهلاً بيك. أنا مسؤول التوظيف هنا، وهسألك خمس أسئلة على تخصصك — كل سؤال ٣٠ ثانية و٣ اختيارات. استعد.",
	})
	iv_screen.picked.connect(_iv_answer)
	iv_screen.started.connect(func():
		iv_timer.start()
		_iv_show())
	iv_timer = Timer.new()
	iv_timer.wait_time = 1.0
	iv_timer.timeout.connect(_iv_tick)
	iv_stage.add_child(iv_timer)

func _iv_tick() -> void:
	if iv_answered:
		return
	iv_secs -= 1
	var left := maxi(iv_secs, 0)
	if iv_ring_num != null:
		iv_ring_num.text = ar_num(str(left))
		var col := Color("#4fc47a") if left > 15 else (Color("#ffc940") if left > 7 else Color("#e26060"))
		iv_ring_num.add_theme_color_override("font_color", col)
		if iv_bar != null:
			iv_bar.color = col
			iv_bar.size = Vector2(96.0 * clampf(float(left) / 30.0, 0.0, 1.0), 6)
	if iv_screen != null:
		iv_screen.set_timer(left)
	if iv_secs <= 0:
		_iv_answer(-1)

func _iv_show() -> void:
	iv_answered = false
	iv_secs = 30
	if iv_i >= iv_qs.size():
		_iv_finish()
		return
	var q: Array = iv_qs[iv_i]
	if iv_screen != null:
		iv_screen.set_question(iv_i, iv_qs.size(), String(q[0]), Array(q[1]))

func _iv_answer(pick: int) -> void:
	if iv_answered:
		return
	iv_answered = true
	var q: Array = iv_qs[iv_i]
	var right := int(q[2])
	if iv_screen != null:
		iv_screen.mark_choice(pick, right)
	if pick == right:
		iv_correct += 1
		if iv_screen != null:
			iv_screen.show_feedback(true, "إجابة صح ✓")
		_show_toast("إجابة صح ✓", 1.6)
	else:
		if iv_screen != null:
			iv_screen.show_feedback(false, "غلط — الإجابة الصح اتحددت بالأخضر")
		_show_toast("غلط — الموضوع: " + String(q[0]).substr(0, 24), 2.2)
	iv_i += 1
	await get_tree().create_timer(0.9).timeout
	_iv_show()

func _iv_finish() -> void:
	if iv_timer != null:
		iv_timer.stop()
	var cid := String(stats.get("interview_company", ""))
	var cname := String(stats.get("interview_company_name", ""))
	if iv_correct >= 5:
		stats["job_company"] = cid
		stats["job_company_name"] = cname
		var comp: Dictionary = {}
		for c in COMPANIES:
			if String(c["id"]) == cid:
				comp = c
				break
		var mult := 1.1
		var bonus_txt := "٥ من ٥ — راتبك "
		if bool(stats.get("interview_early", false)):
			mult = 1.2
			bonus_txt = "٥ من ٥ وجيت بدري — راتبك "
		elif bool(stats.get("interview_late", false)):
			mult = 1.0
			bonus_txt = "٥ من ٥ بس اتأخرت — راتبك "
		var sal := int(round(float(int(comp.get("sal", 9000))) * mult))
		stats["salary"] = sal
		stats["interview_at"] = -1.0
		_show_final("✓ اتقبلت", cname, bonus_txt + ar_num(str(sal)) + " ج في الشهر", true)
	else:
		stats["rejected_" + cid] = day + 7
		stats["interview_at"] = -1.0
		var topic := String(stats.get("spec_name", "المجال"))
		if iv_stage != null:
			_manager_say(iv_stage, "م. هشام", "مدير " + cname, [
				"شكرًا لوقتك. إجاباتك مش كفاية في " + topic + " — محتاجين مستوى أعلى شوية.",
			], func():
				_show_final("✗ اترفضت", cname, "جبت " + ar_num(str(iv_correct)) + " من ٥ — محتاجين حد أقوى في المجال ده. قدم على شركة تانية.", false))
		else:
			_show_final("✗ اترفضت", cname, "جبت " + ar_num(str(iv_correct)) + " من ٥ — محتاجين حد أقوى في المجال ده. قدم على شركة تانية.", false)

var sfx_player: AudioStreamPlayer

func _play_sfx(sfx: String) -> void:
	if sfx_player == null:
		sfx_player = AudioStreamPlayer.new()
		sfx_player.volume_db = -4.0
		add_child(sfx_player)
	var path := "res://assets/sfx/" + sfx + ".wav"
	if ResourceLoader.exists(path):
		sfx_player.stream = load(path)
		sfx_player.play()

func _show_final(title: String, company: String, msg: String, ok: bool) -> void:
	_ensure_start_root()
	_hud_show_after_lesson()
	if iv_stage != null:
		iv_stage.queue_free()
		iv_stage = null
	var res := Control.new()
	res.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_root.add_child(res)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.07, 0.11, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	res.add_child(dim)

	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _panel_style(Color("#1f7a45") if ok else Color("#7a2f2f"), 22, Color("#5fe08c") if ok else Color("#e26060")))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -280
	card.offset_right = 280
	card.offset_top = -198
	card.offset_bottom = 198
	res.add_child(card)
	card.pivot_offset = Vector2(280, 198)
	card.scale = Vector2(0.82, 0.82)
	var tw := create_tween()
	tw.tween_property(card, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var badge := Panel.new()
	badge.add_theme_stylebox_override("panel", _panel_style(Color("#5fe08c") if ok else Color("#e26060"), 54))
	badge.position = Vector2(226, 16)
	badge.size = Vector2(108, 108)
	card.add_child(badge)
	_label(badge, "✓" if ok else "✗", font_b, 58, Color("#123a24") if ok else Color("#3a1212"), Vector2(0, 22), Vector2(108, 66), true, HORIZONTAL_ALIGNMENT_CENTER)

	_label(card, ("اتقبلت في " + company) if ok else ("مقبولتش في " + company), font_b, 27, Color("#ffffff"), Vector2(20, 130), Vector2(520, 36), true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(card, msg, font_r, 18, Color("#eafaf0") if ok else Color("#f3dede"), Vector2(20, 164), Vector2(520, 44), true, HORIZONTAL_ALIGNMENT_CENTER)

	if ok:
		var sal := int(stats.get("salary", 0))
		var pill_txt: Array[String] = ["الراتب " + ar_num(str(sal)) + " ج", "+١٠٪ خبرة"]
		var pill_col: Array[Color] = [Color("#ffc940"), Color("#a9ffcb")]
		var pill_x: Array[float] = [36.0, 296.0]
		for i in 2:
			var p := Panel.new()
			p.add_theme_stylebox_override("panel", _panel_style(Color("#0d2a19") if ok else Color("#3d1414"), 12, pill_col[i]))
			p.position = Vector2(pill_x[i], 216)
			p.size = Vector2(228, 52)
			card.add_child(p)
			_label(p, pill_txt[i], font_b, 18, pill_col[i], Vector2(8, 14), Vector2(212, 26), true, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_label(card, "تقدر تقدم على شركة تانية، أو تذاكر ملاحظاتك وترجع بعد أسبوع", font_r, 15, Color("#f3dede"), Vector2(20, 216), Vector2(520, 44), true, HORIZONTAL_ALIGNMENT_CENTER)

	var b := Button.new()
	b.text = "ابدأ اللعبة" if ok else "رجوع"
	b.add_theme_font_override("font", font_b)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color("#12203a"))
	b.add_theme_stylebox_override("normal", _panel_style(Color("#ffc940"), 14))
	b.add_theme_stylebox_override("hover", _panel_style(Color("#ffd76b"), 14))
	b.position = Vector2(170, 292)
	b.size = Vector2(240, 54)
	b.pressed.connect(func():
		res.queue_free()
		if ok:
			_dismiss_start()
		else:
			_show_companies())
	card.add_child(b)

	if ok:
		_play_sfx("success")
		_confetti(res)

func _confetti(host: Control) -> void:
	var cols := [Color("#ffc940"), Color("#5fe08c"), Color("#6fb3ff"), Color("#ffffff"), Color("#ff9d5c")]
	for i in 26:
		var bit := ColorRect.new()
		bit.color = cols[i % cols.size()]
		bit.size = Vector2(10, 14)
		bit.position = Vector2(640 - 280 + randf_range(20, 540), 160 + randf_range(-30, 20))
		host.add_child(bit)
		var tw := create_tween()
		tw.tween_property(bit, "position", bit.position + Vector2(randf_range(-180, 180), randf_range(180, 320)), 1.1).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(bit, "modulate:a", 0.0, 1.1)
		tw.tween_callback(bit.queue_free)

func _clock_text(mins: float) -> String:
	var total := int(mins) % 1440
	var hh := total / 60
	var mm := total % 60
	return ar_num("%02d" % hh) + ":" + ar_num("%02d" % mm)

func _show_result(ok: bool, company: String, msg: String, reward: int) -> void:
	_ensure_start_root()
	var res := Control.new()
	res.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_root.add_child(res)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.07, 0.11, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	res.add_child(dim)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _panel_style(Color("#1f7a45") if ok else Color("#7a2f2f"), 18, Color("#4fc47a") if ok else Color("#e26060")))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -280
	card.offset_right = 280
	card.offset_top = -110
	card.offset_bottom = 110
	res.add_child(card)
	_label(card, "✓ اتقبلت في المقابلة" if ok else "✗ اترفضت", font_b, 26, Color("#ffffff"), Vector2(16, 18), Vector2(528, 34), true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(card, company, font_b, 22, Color("#ffe9a8"), Vector2(16, 56), Vector2(528, 30), true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(card, msg, font_r, 16, Color("#eaf3ee"), Vector2(16, 92), Vector2(528, 40), true, HORIZONTAL_ALIGNMENT_CENTER)
	var b5 := Button.new()
	b5.text = "متابعة"
	b5.add_theme_font_override("font", font_b)
	b5.add_theme_font_size_override("font_size", 20)
	b5.add_theme_color_override("font_color", Color("#12203a"))
	b5.add_theme_stylebox_override("normal", _panel_style(Color("#ffffff"), 12))
	b5.anchor_left = 0.5
	b5.anchor_right = 0.5
	b5.anchor_top = 0.5
	b5.anchor_bottom = 0.5
	b5.offset_left = -110
	b5.offset_right = 110
	b5.offset_top = 140
	b5.offset_bottom = 186
	b5.pressed.connect(func():
		res.queue_free()
		if ok:
			_start_interview())
	res.add_child(b5)

func _dismiss_start(instant := false) -> void:
	if start_root == null:
		return
	var r := start_root
	start_root = null
	if instant:
		r.queue_free()
		return
	var tw := create_tween()
	tw.tween_property(r, "modulate:a", 0.0, 0.35)
	tw.tween_callback(r.queue_free)
	_home_intro()

# أول 30 ثانية: اللاعب في اوضة النوم، امه بتنادي عليه من برا، يقوم يفطر ويطلع الشغل.
var intro_done := false

func _home_intro() -> void:
	if intro_done:
		return
	intro_done = true
	_go_to("home")
	await get_tree().create_timer(0.8).timeout
	player.global_position = Vector3(0.9, 0.86, -1.8)
	yaw = PI * 0.5
	player.rotation.y = yaw
	_show_toast("اوضتك. السرير لسه دافي، والدنيا برا لسه بتبدا.", 4.0)
	await get_tree().create_timer(3.2).timeout
	_play_mom_voice()
	_show_toast("امك من برا: «اصحى يا واد اصحى، افطر قبل ما تنزل الشغل.»", 6.0)
	await get_tree().create_timer(6.5).timeout
	_show_toast("افطر على التربيزة في الصالة، وبعدها اطلع الشغل.", 5.0)

# صوت الأم: تسجيل حقيقي في assets/sfx/mom_wakeup.wav. لو الملف مش موجود، النص المكتوب بس.
func _play_mom_voice() -> void:
	if ResourceLoader.exists("res://assets/sfx/mom_wakeup.wav"):
		_play_sfx("mom_wakeup")

func _apply_graphics_quality() -> void:
	if env_ref == null or daylight == null or sky_mat == null:
		return
	match graphics_quality:
		2:
			env_ref.background_mode = Environment.BG_SKY
			env_ref.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env_ref.glow_enabled = true
			env_ref.glow_bloom = 0.03
			sky_mat.sky_energy_multiplier = 1.0
			sky_mat.sun_angle_max = 5.0
			daylight.light_angular_distance = 0.5
			daylight.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			daylight.shadow_blur = 1.6
			daylight.directional_shadow_max_distance = 28.0
		1:
			env_ref.background_mode = Environment.BG_SKY
			env_ref.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env_ref.glow_enabled = false
			sky_mat.sky_energy_multiplier = 0.92
			sky_mat.sun_angle_max = 3.0
			daylight.light_angular_distance = 0.35
			daylight.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			daylight.shadow_blur = 0.8
			daylight.directional_shadow_max_distance = 24.0
		_:
			env_ref.background_mode = Environment.BG_COLOR
			env_ref.background_color = Color("#a9c6da")
			env_ref.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env_ref.ambient_light_color = Color("#dfe7ef")
			env_ref.ambient_light_energy = 0.62
			env_ref.glow_enabled = false
			sky_mat.sky_energy_multiplier = 1.0
			daylight.light_angular_distance = 0.0
			daylight.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			daylight.shadow_blur = 0.0
			daylight.directional_shadow_max_distance = 20.0
	if refl_probe:
		refl_probe.visible = graphics_quality == 2
	for lvl in gfx_buttons.keys():
		var b: Button = gfx_buttons[lvl]
		var on: bool = int(lvl) == graphics_quality
		b.add_theme_stylebox_override("normal", _panel_style(Color(0.75, 0.9, 0.87, 0.95) if on else Color(1, 1, 1, 0.14), 12))
		b.add_theme_color_override("font_color", Color("#12222c") if on else Color("#f2ece0"))

func _toggle_gfx_panel() -> void:
	if gfx_panel:
		gfx_panel.visible = not gfx_panel.visible

func _set_graphics(lvl: int) -> void:
	graphics_quality = clampi(lvl, 0, 2)
	_apply_graphics_quality()
	_save()
	_show_toast("الجرافيك: " + ["منخفض", "متوسط", "عالي"][graphics_quality])

# ============ تفاصيل الشقة ============
# ============ تقسيم الشقة: اوضة نوم + صالة ============
# حيطة داخلية مصمتة عند z=-0.30 بفتحة باب 0.9م، والباب الحقيقي فيها.
const HOME_DOOR_X := 0.6
const HOME_DOOR_Z := -0.30

func _build_partition() -> void:
	var wall_m := _texmat(load("res://assets/street/plaster.png"), Color("#f7f0e4"), 1.6, 0.92)
	var H := 2.8
	var half := 0.06
	var segs := [
		[Vector3((-3.5 + (HOME_DOOR_X - 0.45)) * 0.5, H * 0.5, HOME_DOOR_Z), Vector3((HOME_DOOR_X - 0.45) + 3.5, H, half * 2)],
		[Vector3(((HOME_DOOR_X + 0.45) + 3.5) * 0.5, H * 0.5, HOME_DOOR_Z), Vector3(3.5 - (HOME_DOOR_X + 0.45), H, half * 2)],
	]
	for sg in segs:
		var c: Vector3 = sg[0]
		var sz: Vector3 = sg[1]
		if sz.x <= 0.01:
			continue
		boxm(world, c, sz, wall_m)
		_asset_collision(c, sz)
	boxm(world, Vector3(HOME_DOOR_X, 2.45, HOME_DOOR_Z), Vector3(0.9, 0.7, half * 2), wall_m)
	_asset_collision(Vector3(HOME_DOOR_X, 2.45, HOME_DOOR_Z), Vector3(0.9, 0.7, half * 2))
	var d = DoorScript.new()
	d.setup("room", Vector3(HOME_DOOR_X, 0.0, HOME_DOOR_Z), 0.0)
	world.add_child(d)
	home_door = d

func _build_home_furniture() -> void:
	_prop_home("res://assets/home/wardrobe.glb", Vector3(3.05, 0.0, -2.3), -PI * 0.5)
	_prop_home("res://assets/home/nightstand.glb", Vector3(-1.85, 0.0, -2.85), 0.0)
	_prop_home("res://assets/home/rug_small.glb", Vector3(0.9, 0.0, -1.5), 0.0)
	_prop_home("res://assets/home/table_dining.glb", Vector3(-0.4, 0.0, 1.9), 0.0)
	for cs in [[Vector3(-0.4, 0.0, 1.05), 0.0], [Vector3(-0.4, 0.0, 2.75), PI],
			[Vector3(-1.25, 0.0, 1.9), PI * 0.5], [Vector3(0.45, 0.0, 1.9), -PI * 0.5]]:
		_prop_home("res://assets/home/chair_dining.glb", cs[0], float(cs[1]))
	# الصالة: كنبة وتليفزيون وسجادة وكرسي
	_prop_home("res://assets/home/sofa_arabic.glb", Vector3(2.3, 0.0, 2.55), PI)
	_prop_home("res://assets/home/rug_living.glb", Vector3(2.3, 0.0, 1.15), 0.0)
	_prop_home("res://assets/home/tv_small.glb", Vector3(2.3, 0.0, -0.05), 0.0)
	_prop_home("res://assets/home/chair_living.glb", Vector3(0.75, 0.0, 2.35), PI * 0.75)

func _prop_home(path: String, pos: Vector3, yaw: float) -> Node3D:
	var ps: PackedScene = load(path)
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	n.position = pos
	n.rotation.y = yaw
	world.add_child(n)
	return n

func _home_details() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := Color("#8d6a44")
	var plastic := Color("#3a3f44")
	var cloth := Color("#c8b8a0")
	# شبشب عند الباب
	_det_box(st, Vector3(1.62, 0.05, 2.98), Vector3(0.26, 0.06, 0.44), Color("#4a5a6a"))
	_det_box(st, Vector3(1.94, 0.05, 2.94), Vector3(0.26, 0.06, 0.44), Color("#3f4b58"))
	# سجادة صغيرة عند الباب
	_det_box(st, Vector3(1.8, 0.025, 2.35), Vector3(1.0, 0.02, 0.7), Color("#8a5a4a"))
	# (مروحة السقف بقت في _ceiling_lamp بس — كان فيه اتنين فوق بعض)
	# ريموت على الكنبة + كوبايات على الترابيزة
	_det_box(st, Vector3(-1.85, 0.62, 2.42), Vector3(0.10, 0.05, 0.24), plastic)
	_det_box(st, Vector3(-1.55, 0.40, 1.30), Vector3(0.10, 0.14, 0.10), Color("#e8e2d2"))
	_det_box(st, Vector3(-1.18, 0.40, 1.44), Vector3(0.09, 0.11, 0.09), Color("#cfd8dc"))
	# شاحن وسلك على الحيطة
	_det_box(st, Vector3(-3.05, 0.55, 1.35), Vector3(0.10, 0.10, 0.10), Color("#e8e8e8"))
	_det_box(st, Vector3(-2.6, 0.12, 1.35), Vector3(1.0, 0.02, 0.03), Color("#2a2a2c"))
	# هدوم على حبل قدام الشباك
	_det_box(st, Vector3(-2.55, 2.05, -2.9), Vector3(0.9, 0.015, 0.015), Color("#c8c0b0"))
	_det_box(st, Vector3(-2.72, 1.87, -2.9), Vector3(0.26, 0.34, 0.02), Color("#e8e2d6"))
	_det_box(st, Vector3(-2.36, 1.90, -2.9), Vector3(0.22, 0.28, 0.02), Color("#9fb8cc"))
	# أطباق وحلة على الرف
	_det_box(st, Vector3(3.05, 1.62, -2.98), Vector3(0.24, 0.03, 0.24), Color("#e8e2d2"))
	_det_box(st, Vector3(2.62, 1.60, -2.98), Vector3(0.16, 0.05, 0.16), Color("#cfd8dc"))
	# بلاط المطبخ مختلف
	_det_box(st, Vector3(2.4, 0.03, -2.0), Vector3(1.6, 0.02, 1.6), Color("#cfc6b0"))
	# كرسي مش عدل عند المكتب + شنطة
	_det_box(st, Vector3(-2.95, 0.30, 1.05), Vector3(0.46, 0.06, 0.46), Color("#5c6470"))
	_det_box(st, Vector3(-2.95, 0.62, 1.26), Vector3(0.46, 0.50, 0.06), Color("#5c6470"))
	_det_box(st, Vector3(-3.1, 0.05, 1.6), Vector3(0.34, 0.44, 0.24), Color("#4a3a2a"))
	# ورق وكتب على المكتب
	_det_box(st, Vector3(-2.6, 0.79, 0.2), Vector3(0.42, 0.03, 0.30), Color("#f2eee2"))
	_det_box(st, Vector3(-2.75, 0.83, 0.15), Vector3(0.30, 0.05, 0.22), Color("#8a5a4a"))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _detail_mat()
	world.add_child(mi)

# ============ شخصيات rigged جاهزة ============
const SKIN_TONE := Color("#c99a72")

# وش من غير ملامح (طلب أومر ١٩ ديسمبر): الجلد لون مسطح من غير تكستشر (فلا عينين ولا بق مرسومين)،
# وأي سيرفس صغيرة جوه الراس (عين/حاجب/شنب) بتاخد لون الجلد برضه.
# مش بنعتمد على اسم الماتيريال: worker شعره اسمه "Eyebrows" وwoman_formal شعرها اسمه "Red".
# ولو الراس عليها كاسكيت/طاقية، الشعر بيتخبّى (الكاسكيت مغطيه أصلاً) — ده بيشيل حواجب worker
# اللي كانت مرسومة جوه نفس سيرفس الشعر.
func _blank_face(root: Node3D) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var is_head := String(m.name).to_lower().contains("head")
		var head_diag: float = m.mesh.get_aabb().size.length()
		var skin_box := AABB()
		var have_skin := false
		var hat := -1
		if is_head:
			for si in m.mesh.get_surface_count():
				var mt := m.mesh.surface_get_material(si)
				if mt != null and String(mt.resource_name).to_lower().begins_with("skin") and not have_skin:
					skin_box = _surface_aabb(m.mesh, si)
					have_skin = true
			if have_skin:
				var best_y := -999.0
				for si in m.mesh.get_surface_count():
					var mt2 := m.mesh.surface_get_material(si)
					if mt2 == null or String(mt2.resource_name).to_lower().begins_with("skin"):
						continue
					var sb2 := _surface_aabb(m.mesh, si)
					var cy := sb2.get_center().y
					if cy > best_y and sb2.size.x >= skin_box.size.x * 0.95 and sb2.size.z >= skin_box.size.z * 0.90 and cy > skin_box.get_center().y:
						best_y = cy
						hat = si
		for si in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(si)
			if mat == null:
				continue
			var nm := String(mat.resource_name).to_lower()
			var skin := nm.begins_with("skin")
			if not skin and is_head and head_diag > 0.01 and si != hat:
				var sb := _surface_aabb(m.mesh, si)
				skin = sb.size.length() < head_diag * 0.45
			if skin:
				var sm := StandardMaterial3D.new()
				sm.albedo_color = SKIN_TONE
				sm.roughness = 0.88
				sm.metallic = 0.0
				sm.cull_mode = BaseMaterial3D.CULL_DISABLED
				sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.set_surface_override_material(si, sm)
			elif hat >= 0 and si != hat:
				# شعر تحت الكاسكيت → مخفي
				var hm := StandardMaterial3D.new()
				hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				hm.albedo_color = Color(0, 0, 0, 0)
				hm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.set_surface_override_material(si, hm)

func _surface_aabb(mesh: Mesh, si: int) -> AABB:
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

func _build_rigged(path: String, pos: Vector3, face_y: float, height: float, anim: String, tint: Color = Color.WHITE) -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var root := ps.instantiate() as Node3D
	if root == null:
		return null
	# قياس الطول الحقيقي وتظبيطه
	var lo := Vector3(999, 999, 999)
	var hi := Vector3(-999, -999, -999)
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var bb: AABB = m.global_transform * m.get_aabb()
		lo = bb.position if first else lo.min(bb.position)
		hi = (bb.position + bb.size) if first else hi.max(bb.position + bb.size)
		first = false
	var h := hi.y - lo.y
	var k := height / h if h > 0.05 else 1.0
	root.scale = Vector3(k, k, k)
	root.position = pos + Vector3(0, -lo.y * k, 0)
	root.rotation.y = face_y
	world.add_child(root)
	_blank_face(root)
	if tint != Color.WHITE:
		for mi3 in root.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi3 as MeshInstance3D
			if m3.mesh == null:
				continue
			for si in m3.mesh.get_surface_count():
				var base := m3.mesh.surface_get_material(si) as StandardMaterial3D
				if base == null:
					continue
				var d := base.duplicate() as StandardMaterial3D
				d.albedo_color = Color(base.albedo_color.r * tint.r, base.albedo_color.g * tint.g, base.albedo_color.b * tint.b, base.albedo_color.a)
				m3.set_surface_override_material(si, d)
	var ap := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		var names := ap.get_animation_list()
		var pick := ""
		for n in names:
			if String(n).to_lower() == anim.to_lower():
				pick = n
				break
		if pick == "" and names.size() > 0:
			pick = names[0]
		if pick != "":
			ap.play(pick)
			ap.seek(randf() * 0.8, true)
	return root

# شاشة فيها كود (بدل لون مسطح) — بتتقرا كشاشة مبرمج من أي زاوية
func _screen_tex() -> ImageTexture:
	var w := 256
	var h := 144
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color("#0d1620"))
	img.fill_rect(Rect2i(0, 0, 16, h), Color("#152230"))
	img.fill_rect(Rect2i(0, 0, w, 10), Color("#1b2a38"))
	var cols := [Color("#7fd3ff"), Color("#c9a2ff"), Color("#9be36b"), Color("#ffd479"), Color("#ff9b9b"), Color("#8fd0e8")]
	var y := 18
	var i := 0
	while y < h - 8:
		var indent := 22 + (i % 4) * 12
		var seg := 34 + (i * 41) % 96
		img.fill_rect(Rect2i(indent, y, seg, 5), cols[i % cols.size()])
		if (i % 3) == 2:
			img.fill_rect(Rect2i(indent + seg + 8, y, 26, 5), cols[(i + 3) % cols.size()])
		y += 11
		i += 1
	return ImageTexture.create_from_image(img)

# ستارة: ٧ شرائح رأسية بتدرج ظل بينها — مش لوح مسطح
func _curtain(cx: float, cz: float, w: float, h: float, col: Color) -> void:
	var n := 7
	var sw := w / float(n)
	var base := _texmat(_fabric_tex(col), Color("#ffffff"), 3.0, 0.98)
	base.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	base.albedo_color = Color(1, 1, 1, 0.93)
	base.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shade := _mat(col.darkened(0.10))
	for i in n:
		var off := (float(i) - float(n - 1) * 0.5) * sw
		var bulge := 0.030 if (i % 2) == 0 else -0.016
		boxm(world, Vector3(cx + off, 1.62, cz + bulge), Vector3(sw * 0.94, h, 0.045), base, false)
		boxm(world, Vector3(cx + off + sw * 0.47, 1.62, cz + bulge * 0.4), Vector3(0.012, h, 0.05), shade, false)
	boxm(world, Vector3(cx, 2.40, cz + 0.01), Vector3(w + 0.04, 0.05, 0.07), _mat(col.darkened(0.35)), false)

func _curtain_rod(x1: float, x2: float, z: float, y: float) -> void:
	var rod := cyl(world, Vector3((x1 + x2) * 0.5, y, z), 0.022, abs(x2 - x1) + 0.18, Color("#9aa3a8"))
	rod.rotation.z = PI * 0.5
	for rx in [x1 - 0.06, x2 + 0.06]:
		cyl(world, Vector3(rx, y, z), 0.055, 0.05, Color("#7d868b")).rotation.z = PI * 0.5
	var n := 7
	for i in n:
		var rx2 := lerpf(x1 - 0.16, x2 + 0.16, float(i) / float(n - 1))
		var ring := cyl(world, Vector3(rx2, y - 0.03, z + 0.02), 0.028, 0.016, Color("#b8c0c4"))
		ring.rotation.x = PI * 0.5

# ===== الشارع اللي برا الشباك: هندسة حقيقية (أسفلت، رصيف، عمارات، عربيات ماشية) =====
func _build_home_exterior() -> void:
	var y0 := -3.30
	var plaster := _texmat(load("res://assets/street/plaster.png"), Color("#e8decd"), 2.0, 0.9)
	var brick := _texmat(load("res://assets/street/brick.png"), Color("#c49a86"), 3.0, 0.9)
	var asphalt := _texmat(load("res://assets/street/stone.png"), Color("#3b3f42"), 12.0, 0.85)
	var walk := _texmat(_tile_tex(Color("#c9c4b8"), Color("#a8a294")), Color("#ffffff"), 5.0, 0.75)
	# رصيف + أسفلت + رصيف مقابل
	boxm(world, Vector3(0, y0 - 0.05, -4.0), Vector3(46, 0.12, 1.4), walk, false)
	boxm(world, Vector3(0, y0 - 0.12, -9.6), Vector3(46, 0.24, 9.6), asphalt, false)
	boxm(world, Vector3(0, y0 - 0.05, -15.0), Vector3(46, 0.12, 1.6), walk, false)
	for lx in range(-22, 23, 3):
		box(world, Vector3(lx, y0 + 0.01, -9.6), Vector3(1.4, 0.012, 0.14), Color("#e6e0c8"), false)
	# ===== ٣ عمارات كاملة قدام الشباك (من الأرضي للسطح) =====
	var buildings := [[-11.0, 13.0, 13.4, brick, "بقالة النور", Color("#8c2f2f")],
		[0.0, 12.0, 12.2, plaster, "صيدلية الشفاء", Color("#1f6b4a")],
		[11.0, 13.0, 14.6, brick, "كافيه الأسطة", Color("#8a5a2a")]]
	for b in buildings:
		var bx: float = b[0]
		var bw: float = b[1]
		var bh: float = b[2]
		var bm: Material = b[3]
		var shop_name: String = b[4]
		var awn: Color = b[5]
		var face := -17.2
		boxm(world, Vector3(bx, y0 + bh * 0.5, face - 2.0), Vector3(bw, bh, 4.0), bm)
		# سقف: بارة + خزانين مية + دش
		box(world, Vector3(bx, y0 + bh + 0.22, face - 2.0), Vector3(bw + 0.3, 0.44, 4.3), Color("#cbbfa8"), false)
		for tx in [-bw * 0.22, bw * 0.24]:
			cyl(world, Vector3(bx + tx, y0 + bh + 0.9, face - 2.4), 0.55, 0.9, Color("#d8d4c6"))
			box(world, Vector3(bx + tx, y0 + bh + 1.4, face - 2.4), Vector3(1.0, 0.10, 0.10), Color("#9aa0a4"), false)
		# الدور الأرضي: محلين + مدخل عمارة
		box(world, Vector3(bx, y0 + 1.6, face + 0.06), Vector3(bw - 1.0, 3.0, 0.12), Color("#22303a"), false)
		box(world, Vector3(bx, y0 + 3.1, face + 0.18), Vector3(bw - 0.8, 0.34, 0.30), awn, false)
		box(world, Vector3(bx, y0 + 0.06, face + 0.55), Vector3(bw - 0.8, 0.12, 0.9), Color("#b9b2a2"), false)
		box(world, Vector3(bx + bw * 0.40, y0 + 1.15, face + 0.10), Vector3(1.0, 2.3, 0.14), Color("#5a3f28"), false)
		box(world, Vector3(bx + bw * 0.40, y0 + 1.15, face + 0.18), Vector3(0.80, 2.0, 0.06), Color("#2d3f4a"), false)
		var sign_lb := Label3D.new()
		sign_lb.text = shop_name
		sign_lb.font = font_b
		sign_lb.font_size = 64
		sign_lb.pixel_size = 0.0055
		sign_lb.width = 0
		sign_lb.modulate = Color("#fff3d6")
		sign_lb.position = Vector3(bx, y0 + 3.55, face + 0.22)
		world.add_child(sign_lb)
		# الأدوار: ٤ أدوار × شبابيك وبلكونات
		for fl in 4:
			var fy := y0 + 4.9 + float(fl) * 2.5
			for col in 3:
				var wx := bx - bw * 0.30 + float(col) * bw * 0.30
				box(world, Vector3(wx, fy, face + 0.02), Vector3(1.24, 1.44, 0.10), Color("#374a56"), false)
				box(world, Vector3(wx, fy + 0.78, face + 0.06), Vector3(1.46, 0.12, 0.18), Color("#d2c9b6"), false)
				box(world, Vector3(wx, fy - 0.78, face + 0.08), Vector3(1.46, 0.10, 0.26), Color("#b8ae9c"), false)
				if (fl + col) % 2 == 0:
					box(world, Vector3(wx, fy - 1.05, face + 0.42), Vector3(1.5, 0.10, 0.8), Color("#b0a794"), false)
					for rx in [-0.68, 0.68]:
						box(world, Vector3(wx + rx, fy - 0.55, face + 0.80), Vector3(0.05, 1.0, 0.05), Color("#8d8478"), false)
					box(world, Vector3(wx, fy - 0.55, face + 0.80), Vector3(1.4, 0.05, 0.05), Color("#8d8478"), false)
				else:
					box(world, Vector3(wx + 0.55, fy - 0.45, face + 0.16), Vector3(0.5, 0.42, 0.28), Color("#cfcac0"), false)
	# عمود نور قريب من الكادر
	cyl(world, Vector3(-4.6, y0 + 2.4, -4.9), 0.09, 4.8, Color("#5d666c"))
	box(world, Vector3(-4.6, y0 + 4.76, -5.4), Vector3(0.10, 0.10, 1.1, ), Color("#5d666c"), false)
	box(world, Vector3(-4.6, y0 + 4.68, -5.9), Vector3(0.36, 0.16, 0.5), Color("#d8d2c2"), false)
	var sl := OmniLight3D.new()
	sl.position = Vector3(-4.6, y0 + 4.55, -5.9)
	sl.light_color = Color("#ffe0a8")
	sl.light_energy = 0.9
	sl.omni_range = 10.0
	sl.shadow_enabled = false
	world.add_child(sl)
	# شجرتين على الرصيف المقابل
	for tp in [Vector3(-5.2, 0, -15.2), Vector3(6.4, 0, -15.2)]:
		cyl(world, Vector3(tp.x, y0 + 1.4, tp.z), 0.16, 2.8, Color("#6b4f34"))
		for k in 3:
			var crown := MeshInstance3D.new()
			var sm2 := _sm()
			sm2.radius = 1.05
			sm2.height = 1.8
			crown.mesh = sm2
			crown.material_override = _mat(Color("#4d6b3f").darkened(0.06 * float(k)))
			crown.position = Vector3(tp.x + float(k) * 0.5 - 0.5, y0 + 3.1 + float(k) * 0.35, tp.z)
			world.add_child(crown)
	# عربيات واقفة + ماشية في الشارع
	_car(Vector3(-5.4, y0, -6.0), Color("#8f2f2f"), PI * 0.5)
	_car(Vector3(4.6, y0, -6.0), Color("#2f4f8f"), PI * 0.5)
	var m1 := _car(Vector3(-16.0, y0, -8.4), Color("#d8d2c2"), PI * 0.5)
	if m1 != null:
		var t1 := create_tween()
		t1.set_loops()
		t1.tween_property(m1, "position:x", 16.0, 13.0).from(-16.0)
	var m2 := _car(Vector3(16.0, y0, -11.2), Color("#3a3f44"), -PI * 0.5)
	if m2 != null:
		var t2 := create_tween()
		t2.set_loops()
		t2.tween_property(m2, "position:x", -16.0, 15.0).from(16.0)
	# شمس برا
	var sun2 := DirectionalLight3D.new()
	sun2.light_color = Color("#ffeacb")
	sun2.light_energy = 0.8
	sun2.rotation = Vector3(deg_to_rad(-40), deg_to_rad(26), 0)
	sun2.shadow_enabled = false
	world.add_child(sun2)

func _home_prop(nm: String, pos: Vector3, rot_y := 0.0) -> void:
	if not _prop_cache.has(nm):
		_prop_cache[nm] = load("res://assets/models/%s.glb" % nm)
	var ps: PackedScene = _prop_cache[nm]
	if ps == null:
		return
	var n: Node3D = ps.instantiate()
	n.position = pos
	n.rotation.y = rot_y
	if world != null:
		world.add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _build_home() -> void:
	world = Node3D.new()
	world.name = "Home"
	add_child(world)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-0.2, 2.5, 0.4)
	lamp.light_color = Color("#ffdfb8")
	lamp.light_energy = 0.34
	lamp.omni_range = 6.0
	lamp.omni_attenuation = 1.4
	lamp.shadow_enabled = false
	lamp.light_specular = 0.04
	world.add_child(lamp)
	# لمبة مكتب دافية فوق المكتب — بتعمل منطقة فاتحة والركن بيفضل غامق
	var desk_lamp := OmniLight3D.new()
	desk_lamp.position = Vector3(-2.62, 1.34, 0.72)
	desk_lamp.light_color = Color("#ffc178")
	desk_lamp.light_energy = 2.1
	desk_lamp.omni_range = 3.1
	desk_lamp.omni_attenuation = 1.9
	desk_lamp.shadow_enabled = true
	desk_lamp.light_specular = 0.25
	world.add_child(desk_lamp)
	# نور بارد خفيف من ناحية السرير عشان فيه اتجاه
	var cool := OmniLight3D.new()
	cool.position = Vector3(1.9, 2.0, -1.6)
	cool.light_color = Color("#cfe0ff")
	cool.light_energy = 0.35
	cool.omni_range = 4.5
	cool.shadow_enabled = false
	world.add_child(cool)

	var W := 3.5
	var D := 3.2
	var H := 2.8

	# أرضية + سقف
	boxm(world, Vector3(0, -0.1, 0), Vector3(W * 2, 0.2, D * 2), _texmat(_wood_tex(Color("#6b4a30"), 0.3), Color("#ffffff"), 6.0, 0.65))
	ceil_mi = box(world, Vector3(0, H + 0.05, 0), Vector3(W * 2, 0.1, D * 2), Color("#faf6ee"), false)
	var mom_rig := _build_rigged("res://assets/people/woman_casual.glb", Vector3(2.2, 0.0, 0.9), 0.35, 1.62, "Idle")
	if mom_rig == null:
		_build_npc("mom", Vector3(2.2, 0.0, 0.9), 0.35)
	_build_partition()
	_build_home_furniture()
	_home_details()
	# فرش الشقة: كنبة وسجادة وتليفزيون وترابيزة وساعة حيطة
	boxm(world, Vector3(-0.6, 0.012, 1.1), Vector3(3.0, 0.02, 2.0), _texmat(_wood_tex(Color("#7a3f3f"), 0.2), Color("#ffffff"), 4.0, 0.8))
	# (شيلنا كنبة تانية كانت هنا — كانت مكررة ومتقاطعة مع الكنبة الأساسية في نفس الركن)
	# ترابيزة قدام الكنبة
	box(world, Vector3(-1.3, 0.34, 1.35), Vector3(1.1, 0.06, 0.6), Color("#9c6a3d"))
	for lx in [-1.78, -0.82]:
		for lz in [1.10, 1.60]:
			box(world, Vector3(lx, 0.17, lz), Vector3(0.06, 0.34, 0.06), Color("#7d5530"), false)
	# (شيلنا تليفزيون + دولاب صغير كانوا هنا: كانوا جوه المكتب على نفس الحيطة — المكتب عليه شاشته خلاص)
	# لوحة فنية بإطار خشب على الحيطة
	boxm(world, Vector3(-0.45, 2.25, -3.09), Vector3(1.34, 0.66, 0.05), _texmat(_wood_tex(Color("#6b4a2a"), 0.4), Color("#ffffff"), 3.0, 0.55), false)
	boxm(world, Vector3(-0.45, 2.25, -3.06), Vector3(1.14, 0.48, 0.02), _texmat(_art_tex(), Color("#ffffff"), 1.0, 0.55), false)
	# ساعة حيطة حقيقية: قرص + عقارب
	var clk := MeshInstance3D.new()
	var ccm := CylinderMesh.new()
	ccm.top_radius = 0.20
	ccm.bottom_radius = 0.20
	ccm.height = 0.05
	clk.mesh = ccm
	clk.material_override = _mat(Color("#f6f1e4"))
	clk.position = Vector3(0.62, 2.05, -3.12)
	clk.rotation.x = PI * 0.5
	world.add_child(clk)
	box(world, Vector3(0.62, 2.12, -3.10), Vector3(0.02, 0.10, 0.01), Color("#2a3036"), false)
	box(world, Vector3(0.68, 2.05, -3.10), Vector3(0.09, 0.02, 0.01), Color("#2a3036"), false)
	for ti in 12:
		var ta := float(ti) * TAU / 12.0
		box(world, Vector3(0.62 + cos(ta) * 0.165, 2.05 + sin(ta) * 0.165, -3.095), Vector3(0.014, 0.030, 0.006), Color("#3a4046"), false)
	cyl(world, Vector3(0.62, 2.05, -3.09), 0.016, 0.012, Color("#2a3036")).rotation.x = PI * 0.5
	# مطبخ صغير: رفوف وحلة
	box(world, Vector3(2.95, 1.55, -3.02), Vector3(1.5, 0.06, 0.34), Color("#c9b58a"), false)
	for jx in [2.45, 3.35]:
		box(world, Vector3(jx, 1.70, -3.02), Vector3(0.22, 0.24, 0.22), Color("#b8c2c6"), false)
	box(world, Vector3(2.35, 1.72, -3.02), Vector3(0.26, 0.20, 0.24), Color("#9aa6ab"), false)

	# حوائط بلاستر بتكستشر (مش لون مسطح) + حافة خشب تحت (وزرة)
	var wall_m := _texmat(load("res://assets/street/plaster.png"), Color("#f7f0e4"), 1.6, 0.92)
	# الحيطة الشمال (يسار): السرير والمكتب عليها
	boxm(world, Vector3(-W - 0.1, H / 2, 0), Vector3(0.2, H, D * 2), wall_m)
	# الحيطة اليمين (فيها الحمام)
	boxm(world, Vector3(W + 0.1, H / 2, 0), Vector3(0.2, H, D * 2), wall_m)
	# الحيطة القدام (فيها الباب يمين)
	boxm(world, Vector3(-1.05, H / 2, D + 0.1), Vector3(4.9, H, 0.2), wall_m)
	boxm(world, Vector3(3.0, H / 2, D + 0.1), Vector3(1.0, H, 0.2), wall_m)
	boxm(world, Vector3(1.95, 2.45, D + 0.1), Vector3(1.1, 0.7, 0.2), wall_m, false)
	# الحيطة العلوية: شباك في النص
	boxm(world, Vector3(-2.83, H / 2, -D - 0.1), Vector3(1.35, H, 0.2), wall_m)
	boxm(world, Vector3(1.23, H / 2, -D - 0.1), Vector3(4.55, H, 0.2), wall_m)
	boxm(world, Vector3(-1.6, 0.42, -D - 0.1), Vector3(1.1, 0.84, 0.2), wall_m)
	boxm(world, Vector3(-1.6, 2.53, -D - 0.1), Vector3(1.1, 0.54, 0.2), wall_m)
	# وزرة خشب + كرانيش
	var skirt := _texmat(_wood_tex(Color("#6d4a30"), 0.35), Color("#ffffff"), 3.0, 0.6)
	boxm(world, Vector3(-W + 0.02, 0.09, 0), Vector3(0.06, 0.18, D * 2), skirt, false)
	boxm(world, Vector3(W - 0.02, 0.09, 0), Vector3(0.06, 0.18, D * 2), skirt, false)
	boxm(world, Vector3(0, 0.09, -D + 0.02), Vector3(W * 2, 0.18, 0.06), skirt, false)
	boxm(world, Vector3(0, 0.09, D - 0.02), Vector3(W * 2, 0.18, 0.06), skirt, false)
	boxm(world, Vector3(0, H - 0.06, -D + 0.03), Vector3(W * 2, 0.08, 0.07), _mat(Color("#e8dfcd")), false)
	boxm(world, Vector3(0, H - 0.06, D - 0.03), Vector3(W * 2, 0.08, 0.07), _mat(Color("#e8dfcd")), false)
	# المنظر اللي برا الشباك + زجاج + شمس داخلة
	_build_home_exterior()
	var glass := boxm(world, Vector3(-1.6, 1.6, -D - 0.10), Vector3(1.14, 1.30, 0.02), _texmat(load("res://assets/street/glass.png"), Color(0.80, 0.90, 1.0, 0.28), 1.0, 0.04, 0.5), false)
	var gm: StandardMaterial3D = glass.material_override
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color.a = 0.14
	gm.metallic_specular = 0.95
	gm.metallic = 0.35
	gm.roughness = 0.06
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sun := OmniLight3D.new()
	sun.position = Vector3(-1.6, 1.7, -D + 0.5)
	sun.light_color = Color("#ffe7c4")
	sun.light_energy = 1.5
	sun.omni_range = 7.0
	sun.omni_attenuation = 1.2
	sun.shadow_enabled = false
	world.add_child(sun)
	# بقعة الشمس على الأرض
	var patch := boxm(world, Vector3(-1.35, 0.028, -1.9), Vector3(1.5, 0.006, 1.5), _texmat(_fabric_tex(Color("#fff0cf")), Color(1.0, 0.94, 0.80, 0.55), 1.4, 1.0), false)
	var pm: StandardMaterial3D = patch.material_override
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color.a = 0.5
	# ستارة قماش بثنيات + ماسورة معدنية وحلقات
	_curtain(-2.32, -D + 0.14, 0.46, 1.52, Color("#d9c9a6"))
	_curtain(-0.88, -D + 0.14, 0.46, 1.52, Color("#d9c9a6"))
	_curtain_rod(-2.42, -0.78, -D + 0.10, 2.44)
	# حلق الشباك + فواصل (بتدي شكل البقعة على الأرض)
	box(world, Vector3(-1.6, 0.9, -D - 0.02), Vector3(1.24, 0.08, 0.16), Color("#efe6d6"), false)
	box(world, Vector3(-1.6, 2.28, -D - 0.02), Vector3(1.24, 0.08, 0.16), Color("#efe6d6"), false)
	box(world, Vector3(-2.2, 1.6, -D - 0.04), Vector3(0.07, 1.4, 0.1), Color("#efe6d6"), false)
	box(world, Vector3(-1.0, 1.6, -D - 0.04), Vector3(0.07, 1.4, 0.1), Color("#efe6d6"), false)
	box(world, Vector3(-1.6, 1.6, -D - 0.04), Vector3(1.1, 0.06, 0.1), Color("#efe6d6"), false)
	box(world, Vector3(-1.6, 1.6, -D - 0.04), Vector3(1.1, 0.06, 0.1), Color("#efe6d6"), false)

	# ===== الحمام: يمين فوق، مقفول بباب =====
	var bz := -0.7      # حيطة الحمام الأفقية
	var bx := 1.1       # حيطة الحمام الرأسية
	# أرضية بلاط أزرق
	boxm(world, Vector3(2.3, 0.02, -1.95), Vector3(2.3, 0.03, 2.4), _texmat(_tile_tex(Color("#b6d4e2"), Color("#8fb3c6")), Color("#ffffff"), 3.0, 0.4), false)
	for i in 5:
		box(world, Vector3(1.25 + i * 0.52, 0.032, -1.95), Vector3(0.02, 0.03, 2.4), Color("#8fb3c6"), false)
	for j in 5:
		box(world, Vector3(2.3, 0.032, -3.05 + j * 0.53), Vector3(2.3, 0.03, 0.02), Color("#8fb3c6"), false)
	# حوائط الحمام (فيها فتحة باب في الحيطة الرأسية)
	var bath_m := _texmat(_tile_tex(Color("#d5dfe2"), Color("#a7b6bd")), Color("#ffffff"), 5.2, 0.45)
	boxm(world, Vector3(bx, H / 2, -2.35), Vector3(0.16, H, 1.7), bath_m)
	boxm(world, Vector3(bx - 0.10, 1.35, -2.30), Vector3(0.05, 0.05, 0.9), _mat(Color("#b8c4c8")), false)
	boxm(world, Vector3(bx - 0.12, 1.15, -2.05), Vector3(0.04, 0.45, 0.5), _texmat(_fabric_tex(Color("#e8e2d6")), Color("#ffffff"), 2.0, 0.95), false)
	box(world, Vector3(bx, 2.4, -1.0), Vector3(0.16, 0.8, 0.6), Color("#e7eef0"), false)
	# الحيطة: بلاط تحت + دهان فوق (مش بلوك أبيض مسطح)
	boxm(world, Vector3(2.3, 0.70, bz), Vector3(2.3, 1.40, 0.16), bath_m)
	boxm(world, Vector3(2.3, 2.10, bz), Vector3(2.3, 1.40, 0.16), _texmat(load("res://assets/street/plaster.png"), Color("#f2f6f7"), 1.2, 0.95))
	boxm(world, Vector3(2.3, 1.41, bz - 0.02), Vector3(2.34, 0.06, 0.10), _mat(Color("#9fb3bd")), false)
	# رف صغير ومنشفة على الحيطة
	boxm(world, Vector3(1.72, 1.55, bz - 0.12), Vector3(0.50, 0.04, 0.22), _mat(Color("#c8b48a")), false)
	boxm(world, Vector3(1.60, 1.66, bz - 0.12), Vector3(0.10, 0.18, 0.10), _mat(Color("#e8e2d2")), false)
	boxm(world, Vector3(1.88, 1.64, bz - 0.12), Vector3(0.08, 0.14, 0.08), _mat(Color("#8fb0c0")), false)
	# مراية وحاملة فوطة على حيطة الحمام
	boxm(world, Vector3(2.62, 1.55, bz + 0.10), Vector3(0.72, 0.90, 0.04), _mat(Color("#c3d2da")), false)
	boxm(world, Vector3(2.62, 1.55, bz + 0.13), Vector3(0.64, 0.82, 0.02), _mat(Color("#cbdbe2")), false)
	boxm(world, Vector3(2.60, 1.72, bz + 0.145), Vector3(0.40, 0.30, 0.01), _mat(Color("#dbe8ee")), false)
	boxm(world, Vector3(3.05, 1.30, bz + 0.14), Vector3(0.06, 0.06, 0.06), _mat(Color("#b8c4c8")), false)
	boxm(world, Vector3(3.05, 1.10, bz + 0.16), Vector3(0.34, 0.36, 0.03), _texmat(_fabric_tex(Color("#e8e2d6")), Color("#ffffff"), 2.0, 0.95), false)
	# باب الحمام (مفتوح للجوه)
	box(world, Vector3(bx, 1.0, -1.12), Vector3(0.07, 2.0, 0.8), Color("#a9743f"), false)
	box(world, Vector3(bx - 0.06, 1.0, -0.82), Vector3(0.05, 0.05, 0.05), Color("#d8c48a"), false)
	# تواليت
	box(world, Vector3(1.85, 0.2, -2.85), Vector3(0.5, 0.4, 0.62), Color("#f4f6f6"))
	box(world, Vector3(1.85, 0.5, -2.62), Vector3(0.44, 0.2, 0.34), Color("#eef1f1"), false)
	box(world, Vector3(1.85, 0.72, -3.05), Vector3(0.46, 0.44, 0.2), Color("#f4f6f6"), false)
	# حوض
	box(world, Vector3(3.05, 0.55, -2.85), Vector3(0.7, 0.3, 0.55), Color("#f0f3f3"))
	cyl(world, Vector3(3.05, 0.72, -2.85), 0.22, 0.06, Color("#dde6e8"))
	cyl(world, Vector3(3.05, 0.62, -2.85), 0.06, 0.2, Color("#e8eef0"), false)
	box(world, Vector3(3.35, 1.35, -2.95), Vector3(0.3, 0.5, 0.06), Color("#cfe2e8"), false)
	# دش
	box(world, Vector3(2.95, 0.06, -1.25), Vector3(1.0, 0.06, 1.0), Color("#cfe0e8"), false)
	cyl(world, Vector3(3.35, 1.9, -1.25), 0.03, 1.2, Color("#c3ccd0"), false)
	cyl(world, Vector3(3.3, 2.5, -1.25), 0.16, 0.06, Color("#d8e2e6"), false)
	# لمبة الحمام
	cyl(world, Vector3(2.3, 2.62, -1.95), 0.12, 0.08, Color("#f2f6f8"), true)

	# Imported bed follows the original footprint; keep the gameplay collision simple.
	_place_asset(load("res://assets/tripo/bed.glb"), Vector3(-2.41, 0.0, -2.15), Vector3(1.62, 1.55, 2.05), PI * 0.5)
	_asset_collision(Vector3(-2.41, 0.22, -2.15), Vector3(2.02, 0.44, 1.46))
	_asset_collision(Vector3(-3.36, 0.48, -2.15), Vector3(0.14, 0.96, 1.44))
	# كومودينو عند راس السرير
	box(world, Vector3(-3.05, 0.26, -1.15), Vector3(0.55, 0.52, 0.55), Color("#9c6a44"))

	# ===== المكتب والكمبيوتر: على الحيطة الشمال تحت السرير =====
	_bevel(boxm(world, Vector3(-2.95, 0.72, 0.15), Vector3(0.95, 0.07, 2.0), _texmat(_wood_tex(Color("#7d5533"), 0.4), Color("#ffffff"), 4.0, 0.55)), load("res://assets/furniture/desktop.glb"))
	_bevel(box(world, Vector3(-3.32, 0.36, 0.15), Vector3(0.09, 0.72, 1.9), Color("#9c6a3d"), false), load("res://assets/furniture/desk_leg.glb"))
	_bevel(box(world, Vector3(-2.58, 0.36, 0.15), Vector3(0.09, 0.72, 1.9), Color("#9c6a3d"), false), load("res://assets/furniture/desk_leg.glb"))
	_bevel(box(world, Vector3(-2.9, 0.42, 0.15), Vector3(0.8, 0.5, 0.5), Color("#a9743f"), false), load("res://assets/furniture/drawer.glb"))   # درج
	# شاشة
	box(world, Vector3(-3.1, 1.06, 0.32), Vector3(0.06, 0.49, 0.77), Color("#2c343c"), false)
	var scr1 := boxm(world, Vector3(-3.055, 1.06, 0.32), Vector3(0.02, 0.42, 0.70), _texmat(_screen_tex(), Color("#ffffff"), 1.0, 0.35), false)
	var scr1m: StandardMaterial3D = scr1.material_override
	scr1m.emission_enabled = true
	scr1m.emission = Color("#8fd0e8")
	scr1m.emission_energy_multiplier = 0.45
	box(world, Vector3(-3.1, 0.79, 0.32), Vector3(0.16, 0.09, 0.16), Color("#39424a"), false)
	# كيبورد وماوس وكورة
	box(world, Vector3(-2.72, 0.78, 0.1), Vector3(0.34, 0.03, 0.46), Color("#39424a"), false)
	box(world, Vector3(-2.62, 0.78, 0.62), Vector3(0.16, 0.03, 0.2), Color("#d9d2c6"), false)
	var ball := MeshInstance3D.new()
	var sm := _sm()
	sm.radius = 0.09
	sm.height = 0.18
	ball.mesh = sm
	ball.material_override = _mat(Color("#d06a3f"))
	ball.position = Vector3(-2.85, 0.81, 1.05)
	world.add_child(ball)
	# لابتوب حقيقي على المكتب + رصة كتب (أصول agent-01MA4CM6JCJWCPQ60Z9V1903P7)
	_home_prop("laptop", Vector3(-2.80, 0.775, 0.16), PI * 0.5)
	_home_prop("books", Vector3(-2.86, 0.775, 0.72), PI * 0.5)
	_home_prop("office_chair", Vector3(-2.20, 0.0, 0.16), -PI * 0.5)
	# نبات على طرف المكتب
	_plant(Vector3(-3.06, 0.755, 0.99), 0.62)
	# كرسي مكتب
	_bevel(box(world, Vector3(-2.1, 0.42, 0.15), Vector3(0.5, 0.09, 0.5), Color("#3f4a52"), false), load("res://assets/furniture/chair_seat.glb"))
	_bevel(box(world, Vector3(-1.86, 0.72, 0.15), Vector3(0.09, 0.6, 0.5), Color("#3f4a52"), false), load("res://assets/furniture/chair_back.glb"))
	box(world, Vector3(-2.1, 0.2, 0.15), Vector3(0.09, 0.4, 0.09), Color("#4a4f52"), false)
	cyl(world, Vector3(-2.1, 0.05, 0.15), 0.26, 0.05, Color("#4a4f52"), false)

	# كوليدرات الأثاث: جسم واحد لكل قطعة (مش جسم لكل تفصيلة)
	_asset_collision(Vector3(-2.95, 0.36, 0.15), Vector3(0.95, 0.72, 2.0))      # المكتب
	_asset_collision(Vector3(W - 0.35, 1.05, 0.55), Vector3(0.62, 2.10, 1.90))   # الدولاب
	_asset_collision(Vector3(-3.05, 0.26, -1.15), Vector3(0.55, 0.52, 0.55))     # الكومودينو
	_asset_collision(Vector3(-2.10, 0.25, 0.15), Vector3(0.55, 0.50, 0.55))      # كرسي المكتب

	# ===== الكنبة: تحت في النص، رمادي بمسندين أزرق =====
	_bevel(boxm(world, Vector3(0.0, 0.22, 2.1), Vector3(2.4, 0.44, 0.9), _texmat(_fabric_tex(Color("#9aa0a4")), Color("#ffffff"), 2.0, 0.95)), load("res://assets/furniture/sofa_base.glb"))
	_bevel(box(world, Vector3(0.0, 0.52, 2.4), Vector3(2.4, 0.6, 0.3), Color("#8f9599")), load("res://assets/furniture/sofa_back.glb"))
	_bevel(box(world, Vector3(-1.1, 0.5, 2.05), Vector3(0.22, 0.5, 0.85), Color("#8f9599"), false), load("res://assets/furniture/sofa_arm.glb"))
	_bevel(box(world, Vector3(1.1, 0.5, 2.05), Vector3(0.22, 0.5, 0.85), Color("#8f9599"), false), load("res://assets/furniture/sofa_arm.glb"))
	_bevel(box(world, Vector3(-0.55, 0.5, 1.95), Vector3(0.5, 0.14, 0.5), Color("#3f6ea8"), false), load("res://assets/furniture/sofa_cushion.glb"))
	_bevel(box(world, Vector3(0.55, 0.5, 1.95), Vector3(0.5, 0.14, 0.5), Color("#3f6ea8"), false), load("res://assets/furniture/sofa_cushion.glb"))

	_asset_collision(Vector3(0.0, 0.30, 2.10), Vector3(2.40, 0.60, 0.90))        # الكنبة
	_asset_collision(Vector3(-1.30, 0.19, 1.35), Vector3(1.10, 0.38, 0.60))      # ترابيزة القهوة

	# ===== دولاب جوه الشقة على الحيطة اليمين =====
	var ward_m := _texmat(_wood_tex(Color("#a5825a"), 0.30), Color("#ffffff"), 3.0, 0.55)
	boxm(world, Vector3(W - 0.35, 1.05, 0.55), Vector3(0.62, 2.1, 1.9), ward_m)
	boxm(world, Vector3(W - 0.68, 1.05, -0.20), Vector3(0.04, 1.98, 0.92), _mat(Color("#7d5f40")), false)
	boxm(world, Vector3(W - 0.68, 1.05, 0.72), Vector3(0.04, 1.98, 0.92), _mat(Color("#7d5f40")), false)
	boxm(world, Vector3(W - 0.70, 1.05, 0.26), Vector3(0.05, 0.30, 0.05), _mat(Color("#d8c48a")), false)
	boxm(world, Vector3(W - 0.70, 1.05, 0.68), Vector3(0.05, 0.30, 0.05), _mat(Color("#d8c48a")), false)
	boxm(world, Vector3(W - 0.35, 2.14, 0.55), Vector3(0.70, 0.09, 2.0), _mat(Color("#6d5334")), false)
	# تفاصيل الضلف: إطار داخلي + مقبض لكل ضلفة
	for dz in [-0.20, 0.72]:
		boxm(world, Vector3(W - 0.705, 1.62, dz), Vector3(0.02, 0.86, 0.66), _mat(Color("#7a5c3c")), false)
		boxm(world, Vector3(W - 0.715, 1.62, dz), Vector3(0.01, 0.74, 0.54), _mat(Color("#6b4f32")), false)
		boxm(world, Vector3(W - 0.72, 0.70, dz), Vector3(0.02, 0.60, 0.66), _mat(Color("#7a5c3c")), false)

	# ===== الباب: تحت يمين، بيفتح لجوه =====
	var door_ang := HOME_DOOR_OPEN
	var door_w := 1.08
	var hinge := Vector3(1.42, 1.05, D - 0.05)
	home_door_mi = box(world, hinge + Vector3(door_w * 0.5 * cos(door_ang), 0, -door_w * 0.5 * sin(door_ang)), Vector3(door_w, 2.1, 0.07), Color("#a9743f"), false, false, Vector3(0, door_ang, 0))
	home_door_mi.set_meta("keep", true)   # الباب بيتحرك — ممنوع يندمج في الميش الثابت
	box(world, hinge + Vector3(door_w * 0.88 * cos(door_ang), 0.05, -door_w * 0.88 * sin(door_ang)), Vector3(0.07, 0.07, 0.07), Color("#d8c48a"), false)

	# Stair landing beyond the open apartment door. The transition stays at the threshold.
	box(world, Vector3(1.95, -0.075, D + 0.51), Vector3(1.24, 0.15, 1.30), Color("#716f67"))
	box(world, Vector3(1.95, 1.24, D + 1.08), Vector3(1.42, 2.48, 0.14), Color("#777165"))
	box(world, Vector3(1.36, 1.24, D + 0.57), Vector3(0.13, 2.48, 1.02), Color("#877e6e"), false)
	box(world, Vector3(2.53, 1.24, D + 0.57), Vector3(0.13, 2.48, 1.02), Color("#877e6e"), false)
	box(world, Vector3(1.95, 2.47, D + 0.55), Vector3(1.35, 0.10, 1.18), Color("#91897b"), false)
	for x in [1.40, 2.50]:
		box(world, Vector3(x, 1.04, D + 0.025), Vector3(0.075, 2.08, 0.16), Color("#684d37"), false)
	box(world, Vector3(1.95, 2.08, D + 0.025), Vector3(1.18, 0.09, 0.16), Color("#684d37"), false)

	# ===== تفاصيل =====
	# سجادة وسط الأوضة
	box(world, Vector3(-0.2, 0.012, 0.9), Vector3(2.2, 0.02, 1.6), Color("#b8614f"), false)
	box(world, Vector3(-0.2, 0.022, 0.9), Vector3(1.7, 0.02, 1.15), Color("#d9a05b"), false)
	_picture_frame(Vector3(-W + 0.03, 1.97, 0.21), Vector2(1.62, 0.94), 1.0)
	_picture_frame(Vector3(W - 0.03, 1.78, 0.65), Vector2(1.16, 0.68), -1.0)
	# لمبة السقف
	_ceiling_lamp(Vector3(-0.2, 2.72, 0.4))

	# ===== تفاصيل الغرفة =====
	var curtain_mat := _texmat(_fabric_tex(Color("#8d9aa8")), Color("#ffffff"), 3.0, 0.95)
	boxm(world, Vector3(-2.35, 1.62, -D + 0.16), Vector3(0.36, 1.5, 0.06), curtain_mat, false)
	boxm(world, Vector3(-0.85, 1.62, -D + 0.16), Vector3(0.36, 1.5, 0.06), curtain_mat, false)
	box(world, Vector3(-1.6, 2.4, -D + 0.16), Vector3(2.2, 0.05, 0.05), Color("#6a6258"), false)
	_table_lamp(Vector3(-3.05, 0.52, -1.02), 1.04)
	box(world, Vector3(-3.1, 1.04, -0.46), Vector3(0.05, 0.46, 0.68), Color("#2c343c"), false)
	var scr2 := boxm(world, Vector3(-3.065, 1.04, -0.46), Vector3(0.02, 0.4, 0.62), _texmat(_screen_tex(), Color("#ffffff"), 1.0, 0.35), false)
	var scr2m: StandardMaterial3D = scr2.material_override
	scr2m.emission_enabled = true
	scr2m.emission = Color("#8fd0e8")
	scr2m.emission_energy_multiplier = 0.40
	box(world, Vector3(-3.1, 0.79, -0.46), Vector3(0.14, 0.085, 0.15), Color("#39424a"), false)

	box(world, Vector3(-0.2, 0.34, 0.9), Vector3(0.9, 0.06, 0.6), Color("#8a5f38"))
	box(world, Vector3(-0.55, 0.16, 0.72), Vector3(0.06, 0.32, 0.06), Color("#6f4a2c"), false)
	box(world, Vector3(0.15, 0.16, 0.72), Vector3(0.06, 0.32, 0.06), Color("#6f4a2c"), false)
	box(world, Vector3(-0.55, 0.16, 1.08), Vector3(0.06, 0.32, 0.06), Color("#6f4a2c"), false)
	box(world, Vector3(0.15, 0.16, 1.08), Vector3(0.06, 0.32, 0.06), Color("#6f4a2c"), false)
	_plant(Vector3(-0.42, 0.37, 0.82), 0.5)

	_plant(Vector3(-3.05, 0, 2.6), 1.0)

	# ===== إضاءة مخبوزة (تدرّجات على السطح، مش LightmapGI) =====
	# بقعة الشمس من الشباك على الأرضية بفواصل زي الشباك
	_bake(Vector3(-0.93, 0.01, -2.06), Vector2(1.65, 2.2), _striped_tex(Color(1.0, 0.94, 0.82, 0.55), Color(0.0, 0.0, 0.0, 1.0), 4), 0.42, "up")
	# دفء حوالين لمبة السقف
	_bake(Vector3(-0.2, 0.023, 0.4), Vector2(3.6, 3.6), _radial_tex(Color(1.0, 0.85, 0.62, 0.5), Color(0.0, 0.0, 0.0, 1.0)), 0.32, "up")
	# النور البنفسجي من الشاشة على سطح المكتب
	_bake(Vector3(-2.95, 0.756, -0.41), Vector2(0.91, 0.84), _radial_tex(Color(0.55, 0.3, 0.95, 0.55), Color(0.0, 0.0, 0.0, 1.0)), 0.3, "up")
	# والنور البنفسجي على الحيطة اللي ورا المكتب
	_bake(Vector3(-3.494, 1.16, -0.46), Vector2(1.64, 1.35), _radial_tex(Color(0.5, 0.28, 0.9, 0.5), Color(0.0, 0.0, 0.0, 1.0)), 0.26, "left")
	# تعتيم بسيط تحت السرير والكنبة
	

	# AO مخبوز: تعتيم عند زوايا الحيطة/الأرض وتحت الأثاث
	_contact(Vector3(0, 0.014, -D + 0.22), Vector2(W * 2, 0.42))
	_contact(Vector3(0, 0.014, D - 0.22), Vector2(W * 2, 0.42))
	_contact(Vector3(-W + 0.22, 0.014, 0), Vector2(0.42, D * 2))
	_contact(Vector3(W - 0.22, 0.014, 0), Vector2(0.42, D * 2))
	_contact(Vector3(-2.4, 0.016, -2.15), Vector2(2.2, 1.7))
	_contact(Vector3(-2.95, 0.016, 0.15), Vector2(1.15, 2.2))
	_contact(Vector3(0.0, 0.016, 2.1), Vector2(2.6, 1.1))


# ============ نبات حقيقي ولمبة حقيقية ============
# Fits any replacement sedan GLB to the street: scales by its longest horizontal
# side, turns that side along the street, sits it on the ground and collides to match.
	_merge_static(world, "home")
	_collapse_all(world, "home")
	_optimize_draw(world, "home")
	if OS.has_environment("AUDIT"):
		_audit_overlaps("home")

func _place_car(model: PackedScene, pos: Vector3, target_length: float, tint := Color(0, 0, 0, 0)) -> Node3D:
	var asset := model.instantiate() as Node3D
	world.add_child(asset)
	var bounds := AABB()
	var first := true
	for child in asset.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		var box: AABB = mi.transform * mi.get_aabb()
		var parent := mi.get_parent()
		while parent != null and parent != asset:
			if parent is Node3D:
				box = (parent as Node3D).transform * box
			parent = parent.get_parent()
		bounds = box if first else bounds.merge(box)
		first = false
	if first:
		push_warning("car model has no mesh")
		return
	var long_side: float = maxf(bounds.size.x, bounds.size.z)
	if long_side <= 0.0:
		return
	var yaw: float = 0.0 if bounds.size.x >= bounds.size.z else PI * 0.5
	var s: float = target_length / long_side
	var placed: AABB = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3.ZERO) * bounds
	var center := placed.get_center()
	asset.scale = Vector3.ONE * s
	asset.rotation.y = yaw
	asset.position = Vector3(pos.x - center.x, pos.y - placed.position.y, pos.z - center.z)
	_add_plates(asset, asset)
	_asset_collision(Vector3(pos.x, pos.y + placed.size.y * 0.5, pos.z), placed.size)
	# لون العربية: نسخة من الميتريال بلون مختلف — ملف الموديل نفسه مش بيتلمس
	if tint.a > 0.0:
		for ch in asset.find_children("*", "MeshInstance3D", true, false):
			var mi2 := ch as MeshInstance3D
			if mi2.mesh == null:
				continue
			for si in mi2.mesh.get_surface_count():
				var mm: Material = mi2.mesh.surface_get_material(si)
				if mm is StandardMaterial3D:
					var d := (mm as StandardMaterial3D).duplicate() as StandardMaterial3D
					d.albedo_color = tint
					mi2.set_surface_override_material(si, d)
	return asset

func _place_asset(model: PackedScene, pos: Vector3, dims_scale: Vector3, yaw_radians: float) -> void:
	if model == null:
		return
	var asset := model.instantiate() as Node3D
	if asset == null:
		return
	asset.position = pos
	asset.scale = dims_scale
	asset.rotation.y = yaw_radians
	world.add_child(asset)

# ===== دمج الـstatic meshes: كل ميشين بنفس الماتيريال يبقوا ميش واحد =====
func _mat_key(m: Material) -> String:
	if m == null:
		return "none"
	if not (m is StandardMaterial3D):
		return str(m.get_instance_id())
	var sm: StandardMaterial3D = m
	var tex_id := "0"
	if sm.albedo_texture != null:
		tex_id = str(sm.albedo_texture.get_instance_id())
	# مهم: uv1_scale واللون مش جزء من المفتاح للماتيريالات المتكسترة —
	# الـUV واللون بيتحسبوا في الفيرتكس وقت الدمج، والماتيريال الناتج بيستخدم vertex colors
	if sm.albedo_texture != null:
		return "T|%s|%.2f|%.2f|%d" % [tex_id, sm.roughness, sm.metallic, sm.shading_mode]
	return "%s|%s|%.2f|%.2f|%d" % [
		str(sm.albedo_color), tex_id, sm.roughness, sm.metallic, sm.shading_mode]

func _merge_static(root: Node3D, tag := "") -> int:
	if root == null:
		return 0
	var groups := {}
	var cand: Array = []
	var stack: Array = [root]
	while stack.size() > 0:
		var nn = stack.pop_back()
		for c in nn.get_children():
			if c is MeshInstance3D:
				cand.append(c)
			elif c is Node3D:
				if c.has_meta("dynamic") or c.get_script() != null:
					continue
				stack.append(c)
	for c in cand:
		if c.mesh == null:
			continue
		if c.has_meta("keep"):
			continue
		if c.skin != null:
			continue
		if c.get_script() != null:
			continue
		var mat: Material = c.material_override
		if mat == null and c.mesh.get_surface_count() > 0:
			mat = c.mesh.surface_get_material(0)
		if mat == null:
			continue
		if mat is StandardMaterial3D:
			var sm: StandardMaterial3D = mat
			# المتيريالات اللي بتتعدل بعد الإنشاء (شاشات/إضاءة/شفافية) مش بتندمج
			if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.emission_enabled:
				continue
		if c.mesh.get_surface_count() != 1:
			continue
		# تقسيم مكاني: بندمج في شرايح ٢٠م بدل ميش واحد للشارع كله،
		# عشان المحرك يقدر يستبعد الشرايح البعيدة من باص الظل.
		var gp: Vector3 = c.global_position
		var bucket := "%d_%d" % [int(floor(gp.x / 20.0)), int(floor(gp.z / 20.0))]
		var key := _mat_key(mat) + "|" + bucket
		if not groups.has(key):
			groups[key] = []
		groups[key].append(c)
	var before := 0
	var after := 0
	var flat: Array = []
	var flat_before := 0
	for key in groups:
		var items: Array = groups[key]
		before += items.size()
		var m0: Material = items[0].material_override
		if m0 == null:
			m0 = items[0].mesh.surface_get_material(0)
		var uses_vcol := m0 is StandardMaterial3D and (m0 as StandardMaterial3D).vertex_color_use_as_albedo
		var is_flat := m0 is StandardMaterial3D and (m0 as StandardMaterial3D).albedo_texture == null and not uses_vcol
		if uses_vcol:
			after += items.size()
			continue
		if is_flat and items.size() >= 1:
			for it in items:
				flat.append(it)
			flat_before += items.size()
			continue
		if items.size() < 2:
			after += items.size()
			continue
		var base_mat: Material = items[0].material_override
		if base_mat == null:
			base_mat = items[0].mesh.surface_get_material(0)
		var mesh: ArrayMesh = _build_vcol_mesh(items, root.global_transform.affine_inverse(), true)
		if mesh == null:
			after += items.size()
			continue
		var mat2: Material = base_mat.duplicate()
		if mat2 is StandardMaterial3D:
			var sm3: StandardMaterial3D = mat2
			sm3.uv1_scale = Vector3.ONE
			sm3.uv1_offset = Vector3.ZERO
			if sm3.albedo_texture != null:
				# اللون بقى في الفيرتكس، فالماتيريال أبيض × التكستشر × لون الفيرتكس
				sm3.vertex_color_use_as_albedo = true
				# مهم: من غير كده ألوان الفيرتكس بتتحسب linear فتطلع أفتح من الأصل
				sm3.vertex_color_is_srgb = true
				sm3.albedo_color = Color(1, 1, 1)
		mesh.surface_set_material(0, mat2)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = mat2
		node.cast_shadow = items[0].cast_shadow
		root.add_child(node)
		for mi in items:
			mi.queue_free()
		after += 1
	# دمج كل الألوان المسطحة في ميش واحد بألوان فيرتكس
	if flat.size() >= 2:
		var vm := _build_vcol_mesh(flat, root.global_transform.affine_inverse())
		if vm != null:
			var vn := MeshInstance3D.new()
			vn.mesh = vm
			vn.material_override = _vcol_mat()
			vn.cast_shadow = flat[0].cast_shadow
			root.add_child(vn)
			for it in flat:
				it.queue_free()
			after += 1
		else:
			after += flat.size()
	else:
		after += flat.size()
	if tag != "":
		_log("MERGE %s: %d mesh -> %d (flat merged=%d)" % [tag, before, after, flat_before])
	return before - after

# ===== دمج أبناء أي Node3D (عربيات/مجسمات مركبة) في ميش واحد بألوان فيرتكس =====
var _vcol_mat_cache: StandardMaterial3D = null
func _vcol_mat() -> StandardMaterial3D:
	if _vcol_mat_cache == null:
		_vcol_mat_cache = StandardMaterial3D.new()
		_vcol_mat_cache.vertex_color_use_as_albedo = true
		_vcol_mat_cache.roughness = 0.82
		_vcol_mat_cache.metallic = 0.0
	return _vcol_mat_cache

func _build_vcol_mesh(items: Array, inv: Transform3D, bake_uv := false) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for mi in items:
		var arr: Array = mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var idc: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var xf: Transform3D = inv * mi.global_transform
		var col := Color(1, 1, 1)
		if mi.material_override is StandardMaterial3D:
			col = (mi.material_override as StandardMaterial3D).albedo_color
		var srccol: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var usc := Vector3.ONE
		var uoff := Vector3.ZERO
		if bake_uv and mi.material_override is StandardMaterial3D:
			var sm2: StandardMaterial3D = mi.material_override
			usc = sm2.uv1_scale
			uoff = sm2.uv1_offset
		var base := verts.size()
		for i in v.size():
			verts.append(xf * v[i])
			norms.append((xf.basis * nrm[i]).normalized() if nrm.size() > i else Vector3.UP)
			if bake_uv:
				var u2: Vector2 = uv[i] if uv.size() > i else Vector2.ZERO
				uvs.append(Vector2(u2.x * usc.x + uoff.x, u2.y * usc.y + uoff.y))
			else:
				uvs.append(uv[i] if uv.size() > i else Vector2.ZERO)
			cols.append(srccol[i] if srccol.size() > i else col)
		if idc.size() > 0:
			for i in idc:
				idx.append(base + i)
		else:
			for i in v.size():
				idx.append(base + i)
	if verts.size() == 0:
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _collapse_node(node: Node3D, tag := "") -> int:
	var items: Array = []
	var stack: Array = [node]
	while stack.size() > 0:
		var n = stack.pop_back()
		for c in n.get_children():
			if c is MeshInstance3D and c.mesh != null:
				if c.skin != null:
					continue
				if c.mesh.get_surface_count() != 1:
					continue
				var mat: Material = c.material_override
				if mat is StandardMaterial3D:
					var sm: StandardMaterial3D = mat
					if sm.albedo_texture != null or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.emission_enabled:
						continue
				elif mat != null:
					continue
				items.append(c)
			elif c is Node3D:
				stack.append(c)
	if items.size() < 2:
		return 0
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var inv: Transform3D = node.global_transform.affine_inverse()
	for mi in items:
		var arr: Array = mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var idc: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var xf: Transform3D = inv * mi.global_transform
		var col := Color(1, 1, 1)
		if mi.material_override is StandardMaterial3D:
			col = (mi.material_override as StandardMaterial3D).albedo_color
		var srccol: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var base := verts.size()
		for i in v.size():
			verts.append(xf * v[i])
			norms.append((xf.basis * nrm[i]).normalized() if nrm.size() > i else Vector3.UP)
			uvs.append(uv[i] if uv.size() > i else Vector2.ZERO)
			cols.append(srccol[i] if srccol.size() > i else col)
		if idc.size() > 0:
			for i in idc:
				idx.append(base + i)
		else:
			for i in v.size():
				idx.append(base + i)
	if verts.size() == 0:
		return 0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node_mi := MeshInstance3D.new()
	node_mi.mesh = mesh
	node_mi.material_override = _vcol_mat()
	node.add_child(node_mi)
	for mi in items:
		mi.queue_free()
	if tag != "":
		_log("COLLAPSE %s %s: %d -> 1" % [tag, node.name, items.size()])
	return items.size() - 1

func _collapse_all(root: Node3D, tag := "") -> int:
	var saved := 0
	for c in root.get_children():
		if c is Node3D and not (c is MeshInstance3D):
			if c.get_script() != null:
				# حاوية بسكربت (الترافيك): منلمسش الحاوية، بس كل عربية جواها لوحدها
				for v in c.get_children():
					if v is Node3D and not (v is MeshInstance3D):
						saved += _collapse_node(v, tag)
			else:
				saved += _collapse_node(c, tag)
	if tag != "":
		_log("COLLAPSE %s total saved=%d" % [tag, saved])
	return saved

# ===== تحسينات الرسم: ظل على الحاجات الكبيرة بس + مدى رؤية للمباني البعيدة =====
func _optimize_draw(root: Node3D, tag := "") -> void:
	if root == null:
		return
	var opt := OS.get_environment("OPT")
	var do_shadow := opt.findn("shadow") >= 0 or opt == ""
	var do_range := opt.findn("range") >= 0 or opt == ""
	var shadows_off := 0
	var ranged := 0
	for c in root.get_children():
		if not (c is MeshInstance3D) or c.mesh == null:
			continue
		var ab: AABB = c.mesh.get_aabb()
		var sz: Vector3 = ab.size
		if do_shadow:
			# الظل للمجسمات الكبيرة القريبة بس: كل ظل = باس رسم كامل زيادة
			var near_origin: bool = c.global_transform.origin.length() < 25.0
			if maxf(sz.x, maxf(sz.y, sz.z)) < 2.0 or not near_origin:
				c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				shadows_off += 1
		if do_range:
			var gx: float = c.global_transform.origin.x
			if absf(gx) > 38.0:
				c.visibility_range_end = 48.0
				c.visibility_range_end_margin = 6.0
				c.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				ranged += 1
	if tag != "":
		_log("OPT %s: shadows_off=%d ranged=%d" % [tag, shadows_off, ranged])

func _asset_collision(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	world.add_child(body)

func _bevel(target: MeshInstance3D, model: PackedScene) -> void:
	if target == null or model == null:
		return
	var node := model.instantiate()
	var mesh_node := node as MeshInstance3D
	if not mesh_node:
		var meshes := node.find_children("*", "MeshInstance3D", true, false)
		if not meshes.is_empty():
			mesh_node = meshes[0] as MeshInstance3D
	if mesh_node and mesh_node.mesh:
		target.mesh = mesh_node.mesh
	node.free()

func _picture_frame(pos: Vector3, dims: Vector2, side: float) -> void:
	box(world, pos, Vector3(0.045, dims.y, dims.x), Color("#39434a"), false)
	box(world, pos + Vector3(0.027 * side, 0, 0), Vector3(0.014, dims.y - 0.06, dims.x - 0.06), Color("#d3c6ae"), false)
	var print_mesh := QuadMesh.new()
	print_mesh.size = dims - Vector2(0.17, 0.13)
	var art := MeshInstance3D.new()
	art.mesh = print_mesh
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("#17352a")
	paper.roughness = 1.0
	paper.metallic_specular = 0.0
	art.material_override = paper
	art.rotation.y = side * PI / 2.0
	art.position = pos + Vector3(0.036 * side, 0, 0)
	world.add_child(art)
	# خطوط ذهبية: آية قرآنية بإطار
	var gold := Color("#d8b868")
	var n_lines := 3
	for li in n_lines:
		var ly: float = pos.y + dims.y * 0.5 - 0.22 - li * 0.22
		box(world, Vector3(pos.x + 0.045 * side, ly, pos.z), Vector3(0.012, 0.06, dims.x * (0.72 - 0.12 * li)), gold, false)
	box(world, Vector3(pos.x + 0.045 * side, pos.y + dims.y * 0.5 - 0.10, pos.z), Vector3(0.012, 0.03, dims.x * 0.86), gold, false)
	box(world, Vector3(pos.x + 0.045 * side, pos.y - dims.y * 0.5 + 0.10, pos.z), Vector3(0.012, 0.03, dims.x * 0.86), gold, false)

func _plant(pos: Vector3, sc := 1.0) -> void:
	var pot := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.17 * sc
	cm.bottom_radius = 0.12 * sc
	cm.height = 0.26 * sc
	pot.mesh = cm
	pot.material_override = _mat(Color("#a9613a"))
	pot.position = pos + Vector3(0, 0.13 * sc, 0)
	world.add_child(pot)
	var soil := MeshInstance3D.new()
	var sm2 := CylinderMesh.new()
	sm2.top_radius = 0.15 * sc
	sm2.bottom_radius = 0.15 * sc
	sm2.height = 0.04 * sc
	soil.mesh = sm2
	soil.material_override = _mat(Color("#3b2b20"))
	soil.position = pos + Vector3(0, 0.25 * sc, 0)
	world.add_child(soil)
	var stem := MeshInstance3D.new()
	var stm := CylinderMesh.new()
	stm.top_radius = 0.015 * sc
	stm.bottom_radius = 0.022 * sc
	stm.height = 0.24 * sc
	stem.mesh = stm
	stem.material_override = _mat(Color("#3f6b3a"))
	stem.position = pos + Vector3(0, 0.38 * sc, 0)
	world.add_child(stem)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf_mat.roughness = 1.0
	leaf_mat.vertex_color_use_as_albedo = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var ang := float(i) * 2.39996
		var dir := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-dir.z, 0, dir.x)
		var base := Vector3(0, 0.30 + 0.020 * i, 0)
		var span := 0.18 + 0.035 * (i % 3)
		var mid := base + dir * span * 0.54 + Vector3.UP * (0.095 + i * 0.011)
		var tip := base + dir * span + Vector3.UP * (0.15 + i * 0.011)
		var rim_a := mid + side * 0.047 - Vector3.UP * 0.012
		var rim_b := mid - side * 0.047 - Vector3.UP * 0.012
		for k in 2:
			st.set_color(Color("#54784e") if k == 0 else Color("#386244"))
			var rim := rim_a if k == 0 else rim_b
			for v in [base, rim, mid, mid, rim, tip]:
				st.add_vertex(v * sc)
	st.generate_normals()
	var leaves := MeshInstance3D.new()
	leaves.mesh = st.commit()
	leaves.material_override = leaf_mat
	leaves.position = pos
	world.add_child(leaves)

func _table_lamp(pos: Vector3, sc := 1.0) -> void:
	var base := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.08 * sc
	bc.bottom_radius = 0.1 * sc
	bc.height = 0.04 * sc
	base.mesh = bc
	base.material_override = _mat(Color("#3a3f42"), false, "metal")
	base.position = pos + Vector3(0, 0.02 * sc, 0)
	world.add_child(base)
	var pole := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 0.012 * sc
	pc.bottom_radius = 0.012 * sc
	pc.height = 0.24 * sc
	pole.mesh = pc
	pole.material_override = _mat(Color("#4a5054"), false, "metal")
	pole.position = pos + Vector3(0, 0.15 * sc, 0)
	world.add_child(pole)
	var shade := MeshInstance3D.new()
	var shc := CylinderMesh.new()
	shc.top_radius = 0.06 * sc
	shc.bottom_radius = 0.13 * sc
	shc.height = 0.13 * sc
	shade.mesh = shc
	shade.material_override = _mat(Color("#f0e2c4"), false, "ceramic")
	shade.position = pos + Vector3(0, 0.32 * sc, 0)
	world.add_child(shade)
	var bulb := MeshInstance3D.new()
	var bs := _sm()
	bs.radius = 0.04 * sc
	bs.height = 0.08 * sc
	bulb.mesh = bs
	bulb.material_override = _mat(Color("#fff2cc"), true)
	bulb.position = pos + Vector3(0, 0.27 * sc, 0)
	world.add_child(bulb)

func _ceiling_lamp(pos: Vector3) -> void:
	var plate := MeshInstance3D.new()
	var pcm := CylinderMesh.new()
	pcm.top_radius = 0.14
	pcm.bottom_radius = 0.2
	pcm.height = 0.08
	plate.mesh = pcm
	plate.material_override = _mat(Color("#e8e2d6"))
	plate.position = pos + Vector3(0, 0.04, 0)
	world.add_child(plate)
	var bulb := MeshInstance3D.new()
	var bs := _sm()
	bs.radius = 0.09
	bs.height = 0.18
	bulb.mesh = bs
	bulb.material_override = _mat(Color("#fff4d6"), true)
	bulb.position = pos + Vector3(0, -0.06, 0)
	world.add_child(bulb)

func _contact(p: Vector3, size: Vector2, strength := 0.34) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size.x, size.y)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.14, 0.13, 0.12, strength)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)

# ============ تفاصيل الشارع: حياة مش مباني ============
func _street_props() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ac := Color("#c8ccd0")
	var ac_dark := Color("#9aa0a6")
	var metal := Color("#8b9096")
	var rust := Color("#7a5236")
	var cream := Color("#e6dfcd")
	# شبابيك وبلكونات على كل واجهة
	var glass := Color("#5f7d8a")
	var frame := Color("#d8d2c4")
	var rail := Color("#4a4f54")
	var fx := -14.0
	while fx < 66.0:
		for fy in [3.05, 5.35]:
			if (int(fx) + int(fy)) % 3 == 0:
				continue
			_det_box(st, Vector3(fx, fy, -4.30), Vector3(1.00, 1.25, 0.06), glass)
			_det_box(st, Vector3(fx, fy, -4.36), Vector3(1.10, 0.08, 0.05), frame)
			_det_box(st, Vector3(fx, fy + 0.66, -4.36), Vector3(1.10, 0.08, 0.05), frame)
			_det_box(st, Vector3(fx, fy, -4.36), Vector3(0.06, 1.25, 0.05), frame)
		if int(fx) % 9 == 0:
			_det_box(st, Vector3(fx, 2.35, -3.95), Vector3(2.0, 0.10, 0.80), Color("#b8b2a2"))
			for k in 6:
				_det_box(st, Vector3(fx - 0.9 + k * 0.36, 2.62, -3.60), Vector3(0.04, 0.46, 0.04), rail)
			_det_box(st, Vector3(fx, 2.86, -3.60), Vector3(2.0, 0.05, 0.05), rail)
		fx += 3.2
	# تكييفات على وش المباني
	for ax in [1.5, 7.4, 14.6, 21.2, 27.6, 34.4, 41.0, 47.8, 55.2, 60.4]:
		var ay: float = 3.15 if int(ax) % 2 == 0 else 3.75
		_det_box(st, Vector3(ax, ay, -4.28), Vector3(0.86, 0.52, 0.36), ac)
		for g in 3:
			_det_box(st, Vector3(ax, ay - 0.16 + g * 0.16, -4.10), Vector3(0.78, 0.05, 0.03), ac_dark)
		_det_box(st, Vector3(ax, ay - 0.30, -4.16), Vector3(0.16, 0.10, 0.10), rust)
	# أطباق دش على البلكونات
	for dx in [4.6, 12.2, 25.4, 39.6, 50.8]:
		_det_box(st, Vector3(dx, 4.35, -4.18), Vector3(0.62, 0.62, 0.10), Color("#d8d4c8"))
		_det_box(st, Vector3(dx + 0.28, 4.05, -4.18), Vector3(0.06, 0.42, 0.06), metal)
	# حبال غسيل وهدم معلقة
	for lx in [-2.0, 9.5, 18.0, 33.0, 45.0]:
		_det_box(st, Vector3(lx, 4.75, -3.95), Vector3(3.2, 0.03, 0.03), Color("#cfc6b2"))
		for k in 4:
			var cols := [Color("#d8e2ea"), Color("#c86a5a"), Color("#e8d8a0"), Color("#8aa8c0")]
			_det_box(st, Vector3(lx - 1.2 + k * 0.8, 4.50, -3.95), Vector3(0.44, 0.46, 0.04), cols[k % 4])
	# أسلاك كهربا بين العمودين
	for wx in [-8.0, 6.0, 20.0, 34.0, 48.0]:
		_det_box(st, Vector3(wx + 7.0, 5.55, -2.85), Vector3(14.0, 0.04, 0.04), Color("#2a2a2c"))
		_det_box(st, Vector3(wx + 7.0, 5.25, -2.85), Vector3(14.0, 0.03, 0.03), Color("#2a2a2c"))
	# عمود نور + علبة كهربا
	for px in [-8.0, 6.0, 20.0, 34.0, 48.0, 62.0]:
		_det_box(st, Vector3(px, 2.9, -2.85), Vector3(0.16, 5.8, 0.16), Color("#6f7479"))
		_det_box(st, Vector3(px, 5.85, -2.65), Vector3(0.10, 0.10, 0.60), Color("#6f7479"))
		_det_box(st, Vector3(px, 5.78, -2.35), Vector3(0.34, 0.14, 0.34), Color("#f2e8c8"))
		_det_box(st, Vector3(px, 1.25, -2.72), Vector3(0.34, 0.50, 0.20), Color("#5f6468"))
	# كشك على الرصيف — بسيط من غير لوح ولا مربعات ملوّنة
	_det_box(st, Vector3(11.6, 1.15, -2.9), Vector3(1.9, 2.3, 1.3), Color("#3f6b58"))
	_det_box(st, Vector3(11.6, 0.95, -2.20), Vector3(1.7, 0.10, 0.34), cream)
	_det_box(st, Vector3(11.6, 2.45, -2.9), Vector3(2.1, 0.18, 1.5), Color("#b8412f"))
	# كارو على جنب
	_det_box(st, Vector3(17.4, 0.72, -3.0), Vector3(2.3, 0.12, 1.2), Color("#8d6a44"))
	_det_box(st, Vector3(17.4, 0.95, -3.55), Vector3(2.3, 0.42, 0.10), Color("#7a5533"))
	for cx in [16.4, 18.4]:
		_det_box(st, Vector3(cx, 0.34, -3.0), Vector3(0.52, 0.52, 0.16), Color("#2b2b2e"))
	_det_box(st, Vector3(16.2, 0.85, -2.6), Vector3(0.10, 0.10, 1.6), Color("#7a5533"))
	_det_box(st, Vector3(18.6, 0.95, -3.0), Vector3(0.9, 0.30, 0.9), Color("#6b8a4f"))
	# زبالة في الركنة
	_det_box(st, Vector3(-2.6, 0.61, -3.2), Vector3(0.62, 1.10, 0.62), Color("#3f5a4a"))
	_det_box(st, Vector3(-2.6, 1.18, -3.2), Vector3(0.70, 0.08, 0.70), Color("#2f453a"))
	# كراتين جنب الزبالة: كانت ألوان فاتحة مسطحة وباينة زي placeholders، وقاعدتها جوه الرصيف
	_det_box(st, Vector3(-3.3, 0.34, -3.3), Vector3(0.50, 0.56, 0.44), Color("#a9713f"))
	_det_box(st, Vector3(-1.9, 0.28, -3.35), Vector3(0.42, 0.44, 0.40), Color("#8d5f36"))
	_det_box(st, Vector3(-3.1, 0.22, -2.9), Vector3(0.34, 0.32, 0.30), Color("#6f6a5e"))
	# بلاط مكسور وتراب على الرصيف
	for tx in range(-10, 64, 5):
		_det_box(st, Vector3(float(tx) + 0.6, 0.045, -2.2), Vector3(0.9, 0.02, 0.7), Color("#8d8776"))
		_det_box(st, Vector3(float(tx) - 1.4, 0.042, -2.6), Vector3(0.7, 0.02, 0.5), Color("#9a9484"))
	for dx2 in [-6.0, 3.0, 13.0, 23.0, 36.0, 50.0]:
		_det_box(st, Vector3(dx2, 0.05, -2.0), Vector3(1.6, 0.02, 1.0), Color("#a89a80"))
	# خطوط دهان باهتة على الأسفلت
	for lx2 in range(-40, 70, 8):
		_det_box(st, Vector3(float(lx2), 0.10, 1.2), Vector3(2.6, 0.02, 0.14), Color("#c8c2ae"))
		_det_box(st, Vector3(float(lx2) + 4.0, 0.10, 1.2), Vector3(2.6, 0.02, 0.14), Color("#c8c2ae"))
	# مطبات: قاعدة أسفلت + حرف مشطوف + شرايط صفرا وسودا — كانت لوح غامق مسطّح وبيبان كخرم في الأسفلت
	for bx2 in [8.0, 26.0, 44.0]:
		_det_box(st, Vector3(bx2, 0.095, 3.4), Vector3(4.0, 0.07, 1.70), Color("#6d6c67"))
		_det_box(st, Vector3(bx2, 0.145, 3.4), Vector3(3.62, 0.05, 1.34), Color("#787670"))
		_det_box(st, Vector3(bx2, 0.178, 3.4), Vector3(3.10, 0.03, 1.06), Color("#82807a"))
		for si in 5:
			var sc2 := Color("#d9b23c") if si % 2 == 0 else Color("#2c2b28")
			_det_box(st, Vector3(bx2 - 1.48 + float(si) * 0.74, 0.192, 3.4), Vector3(0.44, 0.02, 1.02), sc2)
	# كراتين وصناديق عند المحلات
	for kx in [9.0, 22.6, 30.2, 43.0]:
		_det_box(st, Vector3(kx, 0.26, -3.5), Vector3(0.6, 0.52, 0.5), Color("#a9713f"))
		_det_box(st, Vector3(kx + 0.5, 0.18, -3.4), Vector3(0.5, 0.36, 0.44), Color("#8d5f36"))
	# حنفية على الحيطة وجردل
	_det_box(st, Vector3(13.2, 0.85, -4.30), Vector3(0.10, 0.10, 0.22), metal)
	_det_box(st, Vector3(13.2, 0.60, -4.18), Vector3(0.42, 0.60, 0.42), Color("#3f6b8a"))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _detail_mat()
	world.add_child(mi)

func _build_bus_stops() -> void:
	for bs in BUS_STOPS:
		var bp: Vector3 = bs["pos"]
		var bz: float = bp.z - 0.6
		box(world, Vector3(bp.x, 1.35, bz), Vector3(0.09, 2.7, 0.09), Color("#5d6a72"))
		box(world, Vector3(bp.x, 2.62, bz + 0.12), Vector3(0.9, 0.42, 0.06), Color("#1b2a4a"))
		box(world, Vector3(bp.x, 2.62, bz + 0.16), Vector3(0.96, 0.48, 0.03), Color("#ffc940"), false)
		var bl := Label3D.new()
		bl.text = "أتوبيس"
		bl.font = font_b
		bl.font_size = 64
		bl.pixel_size = 0.0042
		bl.width = 0
		bl.modulate = Color("#ffc940")
		bl.position = Vector3(bp.x, 2.62, bz + 0.20)
		world.add_child(bl)
		box(world, Vector3(bp.x + 1.0, 0.42, bz), Vector3(1.6, 0.08, 0.42), Color("#8a6a4a"))
		box(world, Vector3(bp.x + 0.35, 0.22, bz), Vector3(0.08, 0.44, 0.36), Color("#5d6a72"), false)
		box(world, Vector3(bp.x + 1.65, 0.22, bz), Vector3(0.08, 0.44, 0.36), Color("#5d6a72"), false)

func _build_company_buildings() -> void:
	var plaster := _street_surface(load("res://assets/street/plaster.png"), 0.50, 0.9)
	var glass := _texmat(load("res://assets/street/glass.png"), Color.WHITE, 1.0, 0.09, 0.35)
	glass.metallic_specular = 0.0
	# زجاج فاتح من غير تكستشر: تكستشر الزجاج في الشارع غامق وبيخلي الواجهة كتلة كحلي
	var shop_glass := StandardMaterial3D.new()
	shop_glass.albedo_color = Color(0.80, 0.88, 0.94)
	shop_glass.roughness = 0.10
	shop_glass.metallic = 0.22
	shop_glass.metallic_specular = 0.7
	for c in COMPANIES:
		var cid := String(c["id"])
		if cid == "technova":
			continue
		if not COMPANY_PLACES.has(cid):
			continue
		var pl: Dictionary = COMPANY_PLACES[cid]
		_build_company_facade(c, pl["pos"], float(pl["yaw"]), plaster, glass, shop_glass)

# واجهة شركة واحدة في أي مكان وأي اتجاه.
# pos = نقطة الأرض عند باب الشركة، yaw = اتجاه الواجهة (0 = الواجهة ناحية +z، زي الشارع الرئيسي).
func _build_company_facade(c: Dictionary, pos: Vector3, yaw: float, plaster: Material, glass: Material, shop_glass: Material) -> void:
	var node := Node3D.new()
	var fwd := Vector3(0, 0, 1).rotated(Vector3.UP, yaw)
	node.position = Vector3(pos.x, 0.0, pos.z) - fwd * 2.70
	node.rotation.y = yaw
	world.add_child(node)
	# ٥ أشكال واجهة مختلفة عشان الصف ميبقاش كوبي-بيست
	var vi: int = (int(round(pos.x)) / 12 + (2 if yaw > 0.1 else 0)) % 5
	var floors: int = [3, 4, 2, 3, 4][vi]
	var bw: float = [8.0, 7.0, 9.5, 9.5, 8.0][vi]
	var tone: Color = [Color(0.80, 0.78, 0.72), Color(0.72, 0.73, 0.74), Color(0.72, 0.55, 0.45), Color(0.84, 0.77, 0.62), Color(0.78, 0.76, 0.70)][vi]
	var double_door: bool = vi == 2
	var wide_shop: bool = vi == 3
	var h: float = 3.6 + float(floors) * 2.7
	var tint := Color(String(c["col"])).darkened(0.35)
	var wall := plaster.duplicate() as StandardMaterial3D
	wall.albedo_color = tone.lerp(tint, 0.18)
	boxm(node, Vector3(0, h * 0.5, 0), Vector3(bw, h, 4.2), wall)
	box(node, Vector3(0, h + 0.15, 0), Vector3(bw + 0.2, 0.3, 4.4), Color("#c9c1ae"), false)
	# واجهة زجاج
	boxm(node, Vector3(0, 4.3, 2.14), Vector3(bw - 0.4, h - 3.0, 0.1), glass, false)
	for gy in floors:
		box(node, Vector3(0, 1.6 + float(gy) * 2.7, 2.20), Vector3(bw - 0.4, 0.1, 0.06), Color("#cfdbe0"), false)
	var cols: int = 4 if bw > 9.0 else 3
	for gx in cols - 1:
		var gxp: float = -bw * 0.5 + 0.4 + float(gx + 1) * ((bw - 0.8) / float(cols))
		box(node, Vector3(gxp, 4.3 + float(floors - 3) * 1.35, 2.20), Vector3(0.1, h - 3.0, 0.06), Color("#cfdbe0"), false)
	# واجهة محل زجاج في الدور الأرضي (يمين وشمال الباب)
	var shop_off: float = bw * 0.5 - 1.45
	var shop_w: float = 2.6 if not wide_shop else 3.4
	for side_x in [-shop_off, shop_off]:
		boxm(node, Vector3(side_x, 1.55, 2.18), Vector3(shop_w, 2.1, 0.08), shop_glass, false)
		box(node, Vector3(side_x, 0.46, 2.20), Vector3(shop_w + 0.1, 0.18, 0.14), Color("#3a4249"), false)
		box(node, Vector3(side_x, 2.62, 2.20), Vector3(shop_w + 0.1, 0.16, 0.14), Color("#3a4249"), false)
		box(node, Vector3(side_x, 1.55, 2.20), Vector3(0.1, 2.1, 0.1), Color("#3a4249"), false)
	# مدخل: باب غامق (أو بابين) + رصيف
	if double_door:
		for dx in [-1.15, 1.15]:
			box(node, Vector3(dx, 1.25, 2.26), Vector3(1.9, 2.5, 0.16), Color("#243039"))
			box(node, Vector3(dx - 0.4, 1.2, 2.34), Vector3(0.1, 2.3, 0.06), Color("#8a939c"), false)
	else:
		box(node, Vector3(0, 1.25, 2.26), Vector3(2.2, 2.5, 0.16), Color("#243039"))
		box(node, Vector3(-0.45, 1.2, 2.34), Vector3(0.1, 2.3, 0.06), Color("#8a939c"), false)
	box(node, Vector3(0, 0.06, 2.85), Vector3(bw * 0.5, 0.12, 1.2), Color("#8f8574"), false)
	# مظلة بسماكة وعمق وستارة قدام — متغطية على عرض المدخل كله
	var awn_w: float = bw - 1.0
	var awn := box(node, Vector3(0, 3.02, 2.42), Vector3(awn_w, 0.20, 0.70), Color(String(c["col"])).darkened(0.30))
	awn.rotation.x = -0.14
	box(node, Vector3(0, 2.88, 2.22), Vector3(awn_w, 0.10, 0.55), Color(0, 0, 0, 0.5), false)
	box(node, Vector3(0, 2.80, 2.78), Vector3(awn_w, 0.26, 0.10), Color(String(c["col"])).darkened(0.45), false)
	# لافتة على وش المبنى فوق الباب
	box(node, Vector3(0, 3.95, 2.27), Vector3(4.5, 1.1, 0.18), Color("#1b2a4a"))
	box(node, Vector3(0, 3.95, 2.16), Vector3(4.64, 1.22, 0.06), Color("#0d1526"), false)
	box(node, Vector3(0, 3.36, 2.26), Vector3(4.5, 0.10, 0.12), Color(0, 0, 0, 0.45), false)
	var ar := Label3D.new()
	ar.text = String(c["name"])
	ar.font = font_b
	ar.font_size = 96
	ar.pixel_size = 0.0062
	ar.width = 0
	ar.modulate = Color("#ffc940")
	ar.position = Vector3(0, 4.16, 2.39)
	node.add_child(ar)
	var en := Label3D.new()
	en.text = String(c["en"])
	en.font = font_r
	en.font_size = 56
	en.pixel_size = 0.0052
	en.width = 0
	en.modulate = Color("#e8eef8")
	en.position = Vector3(0, 3.68, 2.39)
	node.add_child(en)
	# علامة تعامل ذهبية فوق الباب
	var mark := MeshInstance3D.new()
	var ms := _sm()
	ms.radius = 0.11
	ms.height = 0.22
	mark.mesh = ms
	mark.material_override = _mat(Color("#ffc940"), true)
	mark.position = Vector3(0, 2.95, 2.65)
	node.add_child(mark)
	# تصادم: مربع محوره الشارع، بمقاسات مبدّلة لو المبنى متلفّف ٩٠°
	var along_x: bool = absf(sin(yaw)) < 0.5
	var csize := Vector3(bw, h, 4.2) if along_x else Vector3(4.2, h, bw)
	_asset_collision(node.position + Vector3(0, h * 0.5, 0), csize)

# حدود العالم: اللاعب ما يطلعش براها ولا يقع تحت الأرض بأي طريقة
const WORLD_MIN := Vector2(-120.0, -70.0)
const WORLD_MAX := Vector2(178.0, 24.0)

func _build_world_bounds() -> void:
	var cx: float = (WORLD_MIN.x + WORLD_MAX.x) * 0.5
	var cz: float = (WORLD_MIN.y + WORLD_MAX.y) * 0.5
	var sx: float = WORLD_MAX.x - WORLD_MIN.x
	var sz: float = WORLD_MAX.y - WORLD_MIN.y
	# أرض صلبة تحت الخريطة كلها (مفيش حتة يقع منها)
	_asset_collision(Vector3(cx, -1.1, cz), Vector3(sx + 8.0, 1.6, sz + 8.0))
	# أربع حواجز غير مرئية على الحدود
	_asset_collision(Vector3(WORLD_MIN.x - 0.4, 5.0, cz), Vector3(0.8, 12.0, sz + 6.0))
	_asset_collision(Vector3(WORLD_MAX.x + 0.4, 5.0, cz), Vector3(0.8, 12.0, sz + 6.0))
	_asset_collision(Vector3(cx, 5.0, WORLD_MIN.y - 0.4), Vector3(sx + 6.0, 12.0, 0.8))
	_asset_collision(Vector3(cx, 5.0, WORLD_MAX.y + 0.4), Vector3(sx + 6.0, 12.0, 0.8))

var _move_vel := Vector3.ZERO   # سرعة المشي الممهّدة
var _safe_pos := Vector3(0.0, 0.86, 2.0)
var _safe_timer := 0.0
var _rescue_cd := 0.0

# حماية تلقائية: لو اللاعب طلع بره الحدود أو وقع تحت الأرض → يرجعه لآخر مكان آمن
func _world_safety(delta: float) -> void:
	if player == null:
		return
	if _rescue_cd > 0.0:
		_rescue_cd = maxf(0.0, _rescue_cd - delta)
	var p := player.global_position
	var inside: bool = p.x > WORLD_MIN.x + 1.0 and p.x < WORLD_MAX.x - 1.0 and p.z > WORLD_MIN.y + 1.0 and p.z < WORLD_MAX.y - 1.0
	var bad: bool = p.y < -1.2 or p.y > 60.0 or not inside
	if bad and _rescue_cd <= 0.0:
		player.global_position = _safe_pos
		player.velocity = Vector3.ZERO
		if driving and vehicle != null and is_instance_valid(vehicle):
			vehicle.global_position = _safe_pos
			vehicle.velocity = Vector3.ZERO
		_rescue_cd = 1.0
		return
	if p.y > 0.2 and p.y < 5.0 and inside and player.is_on_floor():
		_safe_timer += delta
		if _safe_timer > 0.35:
			_safe_timer = 0.0
			_safe_pos = Vector3(p.x, 0.86, p.z)

func _build_street() -> void:
	world = Node3D.new()
	world.name = "Street"
	add_child(world)
	var windows := SurfaceTool.new()
	windows.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var window_box := unit_box.get_mesh_arrays()

	var brick := _street_surface(load("res://assets/street/brick.png"), 0.88, 0.92)
	var plaster := _street_surface(load("res://assets/street/plaster.png"), 0.50, 0.9)
	var stone := _street_surface(load("res://assets/street/stone.png"), 0.56, 0.86)
	var glass := _texmat(load("res://assets/street/glass.png"), Color.WHITE, 1.0, 0.09, 0.35)
	glass.metallic_specular = 0.0
	var paving := _street_surface(load("res://assets/decor/paving.png"), 0.45, 0.8)
	paving.albedo_color = Color(0.60, 0.57, 0.52)
	var asphalt := _street_surface(load("res://assets/decor/asphalt.png"), 0.72, 0.96)
	boxm(world, Vector3(24, -0.1, 2.0), Vector3(300, 0.2, 26), asphalt)
	# شارعين متفرعين شمال — أحياء الشركات البعيدة (كلهم موصولين بالرصيف الرئيسي)
	for bx in [132.0, 160.0]:
		boxm(world, Vector3(bx, -0.09, -34.0), Vector3(12.0, 0.2, 62.0), asphalt)
		box(world, Vector3(bx - 6.4, 0.06, -34.0), Vector3(0.9, 0.14, 62.0), Color("#a89e8c"), false)
		box(world, Vector3(bx + 6.4, 0.06, -34.0), Vector3(0.9, 0.14, 62.0), Color("#a89e8c"), false)
		box(world, Vector3(bx, 0.02, -64.6), Vector3(12.0, 0.12, 0.9), Color("#a89e8c"), false)
	# أرضية واسعة بلون التراب: تمنع إن الدنيا تخلص ورا العمارات
	var dust_ground := _street_surface(load("res://assets/decor/asphalt.png"), 26.0, 0.98)
	dust_ground.albedo_color = Color(0.74, 0.68, 0.58)
	boxm(world, Vector3(0, -0.34, 2.0), Vector3(620, 0.2, 620), dust_ground, false)
	# حواجز غير مرئية على كل حدود العالم + أرض صلبة تحت كل حاجة
	_build_world_bounds()
	boxm(world, Vector3(0, 0.03, -2.3), Vector3(246, 0.06, 4.4), paving, false)
	boxm(world, Vector3(0, 0.03, 8.6), Vector3(246, 0.06, 3.2), paving, false)
	boxm(world, Vector3(0, 0.05, -0.08), Vector3(246, 0.08, 0.18), paving, false)
	boxm(world, Vector3(0, 0.05, 7.02), Vector3(246, 0.08, 0.18), paving, false)


	boxm(world, Vector3(-4.5, 5.5, -6.5), Vector3(7.0, 11.0, 4.0), brick)
	box(world, Vector3(-4.5, 11.1, -6.5), Vector3(7.2, 0.25, 4.2), Color("#c3b39a"), false)
	for fy in 3:
		for fx in 3:
			_street_window(windows, window_box, Vector3(-6.6 + fx * 2.1, 2.6 + fy * 3.0, -4.46), 1.1, 1.4)
	for y in [0.43, 4.05, 7.05, 10.05]:
		box(world, Vector3(-4.5, y, -4.44), Vector3(6.97, 0.12, 0.18), Color("#b0a18d"), false)
	box(world, Vector3(-4.2, 1.15, -4.42), Vector3(1.2, 2.3, 0.14), Color("#6f4b32"))
	boxm(world, Vector3(-4.2, 2.36, -4.4), Vector3(1.5, 0.14, 0.3), stone, false)
	boxm(world, Vector3(-4.2, 0.04, -3.9), Vector3(1.9, 0.1, 1.0), stone, false)
	cyl(world, Vector3(-3.78, 1.15, -4.34), 0.05, 0.12, Color("#e0c070"))

	boxm(world, Vector3(3.75, 4.5, -6.6), Vector3(6.5, 9.0, 4.2), stone)
	boxm(world, Vector3(3.75, 4.4, -4.46), Vector3(6.1, 8.2, 0.1), glass, false)
	# انعكاس زجاج الشركة — شغّال على «عالي» بس
	refl_probe = ReflectionProbe.new()
	refl_probe.position = Vector3(3.75, 4.6, -2.2)
	refl_probe.size = Vector3(9.0, 10.0, 8.0)
	refl_probe.box_projection = true
	refl_probe.interior = false
	refl_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	refl_probe.max_distance = 40.0
	refl_probe.visible = false
	world.add_child(refl_probe)
	for gy in 4:
		box(world, Vector3(3.75, 1.5 + gy * 2.0, -4.4), Vector3(6.1, 0.1, 0.06), Color("#cfdbe0"), false)
	for gx in 4:
		box(world, Vector3(1.1 + gx * 1.75, 4.4, -4.4), Vector3(0.1, 8.2, 0.06), Color("#cfdbe0"), false)
	box(world, Vector3(3.5, 1.2, -4.38), Vector3(1.6, 2.4, 0.12), Color("#2f4f63"))
	box(world, Vector3(3.5, 2.55, -4.3), Vector3(2.2, 0.16, 0.6), Color("#f0e6cf"), false)
	box(world, Vector3(3.5, 0.04, -3.9), Vector3(2.6, 0.1, 1.2), Color("#c8bda6"), false)
	box(world, Vector3(3.75, 7.6, -4.355), Vector3(4.08, 0.69, 0.105), Color("#344649"), false)
	var sign_tech := Label3D.new()
	sign_tech.text = "TechNova"
	sign_tech.font = font_b
	sign_tech.font_size = 110
	sign_tech.pixel_size = 0.007
	sign_tech.width = 0
	sign_tech.modulate = Color("#e9e2d3")
	sign_tech.position = Vector3(3.75, 7.6, -4.291)
	world.add_child(sign_tech)

	boxm(world, Vector3(10.9, 2.5, -6.3), Vector3(4.6, 5.0, 3.6), plaster)
	box(world, Vector3(10.9, 5.1, -6.2), Vector3(4.8, 0.22, 3.8), Color("#cbb98f"), false)
	box(world, Vector3(10.9, 1.35, -4.36), Vector3(2.4, 2.7, 0.12), Color("#3f4f43"), false)
	for i in 4:
		box(world, Vector3(9.5 + i * 0.70, 3.0, -3.95), Vector3(0.70, 0.1, 0.70), Color("#c45a4a") if i % 2 == 0 else Color("#f2ece0"), false)
	box(world, Vector3(9.1, 0.28, -4.05), Vector3(0.7, 0.55, 0.7), Color("#a9713f"))
	box(world, Vector3(9.1, 0.6, -4.05), Vector3(0.62, 0.16, 0.62), Color("#6e9c4f"), false)
	box(world, Vector3(12.6, 0.28, -4.05), Vector3(0.7, 0.55, 0.7), Color("#a9713f"))
	box(world, Vector3(12.6, 0.6, -4.05), Vector3(0.62, 0.16, 0.62), Color("#d0a83f"), false)
	box(world, Vector3(10.9, 3.90, -4.34), Vector3(3.44, 0.68, 0.13), Color("#4d655c"), false)
	var sign_shop := Label3D.new()
	sign_shop.text = "بقالة"
	sign_shop.font = font_b
	sign_shop.font_size = 120
	sign_shop.pixel_size = 0.007
	sign_shop.width = 0
	sign_shop.modulate = Color("#f1e8ce")
	sign_shop.position = Vector3(10.9, 3.9, -4.267)
	world.add_child(sign_shop)

	if not HIDE_OLD_BUILDINGS:
		boxm(world, Vector3(-15, 4.0, 12.8), Vector3(9.0, 8.0, 5.0), brick)
	# الحيطة الغربية كانت فاضية تمامًا وواقعة في وش اللاعب — شبابيك وسلّم حريق
	for wy in ([] if HIDE_OLD_BUILDINGS else [2.5, 5.3]):
		for wz in ([] if HIDE_OLD_BUILDINGS else [11.4, 13.1, 14.8]):
			box(world, Vector3(-19.52, wy, wz), Vector3(0.08, 1.30, 1.00), Color("#9fb6bf"), false)
			box(world, Vector3(-19.57, wy - 0.74, wz), Vector3(0.10, 0.10, 1.16), Color("#b8b0a0"), false)
			box(world, Vector3(-19.57, wy + 0.72, wz), Vector3(0.09, 0.09, 1.12), Color("#cfc7b6"), false)
	if not HIDE_OLD_BUILDINGS:
		box(world, Vector3(-19.58, 4.0, 12.4), Vector3(0.10, 8.0, 0.10), Color("#7c6a54"), false)
	if not HIDE_OLD_BUILDINGS:
		box(world, Vector3(-19.58, 1.6, 12.4), Vector3(0.12, 0.12, 4.6), Color("#7c6a54"), false)
	if not HIDE_OLD_BUILDINGS:
		box(world, Vector3(-19.58, 6.4, 12.4), Vector3(0.12, 0.12, 4.6), Color("#7c6a54"), false)
	if not HIDE_OLD_BUILDINGS:
		boxm(world, Vector3(0, 3.0, 12.8), Vector3(8.0, 6.0, 5.0), plaster)
	if not HIDE_OLD_BUILDINGS:
		boxm(world, Vector3(13, 4.8, 12.8), Vector3(10.0, 9.6, 5.0), brick)
	for block in ([] if HIDE_OLD_BUILDINGS else [[-15.0, 8.0, 9.0, 9.48], [0.0, 6.0, 8.0, 9.98], [13.0, 9.6, 10.0, 9.68]]):
		var origin: float = block[0]
		var height: float = block[1]
		var width: float = block[2]
		var z: float = block[3]
		for row in range(2 if height < 9.0 else 3):
			var win_y := 2.07 + 2.65 * row
			for col in 4:
				_street_window(windows, window_box, Vector3(origin - width * 0.36 + width * 0.24 * col, win_y, z), 1.10, 1.42, -1.0)
			box(world, Vector3(origin, win_y + 1.06, z + 0.02), Vector3(width, 0.09, 0.15), Color("#a8a396"), false)

	# قهوة الأسطى رجب
	boxm(world, Vector3(24.5, 2.2, -6.4), Vector3(5.4, 4.4, 3.8), plaster)
	box(world, Vector3(24.5, 4.5, -6.4), Vector3(5.6, 0.2, 4.0), Color("#b9a07a"), false)
	box(world, Vector3(24.5, 1.35, -4.44), Vector3(1.5, 2.7, 0.12), Color("#3b4a44"), false)
	for i in 8:
		box(world, Vector3(22.2 + i * 0.66, 3.05, -4.05), Vector3(0.66, 0.10, 1.5), Color("#4f7d5a") if i % 2 == 0 else Color("#efe7d4"), false)
	box(world, Vector3(24.5, 3.62, -4.40), Vector3(3.9, 0.62, 0.12), Color("#3f5a4a"), false)
	var sign_cafe := Label3D.new()
	sign_cafe.text = "قهوة الأسطى رجب"
	sign_cafe.font = font_b
	sign_cafe.font_size = 96
	sign_cafe.pixel_size = 0.007
	sign_cafe.width = 0
	sign_cafe.modulate = Color("#f4ecd8")
	sign_cafe.position = Vector3(24.5, 3.62, -4.33)
	world.add_child(sign_cafe)
	# طرابيزتين بره القهوة
	for tx in [22.6, 26.4]:
		box(world, Vector3(tx, 0.72, -3.4), Vector3(0.9, 0.08, 0.9), Color("#8d6a44"), false)
		box(world, Vector3(tx, 0.36, -3.4), Vector3(0.12, 0.72, 0.12), Color("#5f4a33"), false)
		for cz in [-3.95, -2.85]:
			box(world, Vector3(tx, 0.45, cz), Vector3(0.42, 0.07, 0.42), Color("#6b5a3f"), false)
			box(world, Vector3(tx, 0.66, cz + (0.18 if cz < -3.0 else -0.18)), Vector3(0.42, 0.42, 0.07), Color("#6b5a3f"), false)
	# ورشة الأسطى سيد
	boxm(world, Vector3(31.2, 2.6, -6.6), Vector3(6.4, 5.2, 4.2), brick)
	box(world, Vector3(31.2, 5.3, -6.6), Vector3(6.6, 0.22, 4.4), Color("#9a9184"), false)
	box(world, Vector3(31.2, 1.55, -4.46), Vector3(4.2, 3.1, 0.14), Color("#7b8079"), false)
	for i in 9:
		box(world, Vector3(29.35 + i * 0.46, 1.55, -4.40), Vector3(0.08, 3.1, 0.10), Color("#5f645e"), false)
	box(world, Vector3(31.2, 3.85, -4.40), Vector3(5.0, 0.66, 0.12), Color("#4a4740"), false)
	var sign_garage := Label3D.new()
	sign_garage.text = "ورشة الأسطى سيد"
	sign_garage.font = font_b
	sign_garage.font_size = 92
	sign_garage.pixel_size = 0.007
	sign_garage.width = 0
	sign_garage.modulate = Color("#f0e2c4")
	sign_garage.position = Vector3(31.2, 3.85, -4.33)
	world.add_child(sign_garage)
	# كفرات وبرميل زيت عند الورشة
	for k in 3:
		box(world, Vector3(28.2, 0.18 + k * 0.30, -3.9), Vector3(0.62, 0.28, 0.62), Color("#26282a"), false)
	box(world, Vector3(33.6, 0.42, -3.9), Vector3(0.55, 0.84, 0.55), Color("#8a5a2a"), false)
	box(world, Vector3(34.3, 0.34, -4.15), Vector3(0.5, 0.68, 0.5), Color("#3f4b58"), false)

	# جامع الرحمة
	boxm(world, Vector3(38.0, 2.6, -6.8), Vector3(7.2, 5.2, 4.6), plaster)
	box(world, Vector3(38.0, 5.35, -6.8), Vector3(7.6, 0.24, 5.0), Color("#cfc4a8"), false)
	var dome := MeshInstance3D.new()
	var sm := _sm()
	sm.radius = 2.0
	sm.height = 2.6
	sm.radial_segments = 14
	sm.rings = 8
	dome.mesh = sm
	dome.material_override = _mat(Color("#4f7d6a"))
	dome.position = Vector3(38.0, 5.6, -6.8)
	world.add_child(dome)
	var minaret := box(world, Vector3(42.6, 6.2, -6.8), Vector3(0.9, 12.4, 0.9), Color("#d8cdb2"), false)
	box(world, Vector3(42.6, 12.6, -6.8), Vector3(1.5, 0.4, 1.5), Color("#4f7d6a"), false)
	box(world, Vector3(42.6, 13.2, -6.8), Vector3(0.7, 0.9, 0.7), Color("#4f7d6a"), false)
	box(world, Vector3(38.0, 1.5, -4.42), Vector3(2.2, 3.0, 0.14), Color("#3f5a4a"), false)
	for i in 3:
		box(world, Vector3(38.0, 0.5 + i * 1.0, -4.34), Vector3(2.4 - i * 0.1, 0.10, 0.10), Color("#c8bda2"), false)
	box(world, Vector3(38.0, 3.62, -4.40), Vector3(4.2, 0.60, 0.12), Color("#3f5a4a"), false)
	var sign_mosque := Label3D.new()
	sign_mosque.text = "جامع الرحمة"
	sign_mosque.font = font_b
	sign_mosque.font_size = 88
	sign_mosque.pixel_size = 0.007
	sign_mosque.width = 0
	sign_mosque.modulate = Color("#f6efdc")
	sign_mosque.position = Vector3(38.0, 3.62, -4.33)
	world.add_child(sign_mosque)

	# سوق الخضار
	for i in 4:
		var sx := 46.0 + i * 3.4
		box(world, Vector3(sx, 0.75, -4.6), Vector3(2.6, 0.12, 1.6), Color("#8d6a44"), false)
		box(world, Vector3(sx, 0.36, -4.6), Vector3(0.14, 0.75, 1.4), Color("#5c3f28"), false)
		for side in [-1.0, 1.0]:
			box(world, Vector3(sx + side * 1.3, 1.5, -4.6), Vector3(0.10, 2.1, 0.10), Color("#6b5a44"), false)
		box(world, Vector3(sx, 2.5, -4.6), Vector3(2.9, 0.10, 1.9), Color("#4f7d5a") if i % 2 == 0 else Color("#b8412f"), false)
		box(world, Vector3(sx, 2.62, -4.6), Vector3(2.4, 0.14, 1.5), Color("#efe7d4") if i % 2 == 0 else Color("#f0d8b0"), false)
		# صناديق خضار وفاكهة
		for j in 4:
			var cx := sx - 1.0 + (j % 2) * 1.1
			var cz := -5.1 + int(j / 2) * 0.85
			box(world, Vector3(cx, 0.92, cz), Vector3(0.72, 0.22, 0.55), Color("#a9713f"), false)
			var fruit: Color = [Color("#c8392f"), Color("#4f8a3a"), Color("#d8a02a"), Color("#7a4a9a")][(i + j) % 4]
			box(world, Vector3(cx, 1.08, cz), Vector3(0.64, 0.14, 0.47), fruit, false)
	# بائع
	_build_npc("owner", Vector3(48.6, 0.0, -3.5), 3.0)

	# السجل المدني
	boxm(world, Vector3(54.0, 2.8, -7.0), Vector3(8.0, 5.6, 5.0), plaster)
	box(world, Vector3(54.0, 5.75, -7.0), Vector3(8.2, 0.24, 5.2), Color("#c9c2b0"), false)
	box(world, Vector3(54.0, 1.7, -4.46), Vector3(3.0, 3.4, 0.14), Color("#3d4a52"), false)
	for i in 4:
		box(world, Vector3(51.2 + i * 1.9, 3.1, -4.36), Vector3(1.4, 1.5, 0.10), Color("#9fb6bf"), false)
	box(world, Vector3(54.0, 4.35, -4.40), Vector3(6.4, 0.66, 0.12), Color("#3d4a52"), false)
	var sign_civil := Label3D.new()
	sign_civil.text = "السجل المدني"
	sign_civil.font = font_b
	sign_civil.font_size = 92
	sign_civil.pixel_size = 0.007
	sign_civil.width = 0
	sign_civil.modulate = Color("#f2ecdd")
	sign_civil.position = Vector3(54.0, 4.35, -4.33)
	world.add_child(sign_civil)
	# طابور بره المكتب
	for i in 5:
		box(world, Vector3(52.0 + i * 0.95, 0.55, -3.35), Vector3(0.34, 1.1, 0.34), Color("#5c6470"), false)
		box(world, Vector3(52.0 + i * 0.95, 1.15, -3.35), Vector3(0.30, 0.22, 0.30), Color("#c8a882"), false)

	_street_entry(Vector3(-4.2, 0, -4.39), 1.22, 2.30, Color("#714e37"), false)
	_street_props()
	_build_company_buildings()
	_build_civic_places()
	_build_bus_stops()
	_street_entry(Vector3(3.50, 0, -4.34), 1.65, 2.40, Color("#405b65"), true)
	box(world, Vector3(3.50, 2.96, -4.33), Vector3(1.72, 0.34, 0.10), Color("#344649"), false)
	var door_mark := Label3D.new()
	door_mark.text = "TechNova"
	door_mark.font = font_b
	door_mark.font_size = 64
	door_mark.pixel_size = 0.0030
	door_mark.width = 0
	door_mark.double_sided = false
	door_mark.modulate = Color("#ece4d2")
	door_mark.position = Vector3(3.50, 2.96, -4.274)
	world.add_child(door_mark)
	_street_entry(Vector3(10.90, 0, -4.29), 2.44, 2.65, Color("#526455"), true)
	# الشارع بقى ممتد، فآخر الطريق بيتقفل بواجهتين على الطرفين
	_build_corridor(windows, window_box)
	_build_street_end()
	var window_mesh := MeshInstance3D.new()
	window_mesh.mesh = windows.commit()
	var window_mat := StandardMaterial3D.new()
	window_mat.vertex_color_use_as_albedo = true
	window_mat.vertex_color_is_srgb = true
	window_mat.roughness = 0.89
	window_mesh.material_override = window_mat
	world.add_child(window_mesh)

	for tx in [-10.5, 19.6]:
		_street_tree(Vector3(tx, 0.06, -2.6))
	for lx in [-8.5, 0.2, 12.5]:
		cyl(world, Vector3(lx, 2.2, 6.6), 0.08, 4.4, Color("#5c6670"))
		box(world, Vector3(lx, 4.45, 6.6), Vector3(0.9, 0.12, 0.3), Color("#5c6670"), false)
		box(world, Vector3(lx - 0.4, 4.32, 6.6), Vector3(0.3, 0.16, 0.34), Color("#ffe9b0"), false, true)

	_street_details()
	_build_traffic()
	_build_police()
	_build_neighbour_doors()
	_build_traffic_light()
	if bool(stats.get("has_car", false)):
		_build_vehicle(Vector3(6.50, 0.015, 1.55), 4.36)
	_build_bus_stop()
	_build_dealer()
	_build_traffic_office()
	_build_pump(Vector3(20.6, 0, -1.75))

	box(world, Vector3(-1.6, 0.42, -2.4), Vector3(1.6, 0.12, 0.48), Color("#826449"), true).hide()
	for slat in 4:
		_bevel(box(world, Vector3(-1.6, 0.46, -2.59 + slat * 0.12), Vector3(1.65, 0.062, 0.104), Color("#a88762"), false), load("res://assets/furniture/bench_seat.glb"))
	for slat in 3:
		_bevel(box(world, Vector3(-1.6, 0.61 + slat * 0.114, -2.57 - slat * 0.02), Vector3(1.65, 0.10, 0.064), Color("#a88762"), false), load("res://assets/furniture/bench_back.glb"))
	for side in [-2.19, -1.01]:
		for z in [-2.56, -2.23]:
			box(world, Vector3(side, 0.24, z), Vector3(0.065, 0.36, 0.065), Color("#414949"), false)
		box(world, Vector3(side, 0.66, -2.62), Vector3(0.055, 0.52, 0.055), Color("#414949"), false)
	cyl(world, Vector3(8.7, 0.4, -2.6), 0.28, 0.8, Color("#5d7f8c"))

# ============ امتداد الشارع: عمارات على الجانبين لمسافة السواقة ============
# آخر الشارع: صف مباني قاطع + سور وشجر — عشان الشارع ميكملش في الفراغ
	_street_shops()
	_street_baked_shadows()
	_parked_cars()
	_far_skyline()
	_street_haze()
	_merge_static(world, "street")
	_collapse_all(world, "street")
	_optimize_draw(world, "street")
	_build_neighbours()
	_build_external_stairs()
	# عربية الفول على الرصيف
	_prop_home("res://assets/street/cart_foul.glb", Vector3(8.2, 0.0, 7.4), -0.5)
	# عمارة يدخلها اللاعب — أصل من فنان خارجي، بتتضاف جنب القديم ومش بتلمس أي حاجة موجودة
	var abld := load("res://scripts/apartment_building.gd")
	if abld != null:
		apt_building = abld.spawn(world, "res://assets/buildings/apartment_4f.glb",
			Vector3(12.0, 0.15, 17.3), 0.0, {
				"collide_only": "solid",
				# ملف الكوليزر المنفصل (box + ramp) — المرئي من غير كوليزر خالص.
				# لو الملف مش موجود بعد، بيرجع لكوليزر trimesh من المرئي نفسه.
				"collision_path": "res://assets/buildings/apartment_4f_collision.glb",
			})
		_apt_threshold()
	if OS.has_environment("AUDIT"):
		_audit_overlaps("street")


# ============ دكانة الشارع: يافطات ومظلات وحاجات على الرصيف ============
# كل حاجة هنا ليها شكلها الحقيقي: المظلة شرايط مش لوح، البرطمان أسطوانة، الكرتونة ليها شرايط،
# الأنبوبة أسطوانة بقبة، التكييف بفتحات وشبكة، الغسيل قطع متدلّية مش مربعات مرسومة.
const SHOP_NAMES := [
	["بقالة سيد", "#b3261e", "#f2ece0"],
	["عطارة النور", "#1f6f4a", "#f4d35e"],
	["مخبز أبو شادي", "#c2571f", "#f7e7ce"],
	["فول وفلافل", "#a8161b", "#f2f0ea"],
	["مكتبة الأمل", "#1d4e89", "#e8eef5"],
	["كوافير نادية", "#8e2f6e", "#f0d9e8"],
	["جزارة رجب", "#7a1c1c", "#f0e3d2"],
	["خضار وفاكهة", "#2f7d32", "#f6e7a8"],
	["صيدلية الشفاء", "#0f7b6c", "#eef6f4"],
	["أدوات منزلية", "#5b4636", "#efe6d8"],
]

func _mat_plain(col: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.88
	m.metallic = 0.0
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

# مظلة شرايط مخططة: شرايط مايلة، وحدّ خارجي متكرّم
var _prop_cache := {}

func _prop_put(nm: String, pos: Vector3, rot_y := 0.0, scl := 1.0) -> Node3D:
	if not _prop_cache.has(nm):
		_prop_cache[nm] = load("res://assets/models/%s.glb" % nm)
	var ps: PackedScene = _prop_cache[nm]
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	n.set_meta("dynamic", true)
	n.position = pos
	n.rotation.y = rot_y
	if not is_equal_approx(scl, 1.0):
		n.scale = Vector3.ONE * scl
	world.add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n

func _awning(x: float, y: float, z: float, w: float, c1: Color, c2: Color, side := 1.0) -> void:
	# (شيلنا awning.glb: كان بيطلع لوح أبيض مسطح من غير قماش. المظلة بقت شرايط قماش بلون المحل.)
	var n := int(round(w / 0.34))
	if n < 3:
		n = 3
	var sw := w / float(n)
	for i in n:
		var col := c1 if i % 2 == 0 else c2
		var cx: float = x - w * 0.5 + sw * (float(i) + 0.5)
		box(world, Vector3(cx, y, z + side * 0.42), Vector3(sw * 0.98, 0.055, 0.92), col, false, false, Vector3(side * 0.22, 0, 0))
		box(world, Vector3(cx, y - 0.16, z + side * 0.86), Vector3(sw * 0.98, 0.30, 0.05), col.darkened(0.08), false)
	# عمودين
	for sx in [-1.0, 1.0]:
		cyl(world, Vector3(x + sx * (w * 0.5 - 0.10), 1.45, z + side * 0.88), 0.035, 2.9, Color("#8d8f8a"))

# يافطة عمودية طالعة من الحيطة على الشارع — دي بصمة الشارع المصري
func _blade_sign(x: float, y: float, z: float, side: float, title: String, col: Color) -> void:
	var depth := 0.95
	var zc: float = z + side * depth * 0.5
	box(world, Vector3(x, y, zc), Vector3(0.09, 0.70, depth), col.darkened(0.35), false)
	box(world, Vector3(x, y, zc), Vector3(0.11, 0.56, depth * 0.92), col, false)
	var px := 0.0050
	var est := float(title.length()) * 74.0 * px * 0.52
	if est > depth * 0.80:
		px = px * (depth * 0.80) / est
	for sgn in [-1.0, 1.0]:
		var lb := Label3D.new()
		lb.text = title
		lb.font = font_b
		lb.font_size = 74
		lb.pixel_size = px
		lb.width = 0
		lb.double_sided = false
		lb.modulate = Color("#fff6e2")
		lb.position = Vector3(x + sgn * 0.065, y, zc)
		lb.rotation.y = PI * 0.5 * sgn
		world.add_child(lb)

func _shop_board(x: float, y: float, z: float, w: float, title: String, col: Color, side := 1.0) -> void:
	box(world, Vector3(x, y, z + side * 0.06), Vector3(w + 0.22, 0.62, 0.10), Color("#2b2f2e"), false)
	box(world, Vector3(x, y, z + side * 0.12), Vector3(w, 0.50, 0.05), col, false)
	var lb := Label3D.new()
	lb.text = title
	lb.font = font_b
	lb.font_size = 88
	# نصغّر الحجم لحد ما الكلام يدخل جوّه اللوحة
	var px := 0.0060
	var est := float(title.length()) * 88.0 * px * 0.52
	if est > w * 0.88:
		px = px * (w * 0.88) / est
	lb.pixel_size = px
	lb.width = 0
	lb.modulate = Color("#fff6e2")
	lb.position = Vector3(x, y, z + side * 0.16)
	lb.rotation.y = 0.0 if side > 0 else PI
	world.add_child(lb)

# تكييف على الحيطة: جسم بفتحات وشبكة وخرطوم
func _ac_unit(pos: Vector3, side := 1.0) -> void:
	# (شيلنا ac_unit.glb: كان بيطلع صندوق أبيض من غير فتحات)
	box(world, Vector3(pos.x, pos.y, pos.z + side * 0.20), Vector3(0.86, 0.56, 0.40), Color("#c9c6bd"), false)
	box(world, Vector3(pos.x, pos.y, pos.z + side * 0.41), Vector3(0.74, 0.44, 0.03), Color("#c3c0b6"), false)
	for i in 4:
		box(world, Vector3(pos.x, pos.y - 0.16 + i * 0.11, pos.z + side * 0.43), Vector3(0.66, 0.045, 0.02), Color("#9a978f"), false)
	box(world, Vector3(pos.x + 0.34, pos.y - 0.34, pos.z + side * 0.18), Vector3(0.06, 0.42, 0.06), Color("#b0aca2"), false)

# حبل غسيل: قطع ملوّنة متدلّية (شكلها مش مربع مصمت)
func _laundry(x: float, y: float, z: float, w: float) -> void:
	cyl(world, Vector3(x, y, z), 0.008, w, Color("#8a8378"), false).rotation = Vector3(0, 0, PI * 0.5)
	var cols := [Color("#d94f4f"), Color("#4f79d9"), Color("#e8d24a"), Color("#e9e9e2"), Color("#6fbf73"), Color("#d98a4f")]
	var n := 6
	for i in n:
		var cx: float = x - w * 0.42 + w * 0.84 * float(i) / float(n - 1)
		var c: Color = cols[i % cols.size()]
		var h := 0.34 + 0.16 * float(i % 3)
		box(world, Vector3(cx, y - h * 0.5 - 0.03, z + 0.02), Vector3(0.26, h, 0.02), c, false)
		box(world, Vector3(cx, y - h * 0.30, z + 0.03), Vector3(0.26, 0.05, 0.015), c.darkened(0.18), false)

func _crate(pos: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	# (شيلنا carton.glb: كان بيطلع مكعب أبيض. الكرتونة بقت جسم بلون + شريط لاصق + شرايط.)
	box(world, pos, Vector3(0.52, 0.34, 0.36), col, false, false, rot)
	box(world, pos + Vector3(0, 0.01, 0), Vector3(0.545, 0.06, 0.385), col.darkened(0.22), false, false, rot)
	for sx in [-0.14, 0.14]:
		box(world, pos + Vector3(sx, 0.0, 0.0), Vector3(0.035, 0.35, 0.37), col.darkened(0.3), false, false, rot)

func _jar(pos: Vector3, col: Color, h := 0.26) -> void:
	cyl(world, pos + Vector3(0, h * 0.5, 0), 0.085, h, col)
	cyl(world, pos + Vector3(0, h + 0.03, 0), 0.045, 0.06, Color("#8d6a3f"))

func _gas_cylinder(pos: Vector3) -> void:
	if _prop_put("gas_cylinder", pos) != null:
		return
	cyl(world, pos + Vector3(0, 0.32, 0), 0.17, 0.64, Color("#2f6fc4"))
	var cap := _sm()
	var mi := MeshInstance3D.new()
	mi.mesh = cap
	mi.material_override = _mat_plain(Color("#2f6fc4"))
	mi.scale = Vector3(0.17, 0.10, 0.17)
	mi.position = pos + Vector3(0, 0.64, 0)
	world.add_child(mi)
	cyl(world, pos + Vector3(0, 0.72, 0), 0.045, 0.10, Color("#9aa0a6"))
	cyl(world, pos + Vector3(0, 0.78, 0), 0.075, 0.035, Color("#4a4f55"))

func _plant_pot(pos: Vector3) -> void:
	# (شيلنا planter.glb: كان بيطلع أصيص أبيض مسطح)
	cyl(world, pos + Vector3(0, 0.15, 0), 0.17, 0.30, Color("#a9603f"))
	cyl(world, pos + Vector3(0, 0.31, 0), 0.19, 0.04, Color("#8d4c31"))
	var m := _sm()
	m.radial_segments = 8
	m.rings = 5
	for o in [Vector3(0, 0.55, 0), Vector3(-0.13, 0.45, 0.06), Vector3(0.12, 0.48, -0.05)]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = _mat_plain(Color("#4f7a3f"))
		mi.scale = Vector3(0.22, 0.20, 0.22)
		mi.position = pos + o
		world.add_child(mi)

func _wood_chair(pos: Vector3, rot_y := 0.0) -> void:
	if _prop_put("chair_wood", pos, rot_y) != null:
		return
	var b := Basis(Vector3.UP, rot_y)
	box(world, pos + b * Vector3(0, 0.44, 0), Vector3(0.40, 0.05, 0.40), Color("#8b6134"), false, false, Vector3(0, rot_y, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(world, pos + b * Vector3(sx * 0.16, 0.22, sz * 0.16), Vector3(0.045, 0.44, 0.045), Color("#7a552c"), false, false, Vector3(0, rot_y, 0))
	box(world, pos + b * Vector3(0, 0.66, -0.17), Vector3(0.40, 0.42, 0.045), Color("#8b6134"), false, false, Vector3(0, rot_y, 0))

# ===== ظلال مخبوزة: كروت داكنة على الأرض، ميش واحد = draw call واحد (مفيش real-time shadows) =====
var _band_tex: Texture2D = null

func _band_texture() -> Texture2D:
	if _band_tex != null:
		return _band_tex
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.78))
	g.set_color(1, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_LINEAR
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	gt.width = 8
	gt.height = 128
	_band_tex = gt
	return _band_tex

func _shadow_mesh(bands: Array, blobs: Array) -> void:
	# كله في ميش واحد = draw call واحد. التدرّج بألوان الفيرتكس مش بتكستشر
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in bands:
		var cx: float = b[0]
		var cz: float = b[1]
		var y: float = b[2]
		var hx: float = float(b[3]) * 0.5
		var hz: float = float(b[4]) * 0.5
		var dark: float = float(b[5]) if b.size() > 5 else 0.55
		var flip: bool = b.size() > 6 and bool(b[6])
		var a0 := 0.0 if flip else dark
		var a1 := dark if flip else 0.0
		var pts := [Vector3(cx - hx, y, cz - hz), Vector3(cx + hx, y, cz - hz), Vector3(cx + hx, y, cz + hz), Vector3(cx - hx, y, cz + hz)]
		var als := [a0, a0, a1, a1]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(0, 0, 0, als[i]))
			st.add_vertex(pts[i])
	for b in blobs:
		var cx: float = b[0]
		var cz: float = b[1]
		var y: float = b[2]
		var rx: float = float(b[3]) * 0.5
		var rz: float = float(b[4]) * 0.5
		var a: float = float(b[5]) if b.size() > 5 else 0.45
		var seg := 12
		var center := Vector3(cx, y, cz)
		for i in seg:
			var t0 := TAU * float(i) / float(seg)
			var t1 := TAU * float(i + 1) / float(seg)
			st.set_normal(Vector3.UP)
			st.set_color(Color(0, 0, 0, a))
			st.add_vertex(center)
			st.set_normal(Vector3.UP)
			st.set_color(Color(0, 0, 0, 0.0))
			st.add_vertex(Vector3(cx + cos(t0) * rx, y, cz + sin(t0) * rz))
			st.set_normal(Vector3.UP)
			st.set_color(Color(0, 0, 0, 0.0))
			st.add_vertex(Vector3(cx + cos(t1) * rx, y, cz + sin(t1) * rz))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)

# عربيات واقفة على جنب الشارع — نفس موديل العربية الموجود، بألوان مختلفة، وليها كوليزر
# الدراعات بتيجي قطع منفصلة في الموديل، وبتطلع فاتحة عن الكتف شوية.
# بنقرّبها من البدن عشان نقطة الوصل تبان ملتحمة.
func _tuck_npc_arms(root: Node3D) -> void:
	var body: MeshInstance3D = root.find_child("*_body", true, false) as MeshInstance3D
	if body == null:
		return
	var bw: float = body.get_aabb().size.x * 0.5
	for nm in ["*_arm_l", "*_arm_r"]:
		var arm: MeshInstance3D = root.find_child(nm, true, false) as MeshInstance3D
		if arm == null:
			continue
		var side := -1.0 if nm.contains("_l") else 1.0
		var a: AABB = arm.get_aabb()
		var c: float = a.get_center().x
		var half: float = a.size.x * 0.5
		var inner: float = arm.position.x + c + (half if side < 0.0 else -half)
		var want: float = side * maxf(0.05, bw - 0.035)
		arm.position.x += want - inner

# جيران واقفين على الرصيف — موديلات الرسّام (Y-up، الأصل عند القدمين، من غير ملامح).
# موزّعين مش في صف: كل واحد مكان واتجاه مختلف.
# سلم معدني خارجي على واجهة العمارة القبلية (وش البيت على z≈10.55).
# أصل الرسّام: ١٦ درجة × ١٩سم، ٥٫٦٨م طول، ١٫٢١م عرض، الأصل على y=0.
# بنحط كوليزر ميل تحت الدرج عشان اللاعب يطلع.
func _build_external_stairs() -> void:
	var path := "res://assets/buildings/stairs_external.glb"
	if not ResourceLoader.exists(path):
		return
	# السلم قدام الحيطة مش جواها: الحيطة من z=9.52 لـ 9.72، فالسلم (عرضه ١٫٢١م)
	# لازم يبقى مركزه 8.85 عشان اللاعب يقدر يقرب من أول درجة وهو على الرصيف.
	var base := Vector3(8.4, 0.0, 8.85)
	for fl in 2:
		var n: Node3D = (load(path) as PackedScene).instantiate()
		n.position = base + Vector3(0.0, float(fl) * 3.04, 0.0)
		n.rotation.y = 0.0 if fl == 0 else PI
		if fl == 1:
			n.position = base + Vector3(5.68, 3.04, 0.0)
		world.add_child(n)
		var body := StaticBody3D.new()
		body.name = "ExtStairRamp"
		var x0: float = base.x if fl == 0 else base.x + 5.68
		var x1: float = x0 + 4.48 if fl == 0 else x0 - 4.48
		var y0: float = float(fl) * 3.04
		var y1: float = y0 + 3.04
		var dx: float = x1 - x0
		var dy: float = y1 - y0
		body.position = Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 - 0.06, base.z)
		body.rotation.z = atan2(dy, dx)
		world.add_child(body)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(sqrt(dx * dx + dy * dy), 0.12, 1.15)
		cs.shape = bx
		body.add_child(cs)
	_stair_top_landing(base)

# بسطة السلم فوق: صفيحة معدنية على آخر السلم + باب على واجهة العمارة
func _stair_top_landing(base: Vector3) -> void:
	var deck_y := 6.08
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#4a4f55")
	metal.metallic = 0.65
	metal.roughness = 0.42
	# البسطة اللي فوق: من قدّام السلم لحد واجهة العمارة بالظبط
	# البسطة العليا بتعدّي فوق الحيطة (الحيطة ٤م والبسطة ٦٫٠٨م) لحد باب الشقة
	boxm(world, Vector3(9.5, deck_y - 0.05, 9.27), Vector3(2.4, 0.10, 1.95), metal)
	_asset_collision(Vector3(9.5, deck_y - 0.05, 9.27), Vector3(2.4, 0.10, 1.95))
	# بسطة الدور الأول اللي بتوصل الطلعة الأولى بالتانية
	boxm(world, Vector3(13.35, 3.04 - 0.05, base.z), Vector3(1.9, 0.10, 1.12), metal)
	_asset_collision(Vector3(13.35, 3.04 - 0.05, base.z), Vector3(1.9, 0.10, 1.12))
	var rail := StandardMaterial3D.new()
	rail.albedo_color = Color("#3c4147")
	rail.metallic = 0.7
	rail.roughness = 0.35
	for zz in [8.30, 10.24]:
		boxm(world, Vector3(9.5, deck_y + 0.52, zz), Vector3(2.4, 0.06, 0.06), rail)
	for xx in [8.32, 10.68]:
		boxm(world, Vector3(xx, deck_y + 0.52, 9.27), Vector3(0.06, 0.06, 1.94), rail)
	var frame := StandardMaterial3D.new()
	frame.albedo_color = Color("#e9e3d6")
	frame.roughness = 0.8
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color("#6b4a2f")
	leaf.roughness = 0.65
	var fz := 10.24
	boxm(world, Vector3(9.5, deck_y + 1.02, fz), Vector3(1.10, 2.12, 0.07), frame)
	boxm(world, Vector3(9.5, deck_y + 1.00, fz - 0.07), Vector3(0.92, 1.96, 0.06), leaf)
	boxm(world, Vector3(9.16, deck_y + 1.00, fz - 0.11), Vector3(0.06, 0.06, 0.06), rail)
	_facade_details()

# تفاصيل على واجهة العمارة اللي ورا السلم: شباك بشيش، تكييف، صندوق عدّاد، ماسورة
# الواجهة فاضية بيضا من غيرهم وبتبان كلوح أبيض.
func _facade_details() -> void:
	var fz := 10.26
	var cream := StandardMaterial3D.new()
	cream.albedo_color = Color("#e6dcc8"); cream.roughness = 0.8
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#2c3b46"); glass.metallic = 0.5; glass.roughness = 0.15
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color("#9aa0a4"); grey.metallic = 0.4; grey.roughness = 0.5
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#3f5d4a"); wood.roughness = 0.7
	# شباك الدور الأرضي
	boxm(world, Vector3(12.9, 2.05, fz), Vector3(1.36, 1.52, 0.08), cream)
	boxm(world, Vector3(12.9, 2.05, fz - 0.05), Vector3(1.16, 1.32, 0.06), glass)
	boxm(world, Vector3(12.9, 2.05, fz - 0.09), Vector3(0.06, 1.32, 0.05), cream)
	boxm(world, Vector3(12.9, 2.72, fz - 0.14), Vector3(1.42, 0.10, 0.20), cream)
	# شيش نصف مقفول
	boxm(world, Vector3(12.42, 2.05, fz - 0.12), Vector3(0.56, 1.28, 0.05), wood)
	# تكييف على كتيفة
	boxm(world, Vector3(9.35, 3.15, fz - 0.20), Vector3(0.86, 0.56, 0.34), cream)
	boxm(world, Vector3(9.35, 3.15, fz - 0.38), Vector3(0.74, 0.44, 0.04), grey)
	boxm(world, Vector3(9.35, 2.82, fz - 0.20), Vector3(0.90, 0.05, 0.36), grey)
	# صندوق عدّاد الكهربا
	boxm(world, Vector3(13.9, 1.45, fz - 0.10), Vector3(0.40, 0.54, 0.18), grey)
	boxm(world, Vector3(13.9, 1.45, fz - 0.20), Vector3(0.30, 0.42, 0.03), cream)
	# ماسورة نازلة من السطح
	boxm(world, Vector3(8.15, 6.0, fz - 0.12), Vector3(0.10, 12.0, 0.10), grey)

func _build_neighbours() -> void:
	var people := [
		{"f": "npc_male_1", "p": Vector3(-11.5, 0.0, 7.8), "y": 3.10, "h": 1.781},
		{"f": "npc_female_1", "p": Vector3(-9.2, 0.0, 8.5), "y": 2.60, "h": 1.660},
		{"f": "npc_male_3", "p": Vector3(-6.8, 0.0, 7.6), "y": 3.50, "h": 1.714},
		{"f": "npc_male_2", "p": Vector3(-4.5, 0.0, 8.4), "y": 2.90, "h": 1.741},
		{"f": "npc_female_2", "p": Vector3(-2.5, 0.0, 7.7), "y": 3.30, "h": 1.681},
		{"f": "npc_male_4", "p": Vector3(-0.8, 0.0, 8.2), "y": 3.00, "h": 1.762},
	]
	for it in people:
		var path: String = "res://assets/people/" + String(it["f"]) + ".glb"
		var who := _build_rigged(path, it["p"], float(it["y"]), float(it["h"]), "Idle")
		if who != null:
			_tuck_npc_arms(who)

func _parked_cars() -> void:
	var ps: PackedScene = load(CAR_GLB)
	if ps == null:
		return
	var tints := [Color("#c9ccd0"), Color("#2f3a46"), Color("#8d2f2f"), Color("#2e4a6b"),
		Color("#b9a37a"), Color("#3f4a3a"), Color("#7a7f86"), Color("#5c3b2e")]
	var spots := [[-34.0, 5.95], [-20.0, 5.95], [-8.0, 5.95], [16.0, 5.95],
		[30.0, 5.95], [44.0, 5.95], [-26.0, 1.05], [22.0, 1.05]]
	var i := 0
	for sp in spots:
		_place_car(ps, Vector3(float(sp[0]), 0.0, float(sp[1])), 4.25, tints[i % tints.size()])
		i += 1

func _street_baked_shadows() -> void:
	# الحافة الغامقة لازم تبدأ من وشّ الحيطة بالظبط: شمال z=-4.36، جنوب z=10.30
	var bands := [
		[0.0, -3.41, 0.130, 210.0, 1.90, 0.50, false],
		[0.0, 9.35, 0.130, 210.0, 1.90, 0.50, true],
		[0.0, -4.28, 0.134, 210.0, 0.16, 0.70, false],
		[0.0, 10.22, 0.134, 210.0, 0.16, 0.70, true],
	]
	var blobs := []
	for b in [[-1.6, -2.45], [-1.6, -2.95], [5.6, -1.2], [-0.2, 8.9], [2.4, 8.9], [15.4, 8.9], [-16.0, -2.75, 0.139, 3.1, 2.5, 0.44]]:
		blobs.append([float(b[0]), float(b[1]), 0.138, 2.6, 1.9, 0.50])
	_shadow_mesh(bands, blobs)

func _add_box_faces(st: SurfaceTool, c: Vector3, sz: Vector3) -> void:
	var h := sz * 0.5
	var faces := [
		[Vector3(0, 0, 1), [Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]],
		[Vector3(0, 0, -1), [Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)]],
		[Vector3(1, 0, 0), [Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)]],
		[Vector3(-1, 0, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, 1, 0), [Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)]],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var quad: Array = f[1]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(uvs[i])
			st.add_vertex(c + (quad[i] as Vector3))

func _far_skyline() -> void:
	# الأفق: أرض بتكمل لبعيد + صف عمارات بعيدة في ميش واحد (draw call واحد)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261220
	for row in [[-1.0, 150.0], [1.0, 165.0]]:
		var zsign: float = row[0]
		var zbase: float = row[1]
		var x := -150.0
		while x < 150.0:
			var bw: float = rng.randf_range(11.0, 22.0)
			var bh: float = rng.randf_range(11.0, 27.0)
			var bd: float = rng.randf_range(9.0, 16.0)
			var zz: float = zsign * (zbase + rng.randf_range(-12.0, 16.0))
			_add_box_faces(st, Vector3(x + bw * 0.5, bh * 0.5 - 0.4, zz), Vector3(bw, bh, bd))
			x += bw + rng.randf_range(3.0, 10.0)
	# صف تالت ورا الصفين مباشرة: بيسدّ الفرق اللي كان بيبان رمل فاضي
	for zrow in [[-1.0, 17.5], [1.0, 18.5]]:
		var zs: float = zrow[0]
		var zb: float = zrow[1]
		var x3 := -160.0
		while x3 < 160.0:
			var bw3: float = rng.randf_range(12.0, 24.0)
			var bh3: float = rng.randf_range(9.0, 20.0)
			var bd3: float = rng.randf_range(10.0, 18.0)
			var zz3: float = zs * (zb + rng.randf_range(-3.0, 5.0))
			_add_box_faces(st, Vector3(x3 + bw3 * 0.5, bh3 * 0.5 - 0.4, zz3), Vector3(bw3, bh3, bd3))
			x3 += bw3 + rng.randf_range(2.0, 7.0)
	# صفوف على طرفي الشارع (شرق وغرب) عشان الأفق ما يخلصش في رمل فاضي
	for xs in [-1.0, 1.0]:
		var z2 := -155.0
		while z2 < 155.0:
			var bw2: float = rng.randf_range(11.0, 22.0)
			var bh2: float = rng.randf_range(11.0, 27.0)
			var bd2: float = rng.randf_range(9.0, 16.0)
			var xx: float = xs * (172.0 + rng.randf_range(-8.0, 16.0))
			_add_box_faces(st, Vector3(xx, bh2 * 0.5 - 0.4, z2 + bd2 * 0.5), Vector3(bd2, bh2, bw2))
			z2 += bw2 + rng.randf_range(3.0, 10.0)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := _texmat(load("res://assets/street/plaster.png"), Color("#b6ab9a"), 7.0, 0.95)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	# أرض بتمتد لبعيد عشان العالم ما يخلصش في نص الكادر
	boxm(world, Vector3(0.0, -0.08, 0.0), Vector3(620.0, 0.06, 620.0),
		_texmat(load("res://assets/street/stone.png"), Color("#6f6a5f"), 40.0, 0.95), false)

# خلطة A (محلات) + B (سكني حديث) + C (قديم شعبي) — الشارع يبقى مدينة مش معرض
const FACADE_MIX := [
	"cream_3f", "cement_2f", "beige_3f", "darkbrick_4f", "sand_2f", "white_3f",
	"fadedgreen_2f", "lightgrey_3f", "terracotta_3f", "cement_4f", "blue_2f", "darkbrick_2f",
	"rose_3f", "grey_2f", "beige_2f", "fadedgreen_4f", "white_2f", "cream_2f",
	"darkbrick_3f", "lightgrey_2f", "sand_3f", "cement_3f", "blue_3f", "rose_2f",
]

func _facade_key(i: int) -> String:
	return String(FACADE_MIX[posmod(i, FACADE_MIX.size())])

func _facade_height(i: int) -> float:
	var k := _facade_key(i)
	var f := 3
	if k.ends_with("1f"):
		f = 1
	elif k.ends_with("2f"):
		f = 2
	elif k.ends_with("4f"):
		f = 4
	return 3.6 + 3.0 * float(f - 1)

# مجموعات الواجهات: A (محلات) / B (سكني حديث) / C (قديم شعبي). كل لون في مجموعة واحدة بس.
func _facade_set(key: String) -> String:
	var col := key.split("_")[0]
	if col == "beige" or col == "lightgrey" or col == "white":
		return "b"
	if col == "cement" or col == "darkbrick" or col == "fadedgreen":
		return "c"
	return "a"

func _place_facade(x: float, z: float, face_back: bool, i: int) -> Node3D:
	var key := _facade_key(i)
	var fsc = load("res://assets/facades/facade_%s_%s.glb" % [_facade_set(key), key])
	if fsc == null:
		fsc = load("res://assets/facades/facade_a_%s.glb" % key)
	if fsc == null:
		return null
	var n = fsc.instantiate()
	n.position = Vector3(x, 0.0, z)
	if face_back:
		n.rotation.y = PI
	world.add_child(n)
	return n

# كشك بيع على الرصيف: جسم صاج مصبوغ، قزاز أخضر شفاف والبضاعة باينة من وراه،
# مظلة قماش بشرايط وحواف متموّجة، يافطة عربي على الواجهة، وظل مخبوز تحته.
func _build_kiosk(px: float, pz: float, title: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# أرضية الكشك غامقة + أرجل
	_det_box(st, Vector3(px, 0.14, pz), Vector3(2.04, 0.10, 1.18), Color("#565a57"))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_det_box(st, Vector3(px + sx * 0.94, 0.34, pz + sz * 0.48), Vector3(0.09, 0.44, 0.09), Color("#7d817c"))
	# الجسم: ركنين + ضهر
	_det_box(st, Vector3(px - 1.00, 1.38, pz), Vector3(0.14, 2.24, 1.18), Color("#e9e2d1"))
	_det_box(st, Vector3(px + 1.00, 1.38, pz), Vector3(0.14, 2.24, 1.18), Color("#e9e2d1"))
	_det_box(st, Vector3(px, 1.38, pz - 0.55), Vector3(2.14, 2.24, 0.10), Color("#ded6c4"))
	# سقف + حرف قدامي
	_det_box(st, Vector3(px, 2.54, pz), Vector3(2.26, 0.10, 1.32), Color("#cfc7b4"))
	_det_box(st, Vector3(px, 2.72, pz + 0.62), Vector3(2.14, 0.34, 0.06), Color("#7a1c1c"))
	# منضدة البيع
	_det_box(st, Vector3(px, 1.02, pz + 0.38), Vector3(1.92, 0.08, 0.38), Color("#b08a58"))
	_det_box(st, Vector3(px, 0.92, pz + 0.38), Vector3(1.86, 0.14, 0.30), Color("#8d6b40"))
	# أرفف جوه + بضاعة ملوّنة
	for sy in [1.30, 1.74]:
		_det_box(st, Vector3(px, sy, pz - 0.34), Vector3(1.86, 0.05, 0.36), Color("#c3bba6"))
		for g in 7:
			var gc: Color = [Color("#c0392b"), Color("#2f6f9a"), Color("#d9a53c"), Color("#4f8a5b"), Color("#8a5aa8"), Color("#d06a2c"), Color("#3f4b58")][g]
			_det_box(st, Vector3(px - 0.78 + float(g) * 0.26, sy + 0.14, pz - 0.34), Vector3(0.19, 0.23, 0.24), gc)
	# رف تحت المنضدة
	_det_box(st, Vector3(px, 0.62, pz + 0.34), Vector3(1.86, 0.05, 0.34), Color("#b3ab97"))
	for g2 in 6:
		var gc2 := Color("#9aa79c") if g2 % 2 == 0 else Color("#c9b98f")
		_det_box(st, Vector3(px - 0.72 + float(g2) * 0.29, 0.80, pz + 0.34), Vector3(0.16, 0.30, 0.20), gc2)
	# مظلة قماش: شرايط بلونين، حافة متدلّية بأطوال مختلفة (موج)، وتلات قوائم
	var aw := 2.70
	var n := int(round(aw / 0.34))
	var sw := aw / float(n)
	for i in n:
		var col := Color("#b8322a") if i % 2 == 0 else Color("#efe6d2")
		var cx: float = px - aw * 0.5 + sw * (float(i) + 0.5)
		_det_box(st, Vector3(cx, 3.34, pz + 0.44), Vector3(sw * 0.98, 0.05, 0.94), col)
		var drop: float = 0.20 + 0.05 * float(i % 3)
		_det_box(st, Vector3(cx, 3.32 - drop * 0.5, pz + 0.89), Vector3(sw * 0.98, drop, 0.05), col.darkened(0.10))
	for sx2 in [-1.0, 1.0]:
		_det_box(st, Vector3(px + sx2 * 1.28, 1.67, pz + 0.90), Vector3(0.06, 3.34, 0.06), Color("#8d8f8a"))
	_det_box(st, Vector3(px, 3.32, pz + 0.90), Vector3(2.62, 0.05, 0.06), Color("#8d8f8a"))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _detail_mat()
	world.add_child(mi)
	# قزاز الكشك: أخضر شفاف
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.58, 0.80, 0.70, 0.34)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.06
	gm.metallic = 0.12
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gb := BoxMesh.new()
	gb.size = Vector3(1.88, 1.30, 0.03)
	var gp := MeshInstance3D.new()
	gp.mesh = gb
	gp.material_override = gm
	gp.position = Vector3(px, 1.66, pz + 0.50)
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(gp)
	# يافطة الكشك
	var lb := Label3D.new()
	lb.text = title
	lb.font = font_b
	lb.font_size = 72
	var lpx := 0.0042
	var lest := float(title.length()) * 72.0 * lpx * 0.52
	if lest > 1.66:
		lpx = lpx * 1.66 / lest
	lb.pixel_size = lpx
	lb.width = 0
	lb.double_sided = false
	lb.outline_size = 0
	lb.modulate = Color("#f6efdc")
	lb.position = Vector3(px, 2.72, pz + 0.66)
	world.add_child(lb)

func _street_shops() -> void:
	# الجانب الشمالي: واجهات الدكاكين — يافطة + مظلة + حاجات على الرصيف
	var x := -40.0
	var i := 0
	while x < 58.0 and not HIDE_OLD_BUILDINGS:
		var d = SHOP_NAMES[i % SHOP_NAMES.size()]
		var c1 := Color(String(d[1]))
		var c2 := Color(String(d[2]))
		var w := 4.0
		# واجهة GLB جاهزة (٤ م) + جسم مبنى وراها بارتفاعها
		var fh := _facade_height(i)
		var fn = null
		if OS.get_environment("FACADE_OFF") != "1":
			fn = _place_facade(x, -4.36, false, i)
		if fn == null:
			box(world, Vector3(x, 1.30, -4.34), Vector3(w, 2.60, 0.10), Color("#3b3f3d"), false)
			box(world, Vector3(x, 1.28, -4.27), Vector3(w * 0.78, 2.10, 0.05), Color("#8fb3ba"), false)
			box(world, Vector3(x, 0.10, -4.10), Vector3(w * 0.9, 0.20, 0.50), Color("#b9b2a2"), false)
		if OS.get_environment("NO_BACKING") != "1":
			box(world, Vector3(x, fh * 0.5 + 0.2, -7.1), Vector3(w, fh + 0.4, 5.4), Color("#c9bda6"), false)
		# نص عربي على شريط اليافطة الكريمي اللي الواجهة سايبه فاضي
		var tlb := Label3D.new()
		tlb.text = String(d[0])
		tlb.font = font_b
		tlb.font_size = 88
		var tpx := 0.0034
		var test := float(String(d[0]).length()) * 88.0 * tpx * 0.52
		if test > 2.4:
			tpx = tpx * 2.4 / test
		tlb.pixel_size = tpx
		tlb.width = 0
		tlb.modulate = Color("#2a2622")
		tlb.outline_size = 0
		tlb.double_sided = false
		tlb.position = Vector3(x - 0.93, 3.22, -4.24)
		world.add_child(tlb)
		if i % 2 == 0:
			_blade_sign(x - w * 0.5 + 0.30, 2.55, -4.34, 1.0, String(d[0]), c1)
		# حاجات على الرصيف
		_crate(Vector3(x - w * 0.38, 0.22, -3.55), Color("#a9713f"))
		if i % 2 == 0:
			_crate(Vector3(x - w * 0.38, 0.56, -3.55), Color("#8e5f34"), Vector3(0, 0.12, 0))
			_crate(Vector3(x - w * 0.38 + 0.06, 0.90, -3.55), Color("#b57c47"), Vector3(0, -0.08, 0))
		else:
			_jar(Vector3(x - w * 0.42, 0.0, -3.62), Color("#c9752f"), 0.30)
			_jar(Vector3(x - w * 0.24, 0.0, -3.66), Color("#4f8a5b"), 0.26)
		if i % 3 == 0:
			_gas_cylinder(Vector3(x + w * 0.40, 0.0, -3.62))
		if i % 2 == 1:
			_wood_chair(Vector3(x + w * 0.30, 0.0, -3.30), 0.4)
		_plant_pot(Vector3(x + w * 0.46, 0.0, -4.02))
		# تكييف فوق اليافطة وغسيل على البلكونة
		if i % 2 == 0:
			_ac_unit(Vector3(x + 1.1, 3.95, -4.42), 1.0)
		else:
			_laundry(x, 5.35, -4.30, w * 0.9)
		x += w
		i += 1
	# كشك قدام جزارة رجب — الكراتين المتركّمة جنبه من حلقة الدكاكين فوق
	_build_kiosk(-16.0, -3.05, "سجاير ومياه")
	# بروبس الرصيف اللي كانت متعلّقة بواجهات الدكاكين: لما المباني القديمة تختفي
	# لازم تفضل، وإلا الشارع يبقى فاضي وميت.
	if HIDE_OLD_BUILDINGS:
		for px in [-13.0, -5.0, 3.0, 11.0, 19.0]:
			_gas_cylinder(Vector3(px + 0.4, 0.0, -3.62))
			_wood_chair(Vector3(px - 0.5, 0.0, -3.30), 0.4)
			_plant_pot(Vector3(px + 0.46, 0.0, -4.02))
		_jar(Vector3(2.0, 0.0, -3.62), Color("#c9752f"), 0.30)
		_jar(Vector3(10.0, 0.0, -3.66), Color("#4f8a5b"), 0.26)
		_crate(Vector3(-8.0, 0.22, -3.55), Color("#a9713f"))
		_crate(Vector3(16.0, 0.22, -3.55), Color("#8e5f34"))
	# الجانب الجنوبي: يافطات ومظلات على الواجهة المقابلة
	for spec in ([] if HIDE_OLD_BUILDINGS else [[-15.0, 4], [2.6, 5], [13.0, 6]]):
		var x2: float = spec[0]
		var i2: int = spec[1]
		var d2 = SHOP_NAMES[i2 % SHOP_NAMES.size()]
		var s1 := Color(String(d2[1]))
		var s2 := Color(String(d2[2]))
		if FACADE_TEST:
			var f3 := _place_facade(x2, 9.46, true, i2 + 5)
			if f3 != null:
				facade_test_ref = f3
				var fh2 := _facade_height(i2 + 5)
				box(world, Vector3(x2, fh2 * 0.5 + 0.2, 12.4), Vector3(4.0, fh2 + 0.4, 5.4), Color("#c9bda6"), false)
			# شريط اليافطة اللي الواجهة سايبه فاضي — بنحط فيه النص العربي
			var fname := String(d2[0])
			var flb := Label3D.new()
			flb.text = fname
			flb.font = font_b
			flb.font_size = 88
			var fpx := 0.0034
			var fest := float(fname.length()) * 88.0 * fpx * 0.52
			if fest > 2.4:
				fpx = fpx * 2.4 / fest
			flb.pixel_size = fpx
			flb.width = 0
			flb.modulate = Color("#2a2622")
			flb.outline_size = 0
			flb.double_sided = false
			flb.position = Vector3(x2 + 0.93, 3.22, 9.33)
			flb.rotation.y = PI
			world.add_child(flb)
			_crate(Vector3(x2 - 0.9, 0.22, 8.72), Color("#9c6a3c"))
			continue
		_shop_board(x2, 3.30, 9.46, 3.2, String(d2[0]), s1, -1.0)
		_blade_sign(x2 - 1.45, 2.50, 9.46, -1.0, String(d2[0]), s1)
		_awning(x2, 2.86, 9.46, 3.2, s1, s2, -1.0)
		_crate(Vector3(x2 - 0.9, 0.22, 8.72), Color("#9c6a3c"))
		_plant_pot(Vector3(x2 + 1.3, 0.0, 8.78))
		_ac_unit(Vector3(x2 - 1.4, 4.10, 9.50), -1.0)
	# حيطة الجانب الجنوبي: كانت مبنية بكوليزر مطفّي، فاللاعب كان بيدخل جوه العمارات
	# وفيه فراغات بين الواجهات. الحيطة دي بتسد الفراغات وبتدي كوليزر على الطول كله.
	var south_wall := _texmat(load("res://assets/street/plaster.png"), Color("#cfc5b0"), 2.2, 0.95)
	# الحيطة مقسومة نصين: الفتحة من x=8.0 لـ 14.2 هي مدخل العمارة والسلم
	# المعدني، والحيطة بترجع تكمّل على الجانبين.
	boxm(world, Vector3(-8.5, 2.0, 9.62), Vector3(33.0, 4.0, 0.20), south_wall)
	_asset_collision(Vector3(-8.5, 2.0, 9.62), Vector3(33.0, 4.0, 0.20))
	boxm(world, Vector3(17.6, 2.0, 9.62), Vector3(6.8, 4.0, 0.20), south_wall)
	_asset_collision(Vector3(17.6, 2.0, 9.62), Vector3(6.8, 4.0, 0.20))
	# الرصيف: حدّ واضح بينه وبين الأسفلت
	for cz in [-2.30, 7.05]:
		box(world, Vector3(0, 0.10, cz), Vector3(246.0, 0.20, 0.24), Color("#cfc9ba"), false)
		box(world, Vector3(0, 0.19, cz + (0.14 if cz > 0.0 else -0.14)), Vector3(246.0, 0.05, 0.10), Color("#b5ae9e"), false)

# ضباب أقرب + سحاب: الشارع بيبان له عمق بدل ما يقطع فجأة
func _street_haze() -> void:
	if env_ref != null:
		env_ref.fog_density = 0.0165
		env_ref.fog_light_color = Color("#c8c2b4")
	var puff := _sm()
	puff.radial_segments = 10
	puff.rings = 5
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for c in 14:
		var cx: float = rng.randf_range(-150.0, 150.0)
		var cz: float = rng.randf_range(-150.0, 90.0)
		var cy: float = rng.randf_range(42.0, 66.0)
		var sc: float = rng.randf_range(16.0, 34.0)
		for k in 3:
			var mi := MeshInstance3D.new()
			mi.mesh = puff
			var m := _mat_plain(Color("#fbfaf6"), true)
			mi.material_override = m
			mi.scale = Vector3(sc * rng.randf_range(0.7, 1.3), sc * 0.34, sc * rng.randf_range(0.6, 1.1))
			mi.position = Vector3(cx + rng.randf_range(-sc, sc), cy + rng.randf_range(-3.0, 3.0), cz + rng.randf_range(-sc, sc))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			world.add_child(mi)

func _build_street_end() -> void:
	var tones := [Color("#c2a189"), Color("#93a89b"), Color("#b6a184"), Color("#cfc3a4"), Color("#a7b0a0"), Color("#b0715c")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7712
	for i in 7:
		var bx: float = 184.0 + float(i) * 11.0
		var bh: float = rng.randf_range(9.0, 17.0)
		var bz: float = -14.0 + float(i % 3) * 3.0
		var m := StandardMaterial3D.new()
		m.albedo_color = tones[i % tones.size()]
		m.roughness = 0.92
		boxm(world, Vector3(bx, bh * 0.5, bz), Vector3(10.0, bh, 9.0), m)
		box(world, Vector3(bx, bh + 0.2, bz), Vector3(10.3, 0.4, 9.3), tones[i % tones.size()].darkened(0.2), false)
	var wall_m := StandardMaterial3D.new()
	wall_m.albedo_color = Color("#b9ac95")
	wall_m.roughness = 0.9
	boxm(world, Vector3(178.5, 1.0, 2.0), Vector3(0.5, 2.0, 30.0), wall_m)
	box(world, Vector3(178.5, 2.1, 2.0), Vector3(0.7, 0.2, 30.2), Color("#8f8574"), false)
	for j in 6:
		var tz: float = -10.0 + float(j) * 4.6
		box(world, Vector3(176.5, 1.1, tz), Vector3(0.3, 2.2, 0.3), Color("#6b4a30"), false)
		var crown := MeshInstance3D.new()
		var sm := _sm()
		sm.radius = 1.5
		sm.height = 2.6
		crown.mesh = sm
		crown.material_override = _mat(Color("#3f6f3a"), false)
		crown.position = Vector3(176.5, 2.9, tz)
		world.add_child(crown)

func _build_corridor(windows: SurfaceTool, window_box: Array) -> void:
	var brick := _street_surface(load("res://assets/street/brick.png"), 0.88, 0.92)
	var plaster := _street_surface(load("res://assets/street/plaster.png"), 0.50, 0.9)
	var stone := _street_surface(load("res://assets/street/stone.png"), 0.56, 0.86)
	# ألوان طلاء مصرية باهتة — كل عمارة ليها لونها
	var tones := [
		Color("#d9cbb2"), Color("#c9b393"), Color("#b6a184"), Color("#a7b0a0"),
		Color("#c2a189"), Color("#93a89b"), Color("#b0715c"), Color("#8e7f6b"),
		Color("#cfc3a4"), Color("#9aa7ae"),
	]
	var awnings := [Color("#c4553f"), Color("#3f6f52"), Color("#b98b32"), Color("#41596b"), Color("#8a4a6b")]
	var laundry := [
		Color("#c9564f"), Color("#e8e2d2"), Color("#5f7fa8"), Color("#d9a441"), Color("#8fae7a"),
		Color("#b06a9c"), Color("#f0f0e6"), Color("#3f5f8f"), Color("#e2b04a"),
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261218
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var built: Array = []
	var side_i := 0
	for side in [-1.0, 1.0]:
		var z: float = -6.6 if side < 0.0 else 12.2
		var face: float = z + (2.25 if side < 0.0 else -2.25)
		var win_side: float = 1.0 if side < 0.0 else -1.0
		var x := -116.0
		while x < 172.0:
			var w: float = rng.randf_range(8.5, 15.5)
			var h: float = rng.randf_range(6.4, 15.5)
			if rng.randf() < 0.18:
				h = rng.randf_range(17.0, 24.0)   # برج عالي كل فترة يكسر الإيقاع
			var cx: float = x + w * 0.5
			x += w + rng.randf_range(0.6, 2.2)
			# سيب بلوك الشارع المبني بالإيد (الشقة/الشركة/البقالة/المعرض/المرور/القهوة/الورشة/الجامع/السجل)
			# من غير ما عمارة عشوائية تدخل عليه — دي كانت بتقعد قدام واجهة المعرض
			var span_lo: float = cx - w * 0.5
			var span_hi: float = cx + w * 0.5
			if side < 0.0:
				if span_hi > -9.0 and span_lo < 164.0:
					continue
			elif span_hi > -21.0 and span_lo < 164.0:
				continue
			var tone: Color = tones[rng.randi_range(0, tones.size() - 1)]
			var bare: bool = rng.randf() < 0.32        # طوب عريان من غير محارة
			var base_mat: StandardMaterial3D = brick if bare else (plaster if rng.randf() < 0.65 else stone)
			var mat := base_mat.duplicate() as StandardMaterial3D
			mat.albedo_color = tone if bare else tone.lightened(0.06)
			var depth: float = 4.5 + rng.randf_range(-0.4, 0.6)
			var set_back: float = rng.randf_range(0.0, 0.5) * (-1.0 if side < 0.0 else 1.0)
			var zz: float = z + set_back
			var ff: float = face + set_back
			boxm(world, Vector3(cx, h * 0.5, zz), Vector3(w, h, depth), mat)
			built.append([cx, w, ff, side])
			# سور السطح
			box(world, Vector3(cx, h + 0.16, zz), Vector3(w + 0.3, 0.32, depth + 0.3), tone.darkened(0.18), false)
			# شبابيك الطوابق
			var rows: int = int(maxf(1.0, floor((h - 3.2) / 2.75)))
			var cols: int = int(maxf(2.0, floor((w - 1.4) / 2.1)))
			for r in rows:
				var wy: float = 3.7 + float(r) * 2.75
				for c in cols:
					var wx: float = cx - w * 0.5 + 0.85 + float(c) * ((w - 1.7) / float(maxi(cols - 1, 1)))
					_street_window(windows, window_box, Vector3(wx, wy, ff), 1.02, 1.32, win_side)
				for c2 in cols:
					var sx: float = cx - w * 0.5 + 0.85 + float(c2) * ((w - 1.7) / float(maxi(cols - 1, 1)))
					_det_box(st, Vector3(sx, wy - 0.74, ff - side * 0.07), Vector3(1.24, 0.09, 0.22), Color("#b8b0a0"))
			# شبابيك على الجناب — مبنى في الصف مايبقاش ليه حيطة فاضية في وش اللاعب
			for sx2 in [-1.0, 1.0]:
				var wxx: float = cx + sx2 * (w * 0.5 + 0.03)
				for r3 in 3:
					var wy3: float = 3.9 + float(r3) * 2.9
					if wy3 > h - 1.2:
						break
					for d3 in 2:
						var wz3: float = zz - depth * 0.22 + float(d3) * (depth * 0.44)
						_det_box(st, Vector3(wxx, wy3, wz3), Vector3(0.06, 1.28, 1.00), Color("#9fb6bf"))
						_det_box(st, Vector3(wxx + sx2 * 0.04, wy3 - 0.72, wz3), Vector3(0.10, 0.10, 1.14), Color("#b8b0a0"))
						_det_box(st, Vector3(wxx + sx2 * 0.04, wy3 + 0.70, wz3), Vector3(0.09, 0.09, 1.10), Color("#cfc7b6"))
			# بلكونات بغسيل مفرود على أغلب العمارات
			for r in rows:
				if r == 0 or rng.randf() > 0.72:
					continue
				var by: float = 3.7 + float(r) * 2.75 - 0.66
				var bw: float = w * rng.randf_range(0.42, 0.66)
				var bx: float = cx + rng.randf_range(-w * 0.18, w * 0.18)
				_det_box(st, Vector3(bx, by, ff - side * 0.42), Vector3(bw, 0.14, 0.92), Color("#9a8161"))
				_det_box(st, Vector3(bx, by + 0.58, ff - side * 0.86), Vector3(bw, 0.05, 0.05), Color("#5e594e"))
				var bars: int = int(maxf(3.0, floor(bw / 0.42)))
				for k in bars:
					_det_box(st, Vector3(bx - bw * 0.5 + bw * (float(k) + 0.5) / float(bars), by + 0.30, ff - side * 0.86), Vector3(0.04, 0.56, 0.04), Color("#5e594e"))
				# الغسيل
				var items: int = rng.randi_range(2, 5)
				for k in items:
					var lc: Color = laundry[rng.randi_range(0, laundry.size() - 1)]
					_det_box(st, Vector3(bx - bw * 0.34 + bw * (float(k) + 0.5) / float(maxi(items, 1)), by + 0.28, ff - side * 0.72), Vector3(0.34, rng.randf_range(0.42, 0.62), 0.03), lc)
				# تكييف أو طبق دش على البلكونة
				if rng.randf() < 0.35:
					_det_box(st, Vector3(bx + bw * 0.32, by + 0.30, ff - side * 0.30), Vector3(0.52, 0.40, 0.30), Color("#9aa2a8"))
					for si in 3:
						_det_box(st, Vector3(bx + bw * 0.32, by + 0.20 + si * 0.10, ff - side * 0.45), Vector3(0.44, 0.035, 0.02), Color("#767e84"))
				elif rng.randf() < 0.30:
					_det_box(st, Vector3(bx - bw * 0.30, by + 0.46, ff - side * 0.55), Vector3(0.62, 0.10, 0.62), Color("#b4b0a4"))
			# الطابق الأرضي: محلات وشيش حديد ودروب
			_det_box(st, Vector3(cx, 0.40, ff - side * 0.05), Vector3(w * 0.96, 0.80, 0.1), Color("#9d9384"))
			var bays: int = int(maxf(1.0, floor(w / 3.4)))
			for b in bays:
				var bx2: float = cx - w * 0.5 + w * (float(b) + 0.5) / float(bays)
				if rng.randf() < 0.45:
					# شيش حديد صدي
					_det_box(st, Vector3(bx2, 1.25, ff - side * 0.07), Vector3(1.56, 1.72, 0.09), Color("#6d5643"))
					for sb in 5:
						_det_box(st, Vector3(bx2 - 0.64 + float(sb) * 0.32, 1.25, ff - side * 0.12), Vector3(0.10, 1.66, 0.04), Color("#7d6450"))
				else:
					var ac: Color = awnings[rng.randi_range(0, awnings.size() - 1)]
					# شباك عرض بزجاج وحاجة جوّه
					_det_box(st, Vector3(bx2 - 0.18, 1.34, ff - side * 0.08), Vector3(1.24, 1.24, 0.10), Color("#2b3136"))
					_det_box(st, Vector3(bx2 - 0.18, 1.34, ff - side * 0.13), Vector3(1.10, 1.10, 0.04), Color("#4c6672"))
					for gi in 3:
						_det_box(st, Vector3(bx2 - 0.58 + float(gi) * 0.36, 1.02, ff - side * 0.16), Vector3(0.26, 0.30, 0.12), awnings[(gi + b) % awnings.size()].lightened(0.15))
					_det_box(st, Vector3(bx2 - 0.18, 1.96, ff - side * 0.10), Vector3(1.34, 0.10, 0.16), Color("#6e6a5e"))
					# باب المحل
					_det_box(st, Vector3(bx2 + 0.56, 1.10, ff - side * 0.09), Vector3(0.56, 1.90, 0.10), Color("#5a4632"))
					_det_box(st, Vector3(bx2 + 0.72, 1.16, ff - side * 0.14), Vector3(0.06, 0.16, 0.04), Color("#c9b489"))
					# مظلة + كسوة + كوابيل
					_det_box(st, Vector3(bx2, 2.44, ff - side * 0.46), Vector3(1.94, 0.14, 1.02), ac)
					_det_box(st, Vector3(bx2, 2.20, ff - side * 0.94), Vector3(1.94, 0.40, 0.09), ac.darkened(0.18))
					for e in [-0.96, 0.96]:
						_det_box(st, Vector3(bx2 + e, 2.20, ff - side * 0.52), Vector3(0.09, 0.40, 0.86), ac.darkened(0.10))
					for br in [-0.72, 0.72]:
						_det_bar(st, Vector3(bx2 + br, 2.40, ff - side * 0.12), Vector3(bx2 + br, 2.10, ff - side * 0.82), 0.022, Color("#6b6257"))
					# عتبة
					_det_box(st, Vector3(bx2, 0.12, ff - side * 0.28), Vector3(1.80, 0.12, 0.60), Color("#b5ab96"))
			# طلاء متقشر وشروخ
			for k in rng.randi_range(2, 4):
				_det_box(st, Vector3(cx + rng.randf_range(-w * 0.4, w * 0.4), rng.randf_range(1.2, h - 1.0), ff - side * 0.03), Vector3(rng.randf_range(0.5, 1.6), rng.randf_range(0.4, 1.1), 0.02), tone.darkened(0.14))
			for k in rng.randi_range(1, 3):
				var cy0: float = rng.randf_range(1.6, h - 1.6)
				var cx0: float = cx + rng.randf_range(-w * 0.35, w * 0.35)
				_det_bar(st, Vector3(cx0, cy0, ff - side * 0.04), Vector3(cx0 + rng.randf_range(-1.2, 1.2), cy0 + rng.randf_range(0.9, 2.2), ff - side * 0.04), 0.035, Color("#6b6156"))
		side_i += 1
	# لافتات محلات بأسماء مصرية — ألوان وخامات مختلفة
	var shops := [
		["بقالة الحاج سيد", "بقالة أبو يوسف", "بقالة النصر"],
		["صيدلية النور", "صيدلية الشفاء", "صيدلية الرحمة"],
		["كوافير رامي", "كوافير الأمير", "كوافير سارة"],
		["ميكانيكي أبو كريم", "ميكانيكي الشاطر", "ورشة الحاج فتحي"],
		["مخبز الحرمين", "مخبز الفجر", "فرن الأمل"],
		["عصير القصب", "عصير الشعب", "قهوة القصب"],
		["لحوم بلدي", "جزارة الأسمر", "لحوم الحاج رجب"],
		["موبايلات النصر", "موبايلات الصفوة", "صيانة الموبايل"],
		["كشري التحرير", "كشري التوفيق", "فول وطعمية الزينة"],
	]
	var shop_cols := [
		[Color("#c4553f"), Color("#f6ecd6")], [Color("#2f6f52"), Color("#f2f6ee")],
		[Color("#8a4a6b"), Color("#f8eef2")], [Color("#3c4a55"), Color("#efe6cf")],
		[Color("#b98b32"), Color("#3a2d16")], [Color("#4d7a35"), Color("#f4f7e6")],
		[Color("#a83a30"), Color("#f7ecd9")], [Color("#2d5f8a"), Color("#eef3f8")],
		[Color("#c98a22"), Color("#33240c")],
	]
	var used_types := []   # [x, side, type] عشان مفيش نوعين متقابلين
	var sign_i := 0
	var type_i := 0
	for bi in built.size():
		if bi % 2 != 1:
			continue
		var info: Array = built[bi]
		var ccx: float = info[0]
		var ww: float = info[1]
		var ff2: float = info[2]
		var sside: float = info[3]
		# نختار نوع مش اللي قصاده ولا اللي جنبه
		var pick := type_i % shops.size()
		for attempt in 4:
			var clash := false
			for u in used_types:
				if int(u[2]) == pick and absf(float(u[0]) - ccx) < 13.0:
					clash = true
			if not clash:
				break
			pick = (pick + 1) % shops.size()
		used_types.append([ccx, sside, pick])
		type_i = pick + 1
		var names: Array = shops[pick]
		var nm: String = names[bi % names.size()]
		var cols: Array = shop_cols[pick]
		var board_w: float = maxf(2.9, float(nm.length()) * 0.40 + 0.7)
		_det_box(st, Vector3(ccx - ww * 0.22, 3.05, ff2 - sside * 0.30), Vector3(board_w, 0.84, 0.10), cols[0])
		var lbl := Label3D.new()
		lbl.text = nm
		lbl.font = font_b
		lbl.font_size = 88
		lbl.pixel_size = 0.0048
		lbl.width = 0
		lbl.double_sided = false
		lbl.modulate = cols[1]
		lbl.position = Vector3(ccx - ww * 0.22, 3.05, ff2 - sside * 0.37)
		lbl.rotation.y = PI if sside > 0.0 else 0.0
		world.add_child(lbl)
		sign_i += 1
	# أسلاك كهربا متشابكة فوق الشارع
	for wv in [[-1.9, 7.35], [2.9, 7.15], [0.6, 7.6]]:
		_det_box(st, Vector3(0, wv[1], wv[0]), Vector3(228.0, 0.018, 0.018), Color("#2b2f33"))
	for k in 6:
		var wx0: float = -100.0 + float(k) * 38.0
		_det_bar(st, Vector3(wx0, 8.0, -4.2), Vector3(wx0 + 7.0, 7.3, 9.6), 0.012, Color("#2b2f33"))
		_det_bar(st, Vector3(wx0 + 11.0, 7.7, -4.2), Vector3(wx0 + 4.0, 7.4, 9.6), 0.012, Color("#33383c"))
	# أكشاك على الرصيف
	# كشك ١٤.٠ كان واقف قدام باب معرض العربيات ويغطي الواجهة — اتشال
	for kx in [-48.0, 34.0, -20.0, -86.0]:
		_det_box(st, Vector3(kx, 1.02, -2.9), Vector3(1.7, 2.0, 1.2), Color("#b8ac93"))
		_det_box(st, Vector3(kx, 1.42, -2.26), Vector3(1.3, 0.9, 0.08), Color("#42596b"))
		_det_box(st, Vector3(kx, 2.10, -2.55), Vector3(1.95, 0.10, 1.5), Color("#c25a4a"))
		_det_box(st, Vector3(kx, 0.52, -2.9), Vector3(1.74, 0.10, 1.24), Color("#8f8874"))
	# رصيف متهالك: بلاط مكسور وبقع وكراتين
	for d in 44:
		var dx: float = -110.0 + float(d) * 5.1
		var dz: float = -3.2 if d % 2 == 0 else 9.3
		_det_box(st, Vector3(dx, 0.035, dz), Vector3(rng.randf_range(1.4, 3.6), 0.012, rng.randf_range(0.9, 2.0)), Color("#9c937f"))
	for d in 10:
		var dx2: float = -100.0 + float(d) * 21.0
		_det_box(st, Vector3(dx2, 0.16, -2.4), Vector3(0.62, 0.30, 0.52), Color("#b08a5c"))
		_det_box(st, Vector3(dx2 + 0.7, 0.12, -2.5), Vector3(0.44, 0.22, 0.40), Color("#9a744a"))
	# واجهات تقفل آخر الطريق من الناحيتين
	for ex in [-119.5, 119.5]:
		boxm(world, Vector3(ex, 7.0, 2.0), Vector3(5.0, 14.0, 34.0), plaster, false)
		for wy in [3.4, 6.2, 9.0]:
			for wz in [-7.0, -3.0, 1.0, 5.0, 9.0, 13.0]:
				_street_window(windows, window_box, Vector3(ex - signf(ex) * 2.5, wy, wz), 1.1, 1.4, -1.0 if ex > 0.0 else 1.0, true)
	_batch_commit(st, _detail_mat())

func _det_wheel(st: SurfaceTool, center: Vector3, radius: float, width: float, col: Color) -> void:
	var segs := 10
	var hz := width * 0.5
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := Vector3(cos(a0), sin(a0), 0.0) * radius
		var p1 := Vector3(cos(a1), sin(a1), 0.0) * radius
		var n0 := Vector3(cos(a0), sin(a0), 0.0)
		var n1 := Vector3(cos(a1), sin(a1), 0.0)
		var ring := [
			[center + p0 + Vector3(0, 0, hz), n0],
			[center + p1 + Vector3(0, 0, hz), n1],
			[center + p1 - Vector3(0, 0, hz), n1],
			[center + p0 - Vector3(0, 0, hz), n0],
		]
		for tri in [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]:
			for idx in tri:
				st.set_normal(ring[idx][1])
				st.set_color(col)
				st.add_vertex(ring[idx][0])
		for sgn in [1.0, -1.0]:
			var nn := Vector3(0, 0, sgn)
			var c: Vector3 = center + Vector3(0, 0, sgn * hz)
			var tri_pts := [c, c + p0, c + p1]
			for tri in [[0, 1, 2], [0, 2, 1]]:
				for idx in tri:
					st.set_normal(nn)
					st.set_color(col)
					st.add_vertex(tri_pts[idx])

func _det_bar(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var dir := (b - a)
	if dir.length() < 0.001:
		return
	dir = dir.normalized()
	var ref := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
	var u := dir.cross(ref).normalized() * r
	var v := dir.cross(u).normalized() * r
	var corners := [a + u + v, a + u - v, a - u - v, a - u + v, b + u + v, b + u - v, b - u - v, b - u + v]
	for f in [[0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]:
		var p0: Vector3 = corners[f[0]]
		var p1: Vector3 = corners[f[1]]
		var p2: Vector3 = corners[f[2]]
		var p3: Vector3 = corners[f[3]]
		var n: Vector3 = (p1 - p0).cross(p3 - p0).normalized()
		for p in [p0, p1, p2, p0, p2, p3]:
			st.set_normal(n)
			st.set_color(col)
			st.add_vertex(p)

func _street_entry(pos: Vector3, w: float, h: float, color: Color, double: bool) -> void:
	var frame := Color("#424d4c")
	for x in [-w * 0.48, w * 0.48]:
		box(world, pos + Vector3(x, h * 0.5, 0.07), Vector3(0.085, h, 0.15), frame, false)
	box(world, pos + Vector3(0, h, 0.07), Vector3(w + 0.08, 0.095, 0.14), frame, false)
	box(world, pos + Vector3(0, 0.061, 0.14), Vector3(w + 0.10, 0.083, 0.29), Color("#a59e89"), false)
	if double:
		for side in [-1.0, 1.0]:
			var iw := w * 0.42
			var cx: float = float(side) * w * 0.233
			box(world, pos + Vector3(cx, h * 0.59, 0.10), Vector3(iw, h * 0.67, 0.035), color, false)
			box(world, pos + Vector3(cx, h * 0.71, 0.12), Vector3(iw * 0.92, h * 0.35, 0.01), color.lightened(0.12), false)
			box(world, pos + Vector3(side * 0.12, h * 0.44, 0.16), Vector3(0.039, 0.24, 0.068), Color("#c7c7b6"), false)
		box(world, pos + Vector3(0, h * 0.50, 0.13), Vector3(0.038, h * 0.96, 0.04), frame, false)
	else:
		for y in [h * 0.30, h * 0.71]:
			box(world, pos + Vector3(0, y, 0.11), Vector3(w * 0.70, h * 0.29, 0.036), color.lightened(0.13), false)
		box(world, pos + Vector3(-w * 0.62, h * 0.51, 0.13), Vector3(0.11, 0.245, 0.035), Color("#6f7775"), false)

func _street_surface(tex: Texture2D, world_tiles: float, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := _texmat(tex, Color.WHITE, world_tiles, rough, metal)
	m.uv1_triplanar = true
	m.metallic_specular = 0.0
	return m

func _street_window(st: SurfaceTool, geom: Array, pos: Vector3, w: float, h: float, side := 1.0, turn := false) -> void:
	_window_strip(st, geom, pos, pos, Vector3(w + 0.16, h + 0.16, 0.12), Color("#777d7a"), turn)
	_window_strip(st, geom, pos, pos + Vector3(0, 0, side * 0.066), Vector3(w, h, 0.035), Color("#526d7b"), turn)
	_window_strip(st, geom, pos, pos + Vector3(0, h * 0.23, side * 0.086), Vector3(w * 0.90, h * 0.38, 0.014), Color("#678694"), turn)
	_window_strip(st, geom, pos, pos + Vector3(0, 0, side * 0.099), Vector3(0.048, h, 0.028), Color("#a1a8a4"), turn)
	_window_strip(st, geom, pos, pos + Vector3(0, -0.5 * h - 0.08, side * 0.08), Vector3(w + 0.22, 0.085, 0.26), Color("#b4ac99"), turn)

func _window_strip(st: SurfaceTool, geom: Array, pivot: Vector3, pos: Vector3, size: Vector3, color: Color, turn := false) -> void:
	var vertices: PackedVector3Array = geom[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = geom[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = geom[Mesh.ARRAY_INDEX]
	st.set_color(color)
	for i in indices:
		var vertex := pos + vertices[i] * size
		var normal := normals[i]
		if turn:
			vertex = pivot + (vertex - pivot).rotated(Vector3.UP, PI * 0.5)
			normal = normal.rotated(Vector3.UP, PI * 0.5)
		st.set_normal(normal)
		st.add_vertex(vertex)

func _street_tree(pos: Vector3) -> void:
	cyl(world, pos + Vector3(0, 0.98, 0), 0.13, 1.96, Color("#776148"))
	var offsets := [Vector3(0.05, 2.53, 0), Vector3(-0.32, 2.06, 0.06), Vector3(0.34, 2.18, -0.1)]
	var colors := [Color("#648056"), Color("#536e46"), Color("#6b885b")]
	var leaf_mesh := _sm()
	leaf_mesh.radial_segments = 7
	leaf_mesh.rings = 3
	leaf_mesh.radius = 0.63
	leaf_mesh.height = 1.35
	for i in 3:
		var crown := MeshInstance3D.new()
		crown.mesh = leaf_mesh
		crown.material_override = _mat(colors[i])
		crown.rotation.y = i * 0.66
		crown.position = pos + offsets[i]
		world.add_child(crown)

const CAR_GLB := "res://assets/models/car_sedan.glb"
var _car_scene: PackedScene = null

func _tint_car(mi: MeshInstance3D, col: Color) -> void:
	var mesh: Mesh = mi.mesh
	if mesh == null:
		return
	for i in mesh.get_surface_count():
		var m: Material = mi.get_active_material(i)
		if m is StandardMaterial3D:
			var sm := m as StandardMaterial3D
			var a := sm.albedo_color
			var mx: float = maxf(a.r, maxf(a.g, a.b))
			var mn: float = minf(a.r, minf(a.g, a.b))
			if mx - mn > 0.10 and mx > 0.15:
				var d := sm.duplicate() as StandardMaterial3D
				d.albedo_color = col
				mi.set_surface_override_material(i, d)

func _car(pos: Vector3, color: Color, rot_y: float) -> Node3D:
	var c := Node3D.new()
	c.set_meta("dynamic", true)
	c.position = pos
	c.rotation.y = rot_y
	world.add_child(c)
	if _car_scene == null:
		_car_scene = load(CAR_GLB)
	if _car_scene != null:
		var m2: Node3D = _car_scene.instantiate()
		c.add_child(m2)
		for mi in m2.find_children("*", "MeshInstance3D", true, false):
			var mm := mi as MeshInstance3D
			mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_tint_car(mm, color)
		_add_plates(c, m2)
		return c
	return c

# لوحات معدنية مصرية: لوحة قدام ولوحة ورا.
const PLATE_TEX := [
	"res://assets/plates/plate_1.png", "res://assets/plates/plate_2.png",
	"res://assets/plates/plate_3.png", "res://assets/plates/plate_4.png",
	"res://assets/plates/plate_5.png", "res://assets/plates/plate_6.png",
]
var _plate_mats: Array = []

func _plate_mat(i: int) -> StandardMaterial3D:
	if _plate_mats.is_empty():
		for pth in PLATE_TEX:
			var m := StandardMaterial3D.new()
			m.albedo_texture = load(pth)
			m.albedo_color = Color(1, 1, 1)
			m.roughness = 0.42
			m.metallic = 0.15
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_plate_mats.append(m)
	return _plate_mats[i % _plate_mats.size()]

func _plate_y(c: Node3D, model: Node3D) -> float:
	var ab := AABB()
	var has := false
	var inv: Transform3D = c.global_transform.affine_inverse()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var a: AABB = inv * (m.global_transform * m.get_aabb())
		if has:
			ab = ab.merge(a)
		else:
			ab = a
			has = true
	if not has:
		return 0.50
	return ab.position.y + 0.44

# أبعد نقطة على محور طول العربية عند ارتفاع اللوحة، من فيرتكس الميش نفسه.
# مش الصندوق المحيط — ده اللي كان بيخلي اللوحة عايمة برا الزاوية.
func _body_faces(c: Node3D, model: Node3D, y_want: float, long_x: bool) -> Dictionary:
	var inv: Transform3D = c.global_transform.affine_inverse()
	var amin := 1e9
	var amax := -1e9
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf: Transform3D = inv * m.global_transform
		for si in m.mesh.get_surface_count():
			var arr: Array = m.mesh.surface_get_arrays(si)
			if arr.size() == 0 or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for v in verts:
				var p: Vector3 = xf * v
				if absf(p.y - y_want) > 0.13:
					continue
				var along: float = p.x if long_x else p.z
				amin = minf(amin, along)
				amax = maxf(amax, along)
	if amin > 1e8 or amax < -1e8:
		return {}
	return {"min": amin, "max": amax}

func _add_plates(c: Node3D, model: Node3D) -> void:
	var ab := AABB()
	var has := false
	var inv: Transform3D = c.global_transform.affine_inverse()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var a: AABB = inv * (m.global_transform * m.get_aabb())
		ab = a if not has else ab.merge(a)
		has = true
	if not has:
		return
	var long_x: bool = ab.size.x > ab.size.z
	var y_want: float = ab.position.y + 0.52
	var f := _body_faces(c, model, y_want, long_x)
	if f.is_empty() or absf(float(f["max"]) - float(f["min"])) < 0.5:
		y_want = ab.position.y + 0.42
		f = _body_faces(c, model, y_want, long_x)
	var half_len: float = (ab.size.x if long_x else ab.size.z) * 0.5
	if f.is_empty() or absf(float(f["max"]) - float(f["min"])) < 0.5:
		f = {"min": -half_len + 0.08, "max": half_len - 0.08}
	var idx: int = abs(int(c.position.x * 7.0 + c.position.z * 13.0))
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.62, 0.19)
	var lo := float(f["min"]) - 0.03
	var hi := float(f["max"]) + 0.03
	for side in [1, -1]:
		var q := MeshInstance3D.new()
		q.name = "PlateRear" if side > 0 else "PlateFront"
		q.mesh = mesh
		q.material_override = _plate_mat(idx)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var along: float = hi if side > 0 else lo
		if long_x:
			q.position = Vector3(along, y_want, 0.0)
			q.rotation.y = PI * 0.5 if side > 0 else -PI * 0.5
		else:
			q.position = Vector3(0.0, y_want, along)
			q.rotation.y = 0.0 if side > 0 else PI
		c.add_child(q)

# ===== التلاشي: مسار واحد مضمون — كل تويين على fade_rect بيمر من هنا =====
func _fade(a: float, dur: float) -> void:
	if fade_rect == null:
		return
	if _fade_tw != null and _fade_tw.is_valid():
		_fade_tw.kill()
	fade_rect.visible = true
	if a <= 0.001:
		# الرجوع للشفافية: تويين + تأكيد نهائي في الكولباك (صفر بالظبط + إخفاء)
		_fade_tw = create_tween()
		_fade_tw.tween_property(fade_rect, "color:a", 0.0, dur)
		_fade_tw.tween_callback(func():
			if fade_rect != null:
				fade_rect.color.a = 0.0
				fade_rect.visible = false)
	else:
		_fade_tw = create_tween()
		_fade_tw.tween_property(fade_rect, "color:a", a, dur)

func _fade_clear(reason: String) -> void:
	if _fade_tw != null and _fade_tw.is_valid():
		_fade_tw.kill()
	if fade_rect != null:
		fade_rect.color.a = 0.0
		fade_rect.visible = false
	if fade_lbl != null:
		fade_lbl.visible = false
	if fade_timer != null:
		fade_timer.stop()
	fade_stuck_t = 0.0
	_log("FADE CLEAR (" + reason + ")")

func _fade_timeout() -> void:
	# ٣ ثواني ومفيش مشهد مبني: نشيل الطبقة ونكمّل، الشاشة عمرها ما تفضل مظلمة
	_fade_clear("watchdog")
	if controls_locked:
		controls_locked = false
	_show_toast("المشهد اتأخر شوية — كمّلنا.", 3.0)
	_log("FADE WATCHDOG fired")

func _set_world_active(w: Node3D, on: bool) -> void:
	# مش كفاية visible=false: الأجسام الفيزيائية بتفضل شغالة في الفراغ
	# فحيطان العالم القديم كانت بتقفل على اللاعب. بنعزلها بالكامل.
	if w == null or not is_instance_valid(w):
		return
	w.visible = on
	for n in w.find_children("*", "CollisionObject3D", true, false):
		var co := n as CollisionObject3D
		if on:
			if co.has_meta("lyr"):
				co.collision_layer = int(co.get_meta("lyr"))
				co.collision_mask = int(co.get_meta("msk"))
		else:
			co.set_meta("lyr", co.collision_layer)
			co.set_meta("msk", co.collision_mask)
			co.collision_layer = 0
			co.collision_mask = 0

func _go_to(loc: String) -> void:
	if controls_locked or loc == location:
		return
	# المشهد مبني ومحفوظ؟ نبدّل الظهور بس — مفيش بناء ومفيش شاشة سودة ولا تعليقة
	if _worlds.has(loc) and is_instance_valid(_worlds[loc]):
		_log("GO -> %s (cached)" % loc)
		if world != null and is_instance_valid(world):
			_set_world_active(world, false)
			_worlds[location] = world
		world = _worlds[loc]
		_set_world_active(world, true)
		_obj_reattach()
		location = loc
		if loc == "home":
			home_door_mi = _home_door_ref
			if home_door_mi != null and is_instance_valid(home_door_mi):
				home_door_mi.rotation.y = HOME_DOOR_OPEN
		elif loc == "street":
			home_door_mi = null
		daylight.visible = loc != "home" and loc != "shop"
		daylight.light_specular = 0.0 if loc == "street" else 0.5
		daylight.light_energy = 0.85 if loc == "street" else 1.15
		_apply_time_of_day(true)
		player.position = Vector3(-4.6, 0.86, -1.3) if loc == "street" else Vector3(0.6, 0.86, 0.35)
		yaw = -1.5 if loc == "street" else 0.0
		player.velocity = Vector3.ZERO
		player.rotation.y = yaw
		_spawn_check(loc)
		_setup_targets()
		ap_yaw_target = yaw
		ap_pitch_target = pitch
		if sfx:
			sfx.set_street(loc == "street")
		controls_locked = false
		return
	controls_locked = true
	_log("GO -> " + loc)
	_wd("go:" + loc + ":fade")
	if fade_lbl:
		fade_lbl.text = "بجهّز المكان…"
		fade_lbl.visible = true
	if sfx:
		sfx.play_door()
	_fade(1.0, 0.3)
	if fade_timer != null:
		fade_timer.start(3.0)
	# الباب بيتقفل وراك وانت خارج من الشقة (مش بيفضل مفتوح)
	var leaving_home: bool = location == "home" and loc != "home" and home_door_mi != null and is_instance_valid(home_door_mi)
	if leaving_home:
		_door_tw = create_tween()
		_door_tw.tween_property(home_door_mi, "rotation:y", 0.0, 0.30)
		_log("DOOR closing behind")
	await get_tree().create_timer(0.50 if leaving_home else 0.36).timeout
	await get_tree().process_frame
	await get_tree().process_frame
	_wd("go:" + loc + ":free")
	if _door_tw != null and _door_tw.is_valid():
		_door_tw.kill()
	_door_tw = null
	home_door_mi = null
	var kept_world := false
	if world:
		# بنحتفظ بالمشهد بدل ما نحرره: البناء هو اللي بيعمل التعليقة والشاشة السودة
		_set_world_active(world, false)
		_worlds[location] = world
		if location == "home":
			_home_door_ref = home_door_mi
		kept_world = true
		world = null
	if not kept_world:
		# المشهد القديم اتحرر فعلاً — لازم المراجع تتصفر
		police_car = null
		_police_pos_ready = false
		police_lights.clear()
		vehicle = null
		traffic = null
		bus_body = null
		mugger = null
		refl_probe = null
		ceil_mi = null
	_wd("go:" + loc + ":build")
	location = loc
	if not kept_world:
		npcs.clear()
	daylight.visible = loc != "home" and loc != "shop"
	_apply_time_of_day(true)
	daylight.light_specular = 0.0 if loc == "street" else 0.5
	daylight.light_energy = 0.85 if loc == "street" else 1.15
	if loc == "home":
		_build_home()
		# نقطة فاضية: نص الأوضة على السجادة، بعيدة عن الكنبة والسرير والمكتب والترابيزة
		player.position = Vector3(0.6, 0.86, 0.35)
		yaw = 0.0
	elif loc == "shop":
		_build_shop()
		player.position = Vector3(0, 0.86, 3.0)
		yaw = 0.0
	elif loc == "office":
		_build_office()
		player.position = Vector3(0, 0.86, 3.4)
		yaw = 0.0
	elif loc == "cafe":
		_build_cafe()
		player.position = Vector3(0, 0.86, 4.6)
		yaw = 0.0
	elif loc == "garage":
		_build_garage()
		player.position = Vector3(0, 0.86, 5.6)
		yaw = 0.0
	elif loc == "mosque":
		_build_mosque()
		player.position = Vector3(0, 0.86, 6.2)
		yaw = 0.0
	elif loc == "civil":
		_build_civil()
		player.position = Vector3(0, 0.86, 6.6)
		yaw = 0.0
	else:
		_build_street()
		player.position = Vector3(-4.6, 0.86, -1.3)
		yaw = -1.5
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw
	if loc == "home" and home_door_mi != null and is_instance_valid(home_door_mi):
		# الداخل: الباب كان مقفول، بيفتح في نص ثانية بعد ما تعدّي
		home_door_mi.rotation.y = 0.0
		var otw := create_tween()
		otw.tween_property(home_door_mi, "rotation:y", HOME_DOOR_OPEN, 0.5)
		_log("DOOR opening")
	_spawn_check(loc)
	ap_yaw_target = yaw
	ap_pitch_target = pitch
	_wd("go:" + loc + ":built")
	if sfx:
		sfx.set_street(loc == "street")
	_setup_targets()
	if loc == "street" and _is_night() and int(stats.get("night_day", 0)) != day:
		_build_npc("karim", Vector3(9.6, 0.0, -1.9), 0.0)
	if fade_lbl:
		fade_lbl.visible = false
	_obj_reattach()
	if world == null or world.get_child_count() < 3:
		_log("BUILD EMPTY: " + loc)
		_show_toast("المشهد مبناش كامل — بنكمّل.", 3.0)
	_fade(0.0, 0.4)
	if fade_timer != null:
		fade_timer.stop()
	controls_locked = false
	if loc == "home":
		_show_toast("رجعت الشقة.", 2.2)
	elif loc == "office":
		_show_toast("جوه TechNova. كمبيوتر الشغل قدامك، ومكتب المدير على الشمال.", 3.5)
	elif loc == "shop":
		_show_toast("البقالة. الأرفف قدامك، والكاشير على اليمين.", 3.5)
	elif loc == "cafe":
		_show_toast("قهوة الأسطى رجب. الكاشير قدامك، والطربيزات على اليمين.", 3.5)
	elif loc == "garage":
		_show_toast("الورشة. الأسطى سيد قدامك، والعِدة على الحيطة.", 3.5)
	elif loc == "mosque":
		_show_toast("الجامع. المحراب قدامك، والسجادة فُرشت.", 3.5)
	elif loc == "civil":
		_show_toast("السجل المدني. الزحمة على الشبابيك، والطابور مش بيمشي بسرعة.", 4.0)
	else:
		_show_toast("الشارع. الشركة والبقالة قصادك، وباب الشقة وراك.", 3.5)

# ============ جوه الشركة ============
func _build_office() -> void:
	world = Node3D.new()
	world.name = "Office"
	add_child(world)
	var W := 7.0
	var D := 5.0
	var H := 3.4

	box(world, Vector3(0, -0.1, 0), Vector3(W * 2, 0.2, D * 2), Color("#8b96a0"))
	box(world, Vector3(0, H + 0.1, 0), Vector3(W * 2, 0.2, D * 2), Color("#f4f6f4"), false)
	box(world, Vector3(0, H / 2, -D), Vector3(W * 2, H, 0.2), Color("#eef1ef"))
	box(world, Vector3(-W, H / 2, 0), Vector3(0.2, H, D * 2), Color("#eef1ef"))
	box(world, Vector3(W, H / 2, 0), Vector3(0.2, H, D * 2), Color("#eef1ef"))
	box(world, Vector3(-4.0, H / 2, D), Vector3(6.0, H, 0.2), Color("#eef1ef"))
	box(world, Vector3(4.0, H / 2, D), Vector3(6.0, H, 0.2), Color("#eef1ef"))
	box(world, Vector3(0, 2.95, D), Vector3(2.0, 0.9, 0.2), Color("#eef1ef"), false)
	for wx in [-4.6, -1.6, 1.4]:
		box(world, Vector3(wx, 2.1, -D + 0.12), Vector3(2.4, 1.5, 0.08), Color("#a9cfdd"), false)
		# شارع باين من الشباك: عمارات ومبانٍ بعيدة
		box(world, Vector3(wx - 0.55, 1.72, -D + 0.06), Vector3(0.9, 0.72, 0.03), Color("#8fa6ad"), false)
		box(world, Vector3(wx + 0.62, 1.58, -D + 0.06), Vector3(0.72, 0.46, 0.03), Color("#9db2b8"), false)
		box(world, Vector3(wx + 0.05, 1.40, -D + 0.06), Vector3(2.2, 0.10, 0.03), Color("#7d949c"), false)
		box(world, Vector3(wx, 2.1, -D + 0.16), Vector3(0.08, 1.5, 0.04), Color("#f4f6f4"), false)
	box(world, Vector3(-0.6, 0.02, 0.2), Vector3(7.0, 0.03, 4.0), Color("#9aa7b0"), false)
	_build_npc("boss", Vector3(5.2, 0.0, -2.05), 0.0)
	for lz in [-2.2, 1.6]:
		box(world, Vector3(-0.6, H - 0.06, lz), Vector3(2.6, 0.06, 0.5), Color("#fff6dd"), false, true)
		var ol := OmniLight3D.new()
		ol.position = Vector3(-0.6, H - 0.2, lz)
		ol.light_energy = 0.85
		ol.omni_range = 9.0
		ol.light_color = Color("#fff2d8")
		world.add_child(ol)

	box(world, Vector3(-4.4, 0.5, 3.2), Vector3(3.0, 1.0, 0.9), Color("#d8cfbe"))
	box(world, Vector3(-4.4, 1.03, 3.2), Vector3(3.2, 0.08, 1.0), Color("#f0e8d8"), false)
	box(world, Vector3(-4.4, 1.12, 3.15), Vector3(0.5, 0.12, 0.3), Color("#3d4a52"), false)
	cyl(world, Vector3(-6.2, 0.9, 2.6), 0.22, 1.8, Color("#6d8f6a"))
	box(world, Vector3(-6.2, 2.0, 2.6), Vector3(1.0, 1.0, 1.0), Color("#5d8f57"), false)
	var s_rec := Label3D.new()
	s_rec.text = "الاستقبال"
	s_rec.font = font_b
	s_rec.font_size = 90
	s_rec.pixel_size = 0.006
	s_rec.width = 0
	s_rec.modulate = Color("#5a6b75")
	s_rec.position = Vector3(-4.4, 1.9, 2.85)
	s_rec.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s_rec.double_sided = false
	world.add_child(s_rec)

	for dx in [-2.6, 0.6]:
		for dz in [-0.6, -2.6]:
			box(world, Vector3(dx, 0.74, dz), Vector3(1.7, 0.08, 0.85), Color("#e6ddcb"))
			box(world, Vector3(dx - 0.75, 0.37, dz), Vector3(0.08, 0.74, 0.75), Color("#c9c0ae"), false)
			box(world, Vector3(dx + 0.75, 0.37, dz), Vector3(0.08, 0.74, 0.75), Color("#c9c0ae"), false)
			box(world, Vector3(dx, 1.05, dz - 0.22), Vector3(0.62, 0.42, 0.06), Color("#2c3438"), false)
			box(world, Vector3(dx, 1.05, dz - 0.19), Vector3(0.54, 0.34, 0.02), Color("#8fd0c8"), false, true)
			box(world, Vector3(dx, 0.8, dz + 0.16), Vector3(0.5, 0.03, 0.18), Color("#3a4247"), false)
			box(world, Vector3(dx, 0.42, dz + 0.85), Vector3(0.55, 0.1, 0.55), Color("#3f6f7a"), false)
			box(world, Vector3(dx, 0.72, dz + 1.1), Vector3(0.55, 0.6, 0.1), Color("#3f6f7a"), false)

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.74, 0.85, 0.89, 0.26)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_mat.roughness = 0.12
	var g1 := box(world, Vector3(3.5, H / 2, -2.0), Vector3(0.08, H, 6.0), Color("#bcd6e0"), false)
	g1.material_override = glass_mat
	var g2 := box(world, Vector3(3.5, H / 2, 2.4), Vector3(0.08, H, 1.2), Color("#bcd6e0"), false)
	g2.material_override = glass_mat
	box(world, Vector3(3.5, 1.1, 1.6), Vector3(0.1, 2.2, 1.0), Color("#7f9aa6"), false)
	box(world, Vector3(5.6, 0.76, -1.2), Vector3(2.0, 0.1, 1.0), Color("#8a6a4a"))
	box(world, Vector3(5.6, 0.38, -1.2), Vector3(1.9, 0.7, 0.9), Color("#7a5c40"), false)
	box(world, Vector3(5.6, 1.05, -1.4), Vector3(0.6, 0.4, 0.06), Color("#2c3438"), false)
	# أوراق ولمبة على مكتب المدير
	box(world, Vector3(6.05, 0.795, -0.85), Vector3(0.30, 0.02, 0.22), Color("#f2efe6"), false)
	box(world, Vector3(6.05, 0.815, -0.85), Vector3(0.28, 0.02, 0.20), Color("#ffffff"), false)
	box(world, Vector3(5.15, 0.80, -0.80), Vector3(0.16, 0.03, 0.16), Color("#3a4247"), false)
	box(world, Vector3(5.15, 0.93, -0.80), Vector3(0.04, 0.26, 0.04), Color("#4a545a"), false)
	box(world, Vector3(5.15, 1.06, -0.80), Vector3(0.24, 0.10, 0.20), Color("#e8dcc0"), false, true)
	# دولاب ملفات وكرسي فاضي
	box(world, Vector3(6.35, 0.62, 1.35), Vector3(0.70, 1.24, 0.55), Color("#9aa6ab"))
	for fy in [0.32, 0.72, 1.06]:
		box(world, Vector3(6.35, fy, 1.08), Vector3(0.60, 0.06, 0.04), Color("#7d8a90"), false)
	box(world, Vector3(4.55, 0.42, -2.85), Vector3(0.52, 0.10, 0.52), Color("#3f6f7a"), false)
	box(world, Vector3(4.55, 0.72, -3.10), Vector3(0.52, 0.60, 0.10), Color("#3f6f7a"), false)
	box(world, Vector3(5.6, 1.05, -1.37), Vector3(0.52, 0.32, 0.02), Color("#9fd3cc"), false, true)
	box(world, Vector3(5.6, 0.45, 0.1), Vector3(0.6, 0.1, 0.6), Color("#3a4a52"), false)
	box(world, Vector3(5.6, 0.75, 0.35), Vector3(0.6, 0.6, 0.1), Color("#3a4a52"), false)
	cyl(world, Vector3(6.4, 0.9, -3.8), 0.22, 1.8, Color("#6d8f6a"))
	# نبات في أصيص بدل المكعب الأخضر
	box(world, Vector3(6.4, 0.28, -3.8), Vector3(0.44, 0.56, 0.44), Color("#8d6a4a"))
	box(world, Vector3(6.4, 0.58, -3.8), Vector3(0.50, 0.06, 0.50), Color("#6f5238"), false)
	for vx in [-0.22, 0.0, 0.22]:
		for vy in [0.0, 0.26]:
			box(world, Vector3(6.4 + vx, 0.86 + vy, -3.8), Vector3(0.26, 0.34, 0.26), Color("#4f7f4a"), false)
	box(world, Vector3(6.4, 1.28, -3.8), Vector3(0.34, 0.30, 0.34), Color("#5d8f57"), false)
	var s_mgr := Label3D.new()
	s_mgr.text = "مكتب المدير"
	s_mgr.font = font_b
	s_mgr.font_size = 64
	s_mgr.pixel_size = 0.0035
	s_mgr.width = 0
	s_mgr.modulate = Color("#4d5f69")
	s_mgr.position = Vector3(5.2, 2.55, -4.86)
	s_mgr.double_sided = false
	world.add_child(s_mgr)

	box(world, Vector3(-6.3, 0.55, -3.6), Vector3(0.7, 1.1, 0.7), Color("#dfe6e8"))
	box(world, Vector3(-6.3, 1.15, -3.6), Vector3(0.45, 0.2, 0.45), Color("#8fb8cc"), false)
	box(world, Vector3(-0.6, 1.9, -D + 0.14), Vector3(1.6, 1.0, 0.06), Color("#c9b58a"), false)
	cyl(world, Vector3(2.4, 0.4, 3.6), 0.26, 0.8, Color("#5d7f8c"))


# ===== تفاصيل الشارع: كلها بتتجمّع في ميش واحد عشان الـdraw calls =====
func _detail_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.78
	mat.metallic_specular = 0.35
	return mat

func _det_box(st: SurfaceTool, c: Vector3, sz: Vector3, col: Color) -> void:
	var h := sz * 0.5
	var faces := [
		[Vector3(0, 0, 1), Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
		[Vector3(0, 0, -1), Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
		[Vector3(1, 0, 0), Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)],
		[Vector3(-1, 0, 0), Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
		[Vector3(0, 1, 0), Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)],
		[Vector3(0, -1, 0), Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var a: Vector3 = c + Vector3(f[1].x * h.x, f[1].y * h.y, f[1].z * h.z)
		var b: Vector3 = c + Vector3(f[2].x * h.x, f[2].y * h.y, f[2].z * h.z)
		var d: Vector3 = c + Vector3(f[3].x * h.x, f[3].y * h.y, f[3].z * h.z)
		var e: Vector3 = c + Vector3(f[4].x * h.x, f[4].y * h.y, f[4].z * h.z)
		for v in [a, b, d, a, d, e]:
			st.set_normal(n)
			st.set_color(col)
			st.add_vertex(v)

func _street_details() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb := Color("#cdc5b2")
	var paint := Color("#efe9d8")
	var dark := Color("#3c4046")
	var metal := Color("#6b7178")
	# أرصفة بحرف بارز
	_det_box(st, Vector3(0, 0.075, -0.16), Vector3(46.0, 0.15, 0.24), curb)
	_det_box(st, Vector3(0, 0.075, 7.02), Vector3(46.0, 0.15, 0.24), curb)
	# خطوط تقسيم الطريق على طول الشارع
	for d in 41:
		_det_box(st, Vector3(-100.0 + d * 5.0, 0.02, 3.4), Vector3(2.4, 0.02, 0.16), paint)
	# بلاعات
	for m in [Vector3(2.2, 0.015, 4.2), Vector3(-7.4, 0.015, 1.4), Vector3(9.6, 0.015, 3.2)]:
		# غطا بلاعة معدني: إطار غامق + قرص أفتح + شرايط — كان بيبان كخرم أسود
		_det_box(st, m, Vector3(0.78, 0.035, 0.78), Color("#33373b"))
		_det_box(st, m + Vector3(0, 0.020, 0), Vector3(0.64, 0.022, 0.64), Color("#5b6167"))
		for si in 4:
			_det_box(st, m + Vector3(-0.21 + float(si) * 0.14, 0.026, 0), Vector3(0.045, 0.014, 0.56), Color("#6f767c"))
	# عتبات شبابيك العمارة اللي على الشمال
	for fy in 3:
		for fx in 3:
			var wx := -6.6 + fx * 2.1
			var wy := 2.6 + fy * 3.0
			_det_box(st, Vector3(wx, wy - 0.76, -4.36), Vector3(1.30, 0.10, 0.22), Color("#d8cfba"))
	# وحدات تكييف على الواجهات
	for ac in [Vector3(-6.9, 4.3, -4.30), Vector3(-2.7, 2.2, -4.30), Vector3(6.2, 5.2, -4.28), Vector3(9.8, 3.4, -4.28)]:
		_det_box(st, ac, Vector3(0.62, 0.44, 0.34), Color("#cfd3d6"))
		_det_box(st, ac + Vector3(0, 0, 0.19), Vector3(0.46, 0.30, 0.04), Color("#8d959b"))
	# بلكونات على العمارة اللي في الآخر
	for bx in [-15.0, 0.0, 13.0]:
		_det_box(st, Vector3(bx, 4.05, 9.42), Vector3(2.10, 0.12, 0.92), Color("#c9c1ad"))
		_det_box(st, Vector3(bx, 4.62, 9.86), Vector3(2.10, 0.06, 0.06), Color("#8f8878"))
		for k in 4:
			_det_box(st, Vector3(bx - 0.85 + k * 0.57, 4.33, 9.86), Vector3(0.05, 0.58, 0.05), Color("#8f8878"))
	# صناديق وزبالة عند البقالة
	_det_box(st, Vector3(12.4, 0.22, -2.6), Vector3(0.6, 0.44, 0.6), Color("#a9713f"))
	_det_box(st, Vector3(13.1, 0.18, -2.5), Vector3(0.5, 0.36, 0.5), Color("#8f5f36"))
	_det_box(st, Vector3(9.9, 0.34, -2.2), Vector3(0.44, 0.68, 0.44), metal)
	# ===== تفاصيل مصرية =====
	var laundry_cols := [Color("#c9564f"), Color("#e8e2d2"), Color("#5f7fa8"), Color("#d9a441"), Color("#8fae7a")]
	for by in [4.05, 7.05]:
		_det_box(st, Vector3(-4.5, by, -4.10), Vector3(3.4, 0.12, 0.9), Color("#c4bba6"))
		_det_box(st, Vector3(-4.5, by + 0.55, -3.68), Vector3(3.4, 0.05, 0.05), Color("#8b8474"))
		for k in 6:
			_det_box(st, Vector3(-5.9 + k * 0.56, by + 0.28, -3.68), Vector3(0.04, 0.52, 0.04), Color("#8b8474"))
		for k in 5:
			var lc: Color = laundry_cols[(k + int(by)) % laundry_cols.size()]
			_det_box(st, Vector3(-5.7 + k * 0.62, by + 0.28, -3.66), Vector3(0.34, 0.44, 0.02), lc)
	for wy in [5.6, 5.95, 6.3]:
		_det_box(st, Vector3(0.2, wy, 2.6), Vector3(0.03, 0.03, 13.8), Color("#24282c"))
		_det_box(st, Vector3(-6.2, wy - 0.15, 2.6), Vector3(0.03, 0.03, 13.8), Color("#24282c"))
	for bx in [-14.0, -1.0, 12.5]:
		_det_box(st, Vector3(bx, 0.055, 3.2), Vector3(0.62, 0.11, 6.6), Color("#4a4f55"))
		_det_box(st, Vector3(bx, 0.105, 3.2), Vector3(0.34, 0.03, 6.6), Color("#e0d9c6"))
	_det_box(st, Vector3(-4.5, 0.32, -4.37), Vector3(7.0, 0.64, 0.06), Color("#a49a86"))
	_det_box(st, Vector3(3.75, 0.32, -4.37), Vector3(6.5, 0.64, 0.06), Color("#9c9384"))
	_det_box(st, Vector3(10.9, 0.30, -4.30), Vector3(4.6, 0.60, 0.06), Color("#b0a691"))
	_det_box(st, Vector3(-12.6, 1.05, -2.30), Vector3(1.70, 2.10, 1.20), Color("#c9c0a8"))
	_det_box(st, Vector3(-12.6, 2.22, -1.90), Vector3(1.95, 0.10, 1.55), Color("#c25a4a"))
	_det_box(st, Vector3(-12.6, 0.55, -2.30), Vector3(1.74, 0.10, 1.24), Color("#8f8874"))
	# غسيل على بلكونات العمارات اللي قصاد الشركة
	for bx in [-15.0, 0.0, 13.0]:
		for k in 4:
			_det_box(st, Vector3(bx - 0.72 + float(k) * 0.48, 4.35, 9.80), Vector3(0.30, 0.42, 0.02), laundry_cols[(k + int(bx)) % laundry_cols.size()])
	# طلاء متقشر وشروخ على واجهة عمارة الطوب
	for patch in [Vector3(-6.0, 8.4, -4.40), Vector3(-2.9, 5.6, -4.40), Vector3(-5.4, 2.2, -4.40), Vector3(-1.6, 9.6, -4.40)]:
		_det_box(st, patch, Vector3(1.5, 0.9, 0.02), Color("#9b7f68"))
	for cr in [[Vector3(-7.2, 3.2, -4.39), Vector3(-6.2, 5.1, -4.39)], [Vector3(-3.4, 6.4, -4.39), Vector3(-2.5, 8.4, -4.39)], [Vector3(-5.9, 8.9, -4.39), Vector3(-5.1, 10.4, -4.39)]]:
		_det_bar(st, cr[0], cr[1], 0.03, Color("#6b6156"))
	# شروخ ووسخ على واجهات الجنوب
	for cr in [[Vector3(-11.0, 4.6, 9.50), Vector3(-10.2, 6.4, 9.50)], [Vector3(2.4, 3.4, 10.00), Vector3(3.2, 5.2, 10.00)]]:
		_det_bar(st, cr[0], cr[1], 0.03, Color("#6b6156"))
	for patch in [Vector3(-13.4, 6.6, 9.48), Vector3(1.2, 4.9, 9.98), Vector3(12.2, 7.4, 9.66)]:
		_det_box(st, patch, Vector3(1.3, 0.8, 0.02), Color("#a08f7a"))
	# صندوق كهرباء على الرصيف
	_det_box(st, Vector3(-11.5, 0.45, -1.2), Vector3(0.7, 0.9, 0.45), Color("#7d8a7a"))
	_batch_commit(st, _detail_mat())

# ============ عربيات الشارع (زحمة) ============
var traffic: Node3D

func _build_traffic() -> void:
	traffic = Node3D.new()
	traffic.name = "Traffic"
	traffic.set_script(load("res://scripts/traffic.gd"))
	world.add_child(traffic)
	for spec in [
		{"kind": "sedan", "x": -60.0, "dir": 1, "speed": 8.6},
		{"kind": "bus", "x": 112.0, "dir": -1, "speed": 6.4},
		{"kind": "tuktuk", "x": -40.0, "dir": 1, "speed": 5.4},
		{"kind": "sedan", "x": 72.0, "dir": -1, "speed": 8.0},
		{"kind": "tuktuk", "x": -34.0, "dir": -1, "speed": 4.6},
		{"kind": "sedan", "x": -95.0, "dir": 1, "speed": 10.5},
		{"kind": "sedan", "x": 52.0, "dir": -1, "speed": 11.0},
	]:
		var dir: int = spec["dir"]
		var lane: float = 5.35 if dir > 0 else 1.55
		if spec["kind"] == "tuktuk":
			lane = 6.05 if dir > 0 else 0.85
		var v := _make_traffic_vehicle(spec["kind"], float(spec["x"]), lane, dir)
		traffic.add_mover(v, dir, float(spec["speed"]), lane)

func _make_traffic_vehicle(kind: String, x: float, lane: float, dir: int) -> Node3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = true
	body.position = Vector3(x, 0.16, lane)
	body.rotation.y = PI if dir < 0 else 0.0
	var size := Vector3(5.0, 2.0, 1.92)
	if kind == "bus":
		size = Vector3(10.2, 2.9, 2.5)
	elif kind == "tuktuk":
		size = Vector3(2.45, 1.62, 1.28)
	elif kind == "sedan":
		size = Vector3(4.4, 1.35, 1.82)
	var col := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = Vector3(size.x, size.y, size.z)
	col.shape = shp
	col.position = Vector3(0, size.y * 0.5 + 0.12, 0)
	body.add_child(col)
	if kind == "sedan" or kind == "bus" or kind == "tuktuk":
		var path := "res://assets/models/car_sedan.glb"
		if kind == "bus":
			path = "res://assets/models/bus.glb"
		elif kind == "tuktuk":
			path = "res://assets/models/tuktuk.glb"
		var ps: PackedScene = load(path)
		if ps != null:
			var asset: Node3D = ps.instantiate()
			_fit_sedan(asset, 4.40 if kind == "sedan" else (2.45 if kind == "tuktuk" else 10.60))
			for mi in asset.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			body.add_child(asset)
			return body
	if kind == "sedan":
		var asset2 := load("res://assets/tripo/sedan.glb").instantiate() as Node3D
		_fit_sedan(asset2, 4.36)
		_dust_materials(asset2, Color(0.80, 0.77, 0.72), 0.35)
		body.add_child(asset2)
	else:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_vehicle_shape(st, kind)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _detail_mat()
		body.add_child(mi)
	return body

func _vehicle_shape(st: SurfaceTool, kind: String) -> void:
	var dark := Color("#2b2f33")
	var glass := Color("#3d5560")
	var tyre := Color("#1e2124")
	if kind == "microbus":
		var white := Color("#eef1ee")
		var blue := Color("#2f6fa8")
		# بودي
		_det_box(st, Vector3(0, 1.16, 0), Vector3(4.90, 1.10, 1.80), white)
		_det_box(st, Vector3(0, 1.86, 0), Vector3(4.70, 0.44, 1.74), white)
		_det_box(st, Vector3(0, 0.92, 0), Vector3(4.92, 0.16, 1.82), blue)
		# شبابيك جانبية بإطارات
		_det_box(st, Vector3(0, 1.60, 0), Vector3(4.10, 0.50, 1.84), Color("#3d5560"))
		for f in 5:
			_det_box(st, Vector3(-1.70 + float(f) * 0.86, 1.60, 0), Vector3(0.08, 0.54, 1.88), white)
		# زجاج أمامي وخلفي
		_det_box(st, Vector3(2.42, 1.56, 0), Vector3(0.10, 0.62, 1.62), Color("#3d5560"))
		_det_box(st, Vector3(-2.42, 1.52, 0), Vector3(0.08, 0.56, 1.56), Color("#3d5560"))
		# إكصدامات وفوانيس
		_det_box(st, Vector3(2.50, 0.62, 0), Vector3(0.16, 0.26, 1.78), Color("#b9bcbd"))
		_det_box(st, Vector3(-2.50, 0.62, 0), Vector3(0.16, 0.26, 1.78), Color("#b9bcbd"))
		for wz in [-0.66, 0.66]:
			_det_box(st, Vector3(2.50, 0.94, wz), Vector3(0.10, 0.22, 0.34), Color("#f2e6c2"))
			_det_box(st, Vector3(-2.50, 0.96, wz), Vector3(0.10, 0.20, 0.30), Color("#b8352c"))
		# مرايا
		for wz in [-1.02, 1.02]:
			_det_box(st, Vector3(2.16, 1.62, wz), Vector3(0.16, 0.20, 0.14), Color("#3c4145"))
		# عجل بارز بره البودي + كوات
		for wz in [-0.94, 0.94]:
			for wx in [-1.58, 1.62]:
				_det_wheel(st, Vector3(wx, 0.38, wz), 0.38, 0.24, Color("#17191c"))
				_det_wheel(st, Vector3(wx, 0.38, wz - signf(wz) * 0.06), 0.19, 0.16, Color("#8b9094"))
				_det_box(st, Vector3(wx, 0.80, wz), Vector3(0.94, 0.20, 0.20), Color("#2a2d30"))
		# لافتة الميكروباص
		_det_box(st, Vector3(2.46, 2.16, 0), Vector3(0.14, 0.22, 1.30), Color("#c9d4d0"))
	elif kind == "bus":
		var red := Color("#b8433a")
		var cream := Color("#e9e3d4")
		var glass2 := Color("#3a4f5c")
		_det_box(st, Vector3(0, 0.92, 0), Vector3(9.60, 0.92, 2.42), red)
		_det_box(st, Vector3(0, 2.02, 0), Vector3(9.60, 1.34, 2.42), cream)
		_det_box(st, Vector3(0, 2.04, 0), Vector3(8.90, 0.70, 2.44), glass2)
		for f in 8:
			_det_box(st, Vector3(-3.85 + float(f) * 1.10, 2.04, 0), Vector3(0.09, 0.74, 2.46), cream)
		_det_box(st, Vector3(0, 2.70, 0), Vector3(9.70, 0.12, 2.36), cream)
		_det_box(st, Vector3(4.80, 1.86, 0), Vector3(0.08, 1.30, 2.10), glass2)
		_det_box(st, Vector3(4.80, 1.86, 0), Vector3(0.10, 1.34, 0.10), cream)
		_det_box(st, Vector3(-4.80, 1.80, 0), Vector3(0.08, 1.10, 2.00), glass2)
		_det_box(st, Vector3(4.84, 0.60, 0), Vector3(0.16, 0.32, 2.40), Color("#9aa0a3"))
		_det_box(st, Vector3(-4.84, 0.60, 0), Vector3(0.16, 0.32, 2.40), Color("#9aa0a3"))
		for wz in [-0.86, 0.86]:
			_det_box(st, Vector3(4.86, 0.96, wz), Vector3(0.10, 0.24, 0.40), Color("#f2e6c2"))
			_det_box(st, Vector3(-4.86, 0.98, wz), Vector3(0.10, 0.22, 0.36), Color("#b8352c"))
		for wz in [-1.22, 1.22]:
			for wx in [-3.20, 3.20]:
				_det_wheel(st, Vector3(wx, 0.48, wz), 0.48, 0.26, Color("#17191c"))
				_det_wheel(st, Vector3(wx, 0.48, wz - signf(wz) * 0.07), 0.24, 0.18, Color("#8b9094"))
				_det_box(st, Vector3(wx, 1.00, wz), Vector3(1.22, 0.24, 0.20), Color("#2b2e31"))
		_det_box(st, Vector3(-0.4, 2.80, 0), Vector3(3.0, 0.12, 1.5), Color("#d8d2c2"))
	else:  # توك توك
		var red2 := Color("#b6392f")
		var black := Color("#26292c")
		var glass2 := Color("#43596a")
		# الشاسيه والأرضية
		_det_box(st, Vector3(0, 0.50, 0), Vector3(2.30, 0.14, 1.10), black)
		# المقدمة والكبوت
		_det_box(st, Vector3(0.92, 0.86, 0), Vector3(0.62, 0.56, 1.02), red2)
		_det_box(st, Vector3(1.14, 1.24, 0), Vector3(0.10, 0.28, 0.92), black)
		# الزجاج الأمامي
		_det_box(st, Vector3(0.66, 1.34, 0), Vector3(0.06, 0.66, 0.94), glass2)
		_det_box(st, Vector3(0.62, 1.72, 0), Vector3(0.10, 0.08, 1.02), black)
		# الصالون والكنبة
		_det_box(st, Vector3(-0.55, 0.78, 0), Vector3(1.10, 0.34, 1.06), Color("#3a3d40"))
		_det_box(st, Vector3(-1.02, 1.08, 0), Vector3(0.16, 0.52, 1.06), Color("#4a4d50"))
		# جوانب الصالون
		for wz in [-0.58, 0.58]:
			_det_box(st, Vector3(-0.45, 1.10, wz), Vector3(1.60, 0.78, 0.06), red2)
		# السقف
		_det_box(st, Vector3(-0.35, 1.62, 0), Vector3(1.95, 0.10, 1.34), red2)
		_det_box(st, Vector3(-0.35, 1.70, 0), Vector3(1.60, 0.08, 1.10), Color("#8f2f28"))
		# الخلف
		_det_box(st, Vector3(-1.22, 1.02, 0), Vector3(0.10, 0.92, 1.20), red2)
		# العجل: واحد قدام واتنين ورا
		_det_wheel(st, Vector3(1.02, 0.30, 0), 0.28, 0.18, Color("#17191c"))
		for wz in [-0.60, 0.60]:
			_det_wheel(st, Vector3(-0.78, 0.30, wz), 0.28, 0.18, Color("#17191c"))
		# إضاءة
		_det_box(st, Vector3(1.22, 0.92, 0), Vector3(0.06, 0.14, 0.28), Color("#e8d59a"))

func _dust_materials(node: Node3D, tint: Color, extra_rough: float) -> void:
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var src := mi.mesh.surface_get_material(0)
		if src is StandardMaterial3D:
			var dup := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
			dup.albedo_color = Color(dup.albedo_color.r * tint.r, dup.albedo_color.g * tint.g, dup.albedo_color.b * tint.b)
			dup.roughness = clampf(dup.roughness + extra_rough, 0.0, 1.0)
			mi.material_override = dup

func _fit_sedan(asset: Node3D, target_length: float) -> void:
	var bounds := AABB()
	var first := true
	for child in asset.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		var bb: AABB = mi.transform * mi.get_aabb()
		var par := mi.get_parent()
		while par != null and par != asset:
			if par is Node3D:
				bb = (par as Node3D).transform * bb
			par = par.get_parent()
		bounds = bb if first else bounds.merge(bb)
		first = false
	if first:
		return
	var long_side: float = maxf(bounds.size.x, bounds.size.z)
	var yaw: float = 0.0 if bounds.size.x >= bounds.size.z else PI * 0.5
	var s: float = target_length / long_side
	var placed: AABB = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3.ZERO) * bounds
	var center := placed.get_center()
	asset.scale = Vector3.ONE * s
	asset.rotation.y = yaw
	asset.position = Vector3(-center.x, -placed.position.y + 0.02, -center.z)


# ============ الشرطة والكمين ============
const Police = preload("res://data/police.gd")
const CaseFile = preload("res://data/case_file.gd")
const DoorScript = preload("res://scripts/door.gd")
const NeighbourBank = preload("res://data/neighbour_requests.gd")
var police
var case_file
var home_door = null
var doors: Array = []              # أبواب الشارع: {id, node, state, npc, name}
var nreq_bank = null
var nreq_rng := RandomNumberGenerator.new()
var nreq_panel: Control = null
var nreq_buttons: Array = []
var nreq_offer: Array = []
var my_tasks: Array = []           # طلبات الجيران المقبولة
var sfx
var police_car: Node3D
var police_lights: Array = []
var police_panel: Control
var police_title: Label
var police_buttons: Array = []
var police_open := false
var checkpoint_x := -70.0
var _light_t := 0.0
var _stop_t := 0.0
var _police_cool := 0.0
var _police_pos := Vector3.ZERO
var _police_pos_ready := false
# إشارة المرور والرادار قبل الكمين
var signal_x := -52.0
var signal_t := 0.0
var signal_red := false
var signal_lamps: Array = []
var _red_flag := false
var _radar_flag := false
var _radar_speed := 0.0
var _last_car_x := 0.0
var _stop_requested := false

# ============ القصة والقرارات ============
var story := load("res://data/story.gd")

func _flag(name: String) -> bool:
	var f: Dictionary = stats.get("flags", {})
	return bool(f.get(name, false))

func _set_flag(name: String) -> void:
	var f: Dictionary = stats.get("flags", {})
	f[name] = true
	stats["flags"] = f

func _schedule_scene(id: String, in_days: int) -> void:
	var q: Array = stats.get("pending", [])
	q.append({"id": id, "day": day + in_days})
	stats["pending"] = q

func _take_pending() -> String:
	var q: Array = stats.get("pending", [])
	if q.is_empty():
		return ""
	for i in q.size():
		var it: Dictionary = q[i]
		if day >= int(it.get("day", 0)):
			q.remove_at(i)
			stats["pending"] = q
			return str(it.get("id", ""))
	return ""

func _night_story() -> void:
	var pend := _take_pending()
	if pend != "":
		_open_story(pend)
		return
	if _flag("carrying") or _flag("carrying_last"):
		var f: Dictionary = stats.get("flags", {})
		f.erase("carrying")
		f.erase("carrying_last")
		stats["flags"] = f
		_open_story("delivery")
	elif _flag("runner"):
		_open_story("runner_night")
	elif _flag("work_yes") or _flag("hard_worker"):
		_open_story("work_night")
	else:
		_open_story("street_alone")

func _morning_story() -> void:
	var pick := ""
	if police != null and police.level >= 2 and not _flag("mom_wanted_done"):
		pick = "mom_wanted"
	elif _flag("mom_lie") and not _flag("mom_doubt_done"):
		pick = "mom_doubt"
	elif not _flag("mom_done"):
		pick = "mom"
	elif _flag("runner") and not _flag("mom_worry_done"):
		pick = "mom_worry"
	elif not _flag("friend_done") and day >= 2:
		pick = "friend"
	elif not _flag("mom_worry_done") and day >= 4:
		pick = "mom_worry"
	if pick == "":
		return
	_set_flag(pick + "_done")
	_open_story(pick)

func _open_story(id: String) -> void:
	if mug_panel == null or mug_open:
		return
	var sc: Dictionary = story.get_scene(id)
	if sc.is_empty():
		return
	_story_id = id
	_story_choices = sc["choices"]
	_fit_card(_story_choices.size())
	_panel_mode = "story"
	mug_open = true
	controls_locked = true
	move_input = Vector2.ZERO
	mug_panel.visible = true
	mug_title.text = str(sc["who"]) + ": «" + str(sc["text"]) + "»"
	for i in 3:
		if i < _story_choices.size():
			mug_buttons[i].visible = true
			mug_buttons[i].text = str(_story_choices[i]["text"])
		else:
			mug_buttons[i].visible = false

func _story_choice(id: String) -> void:
	var idx := 0
	if id == "fight":
		idx = 1
	elif id == "run":
		idx = 2
	for i in 3:
		mug_buttons[i].visible = true
	if idx >= _story_choices.size():
		_bus_close()
		return
	var ch: Dictionary = _story_choices[idx]
	var fx: Dictionary = ch.get("fx", {})
	if fx.has("money"):
		stats["money"] = maxi(0, int(stats["money"]) + int(fx["money"]))
	if fx.has("mood"):
		stats["mood"] = clampf(float(stats["mood"]) + float(fx["mood"]), 0.0, 100.0)
	if fx.has("energy"):
		stats["energy"] = clampf(float(stats["energy"]) + float(fx["energy"]), 0.0, 100.0)
	if fx.has("health"):
		stats["health"] = clampf(float(stats["health"]) + float(fx["health"]), 0.0, 100.0)
	if fx.has("minutes"):
		clock_min += float(fx["minutes"])
	if fx.has("heat") and police != null:
		police.heat = maxf(0.0, police.heat + float(fx["heat"]))
		police.level = police.level_for(police.heat)
	var fl := str(ch.get("flag", ""))
	_set_flag(fl)
	if fl in ["carrying", "carrying_last"]:
		stats["bag_day"] = day
		_schedule_scene("karim_big_offer", 2)
	elif fl == "prison_sentence":
		stats["next_story"] = "prison_cell"
	elif fl == "prison_bail":
		var bail := _bail_cost()
		if int(stats["money"]) >= bail:
			stats["money"] = maxi(0, int(stats["money"]) - bail)
			if police != null:
				police.clear()
			_show_toast("دفعت كفالة " + ar_money(bail) + " جنيه. خرجت بغرامة، من غير سنين.", 5.0)
			_save()
		else:
			_show_toast("الكفالة " + ar_money(bail) + " جنيه ومعاكش. الحكم واقف.", 4.5)
			stats["next_story"] = "prison_cell"
	elif fl == "trade_learned":
		_set_flag("has_trade")
		_serve_sentence()
	elif fl == "wasted_time":
		_serve_sentence()
	elif fl == "id_renewed":
		_renew_id()
	elif fl == "refused_carry":
		stats["bag_day"] = day
		_schedule_scene("karim_other_guy", 2)
	var nxt := str(ch.get("next", ""))
	_bus_close()
	_save()
	if nxt != "":
		await get_tree().create_timer(0.35).timeout
		_open_story(nxt)
		return
	var bits := []
	if fx.has("money"):
		bits.append(("+" if int(fx["money"]) > 0 else "") + ar_money(int(fx["money"])) + " ج.م")
	if fx.has("mood"):
		bits.append("مزاج " + ("+" if float(fx["mood"]) > 0 else "") + ar_num(str(int(fx["mood"]))))
	var nxt2 := str(stats.get("next_story", ""))
	if nxt2 != "":
		stats.erase("next_story")
		await get_tree().create_timer(0.35).timeout
		_open_story(nxt2)
		return
	_show_toast("القرار اتسجّل. " + " · ".join(bits), 3.5)

# ============ معرض العربيات والمرور ============
const CARS := [
	{"id": "128_old", "name": "فيات ١٢٨ موديل ٩٥ — ماشية", "price": 15000, "kind": "128"},
	{"id": "lanos", "name": "لانوس ٢٠٠٣ — حالة مقبولة", "price": 28000, "kind": "verna"},
	{"id": "accent_used", "name": "أكسنت ٢٠٠٦ — مستعملة", "price": 48000, "kind": "accent"},
	{"id": "128", "name": "فيات ١٢٨ متهانة — ١٩٩٨", "price": 85000, "kind": "128"},
	{"id": "accent", "name": "هيونداي أكسنت — ٢٠٠٩", "price": 220000, "kind": "accent"},
	{"id": "verna", "name": "هيونداي فيرنا — ٢٠١٢", "price": 460000, "kind": "verna"},
	{"id": "corolla", "name": "تويوتا كورولا — ٢٠١٦", "price": 1250000, "kind": "corolla"},
]
var _dealer_page := 0
var _story_id := ""
var _story_choices: Array = []
var _dealer_car := 0
var _doc_kind := ""
var _doc_price := 0

func _build_dealer() -> void:
	var wall := Color("#c9c2b2")
	box(world, Vector3(14.0, 2.1, -3.85), Vector3(6.4, 4.2, 0.25), wall)
	# واجهة المعرض: زجاج لمّاع بإطار غامق زي باقي المحلات في الشارع،
	# وباب في النص — بدل المستطيل الكحلي المسطّح اللي كان واقف قدام الحيطة.
	# زجاج فاتح من غير تكستشر: تكستشر الزجاج في الشارع غامق وبيخلي الواجهة كتلة كحلي
	var shop_glass := StandardMaterial3D.new()
	shop_glass.albedo_color = Color(0.80, 0.88, 0.94)
	shop_glass.roughness = 0.10
	shop_glass.metallic = 0.22
	shop_glass.metallic_specular = 0.7
	var frame := Color("#3a4249")
	# الشباكين على جنب الباب
	for wx in [12.2, 15.8]:
		boxm(world, Vector3(wx, 1.55, -3.70), Vector3(2.0, 2.2, 0.08), shop_glass, false)
		box(world, Vector3(wx, 0.38, -3.66), Vector3(2.1, 0.18, 0.14), frame, false)
		box(world, Vector3(wx, 2.72, -3.66), Vector3(2.1, 0.16, 0.14), frame, false)
		box(world, Vector3(wx, 1.55, -3.66), Vector3(0.09, 2.2, 0.10), frame, false)
		for ex in [-1.05, 1.05]:
			box(world, Vector3(wx + ex, 1.55, -3.66), Vector3(0.10, 2.36, 0.12), frame, false)
		# حجر تحت الشباك
		box(world, Vector3(wx, 0.14, -3.64), Vector3(2.2, 0.28, 0.22), Color("#8f8779"), false)
	# الباب: غامق، بفتحة زجاج فوق، ومقبض نحاس
	box(world, Vector3(14.0, 1.25, -3.70), Vector3(1.24, 2.5, 0.12), Color("#5d6a72"), false)
	boxm(world, Vector3(14.0, 1.95, -3.63), Vector3(0.92, 0.9, 0.05), shop_glass, false)
	box(world, Vector3(14.52, 1.12, -3.61), Vector3(0.07, 0.26, 0.07), Color("#c9a24a"), false)
	box(world, Vector3(14.0, 2.56, -3.64), Vector3(1.4, 0.14, 0.16), frame, false)
	# لافتة المحل فوق الواجهة
	box(world, Vector3(14.0, 3.55, -3.60), Vector3(6.0, 0.75, 0.14), Color("#1f4f7a"), false)
	_shop_sign(Vector3(14.0, 3.55, -3.50), "معرض العربيات", 1.6)
	box(world, Vector3(14.0, 0.03, -2.6), Vector3(6.2, 0.06, 2.6), Color("#9aa2a8"), false)
	for px in [11.6, 16.4]:
		cyl(world, Vector3(px, 2.2, -2.2), 0.09, 4.4, Color("#6f787d"))

func _build_traffic_office() -> void:
	var wall := Color("#d7cfbe")
	box(world, Vector3(17.6, 1.9, -3.85), Vector3(4.6, 3.8, 0.25), wall)
	box(world, Vector3(17.6, 1.3, -3.68), Vector3(2.0, 2.6, 0.12), Color("#5b6a52"), false)
	box(world, Vector3(17.6, 3.25, -3.60), Vector3(4.2, 0.70, 0.14), Color("#1f4f7a"), false)
	_shop_sign(Vector3(17.6, 3.25, -3.50), "المرور", 1.5)
	box(world, Vector3(17.6, 0.03, -2.6), Vector3(4.4, 0.06, 2.4), Color("#9aa2a8"), false)

func ar_money(n: int) -> String:
	var t := str(absi(n))
	var out := ""
	var c := 0
	for i in range(t.length() - 1, -1, -1):
		out = t[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "٬" + out
	return ("-" if n < 0 else "") + ar_num(out)

func _car_price(i: int) -> int:
	return int(CARS[i]["price"])

func _trade_in_value() -> int:
	# المعرض بيشتري المستعمل بـ ٧٥٪ من قيمته — مفيش عربية بتتباع بسعرها
	return int(round(float(int(stats.get("car_value", 0))) * 0.75))

func _car_debt() -> int:
	return int(stats.get("installment", 0)) * int(stats.get("installment_left", 0))

func _trade_in_credit() -> int:
	# اللي بيفضل من تمن العربية القديمة بعد ما يتسدد فاضل الأقساط
	if not bool(stats.get("has_car", false)):
		return 0
	return _trade_in_value() - _car_debt()

func _open_dealer_panel() -> void:
	if mug_panel == null:
		return
	if mug_open and _panel_mode != "dealer":
		return
	var owns := bool(stats.get("has_car", false))
	_fit_card(4 if owns else 3)
	_panel_mode = "dealer"
	mug_open = true
	controls_locked = true
	move_input = Vector2.ZERO
	mug_panel.visible = true
	var pages: int = int(ceil(float(CARS.size()) / 2.0))
	_dealer_page = clampi(_dealer_page, 0, pages - 1)
	var base: int = _dealer_page * 2
	var head := "معرض العربيات — معاك " + ar_num(str(int(stats["money"]))) + " ج.م."
	if owns:
		head += "\nعربيتك الحالية بتتقبّل بـ " + ar_money(maxi(0, _trade_in_credit())) + " ج.م."
	mug_title.text = head + "\nتختار إيه؟"
	for i in 2:
		if base + i < CARS.size():
			mug_buttons[i].visible = true
			mug_buttons[i].disabled = false
			mug_buttons[i].text = str(CARS[base + i]["name"]) + " — " + ar_money(_car_price(base + i)) + " ج.م"
		else:
			mug_buttons[i].text = "—"
			mug_buttons[i].disabled = true
	mug_buttons[2].text = "التالي ← (" + ar_num(str(_dealer_page + 1)) + " من " + ar_num(str(pages)) + ")"
	if owns:
		mug_buttons[3].visible = true
		mug_buttons[3].disabled = false
		mug_buttons[3].text = "بيع عربيتك الحالية"
	else:
		mug_buttons[3].visible = false

func _dealer_choice(id: String) -> void:
	if id == "extra":
		_open_dealer_sell()
		return
	if id != "pay" and id != "fight":
		var pages2: int = int(ceil(float(CARS.size()) / 2.0))
		_dealer_page = (_dealer_page + 1) % pages2
		_open_dealer_panel()
		return
	_dealer_car = _dealer_page * 2 + (0 if id == "pay" else 1)
	if _dealer_car >= CARS.size():
		_open_dealer_panel()
		return
	var price := _car_price(_dealer_car)
	var credit := maxi(0, _trade_in_credit())
	var net: int = maxi(0, price - credit)
	var down := int(round(float(net) * 0.10))
	var financed := net - down
	var monthly := int(round(float(financed) * (1.0 + 0.21 * 4.0) / 48.0))
	_fit_card(3)
	mug_buttons[3].visible = false
	_panel_mode = "dealer_fin"
	var head := str(CARS[_dealer_car]["name"]) + " — " + ar_money(price) + " ج.م."
	if credit > 0:
		head += "\nعربيتك القديمة بـ " + ar_money(credit) + " — تدفع فرق " + ar_money(net) + " ج.م."
	mug_title.text = head + "\nكاش، ولا قسط: مقدم " + ar_money(down) + " و" + ar_money(monthly) + " ج.م × ٤٨ شهر؟"
	mug_buttons[0].text = "كاش"
	mug_buttons[1].text = "قسط (٤٨ شهر)"
	mug_buttons[2].text = "رجوع"

func _dealer_fin_choice(id: String) -> void:
	if id == "none":
		_open_dealer_panel()
		return
	if id != "pay" and id != "fight":
		_bus_close()
		return
	var price := _car_price(_dealer_car)
	var credit := maxi(0, _trade_in_credit())
	var net: int = maxi(0, price - credit)
	var down := int(round(float(net) * 0.10))
	var pay_now := net if id == "pay" else down
	if int(stats["money"]) < pay_now:
		_bus_close()
		_show_toast("معاكش " + ar_money(pay_now) + " جنيه. " + ("لازم " + ar_money(net) + " كاش." if id == "pay" else "المقدم لوحده " + ar_money(down) + " جنيه."), 4.5)
		return
	stats["money"] = int(stats["money"]) - pay_now
	stats["has_car"] = true
	stats["car_name"] = str(CARS[_dealer_car]["name"])
	stats["car_value"] = int(CARS[_dealer_car]["price"])
	stats["car_kind"] = str(CARS[_dealer_car]["kind"])
	stats["car_license"] = false
	stats["insurance"] = false
	if id == "pay":
		stats["installment"] = 0
		stats["installment_left"] = 0
	else:
		var financed := net - down
		stats["installment"] = int(round(float(financed) * (1.0 + 0.21 * 4.0) / 48.0))
		stats["installment_left"] = 48
	_bus_close()
	_save()
	_show_toast("مبروك! " + str(stats["car_name"]) + " بقت بتاعتك. " + ("فاضل ترخيص وتأمين." if id == "pay" else "قسط " + ar_money(int(stats["installment"])) + " جنيه كل شهر."), 5.0)
	_rebuild_street()

# بيع العربية أو استبدالها — عشان الأرخص تبقى خطوة مش طريق مسدود
func _open_dealer_sell() -> void:
	if mug_panel == null:
		return
	if mug_open and _panel_mode != "dealer":
		return
	_fit_card(3)
	_panel_mode = "dealer_sell"
	mug_open = true
	controls_locked = true
	move_input = Vector2.ZERO
	mug_panel.visible = true
	mug_buttons[3].visible = false
	var v := _trade_in_value()
	var credit := _trade_in_credit()
	var head := "عربيتك: " + str(stats.get("car_name", "")) + "\nالمعرض يشتريها منك بـ " + ar_money(v) + " ج.م."
	if _car_debt() > 0:
		head += "\nعليها أقساط فاضلة " + ar_money(_car_debt()) + " — تتباع بـ " + ar_money(maxi(0, credit)) + " ج.م."
	mug_title.text = head
	mug_buttons[0].text = "بيع كاش (" + ar_money(maxi(0, credit)) + " ج.م)"
	mug_buttons[1].text = "استبدال بعربية تانية"
	mug_buttons[2].text = "رجوع"

func _dealer_sell_choice(id: String) -> void:
	if id == "fight":
		_open_dealer_panel()
		return
	if id != "pay":
		_open_dealer_panel()
		return
	var credit := _trade_in_credit()
	if credit <= 0 and _car_debt() > 0:
		_bus_close()
		_show_toast("عربيتك عليها أقساط فاضلة " + ar_money(_car_debt()) + " جنيه. سدّدها الأول وبعدها تبيع.", 4.5)
		return
	stats["money"] = int(stats["money"]) + maxi(0, credit)
	stats["has_car"] = false
	stats["car_name"] = ""
	stats["car_value"] = 0
	stats["car_kind"] = ""
	stats["car_license"] = false
	stats["insurance"] = false
	stats["installment"] = 0
	stats["installment_left"] = 0
	_bus_close()
	_save()
	_show_toast("العربية اتباعت. " + ar_money(maxi(0, credit)) + " جنيه في جيبك.", 4.0)
	_rebuild_street()

func _rebuild_street() -> void:
	if world != null:
		world.queue_free()
		world = null
	location = ""
	_go_to("street")

func _open_doc_panel() -> void:
	if not _id_valid():
		_show_toast("المرور: بطاقتك القومية منتهية. جدّدها من السجل المدني الأول، وبعدها تعالى.", 4.5)
		return
	_fit_card(3)
	if mug_panel == null or mug_open:
		return
	var kind := ""
	var price := 0
	if not bool(stats.get("license", false)):
		kind = "license"
		price = 600
	elif not bool(stats.get("has_car", false)):
		_show_toast("المرور: رخصتك معاك. رخصة العربية والتأمين بعد ما تشتري عربية.", 4.0)
		return
	elif not bool(stats.get("car_license", false)):
		kind = "car_license"
		price = 1200
	elif not bool(stats.get("insurance", false)):
		kind = "insurance"
		price = 2400
	else:
		_show_toast("المرور: كل أوراقك سليمة. رخصة وتأمين ورخصة عربية.", 3.5)
		return
	_panel_mode = "doc"
	mug_open = true
	controls_locked = true
	move_input = Vector2.ZERO
	mug_panel.visible = true
	_doc_kind = kind
	_doc_price = price
	var names := {"license": "رخصة قيادة", "car_license": "رخصة العربية", "insurance": "تأمين سنوي"}
	mug_title.text = "المرور — " + str(names[kind]) + "\n" + ar_money(price) + " جنيه. تطلعها؟"
	mug_buttons[0].text = "أيوه، ادفع"
	mug_buttons[1].text = "مش دلوقتي"
	mug_buttons[2].text = "امشي"

func _doc_choice(id: String) -> void:
	if id != "pay":
		_bus_close()
		return
	if int(stats["money"]) < _doc_price:
		_bus_close()
		_show_toast("معاكش " + ar_money(_doc_price) + " جنيه.", 3.0)
		return
	stats["money"] = int(stats["money"]) - _doc_price
	stats[_doc_kind] = true
	if police != null:
		police.docs = {"license": bool(stats["license"]), "car_license": bool(stats["car_license"]), "insurance": bool(stats["insurance"]), "id": _id_valid()}
	_bus_close()
	_save()
	_show_toast("خلصت. الورقة بقت معاك.", 3.0)

# ============ الأتوبيس ============
var bus_body: Node3D = null
var bus_waiting := false
var bus_timer := 0.0
const BUS_FARE := 5

func _build_bus_stop() -> void:
	# المحطة كانت على ٣ متر من نقطة بداية اللاعب وقافلة الكادر كله (مين ١٩ ديسمبر)
	# اتزحزحت ١٢م في +X: بعيدة عن مسار الكاميرا ولسه على نفس الرصيف.
	var BX := 10.4
	var metal := Color("#4a5a60")
	var roof := Color("#2f6b6a")
	box(world, Vector3(BX, 0.06, -1.35), Vector3(3.2, 0.12, 1.5), Color("#b9b2a2"), false)
	for px in [BX - 1.3, BX + 1.3]:
		box(world, Vector3(px, 1.30, -1.35), Vector3(0.10, 2.6, 0.10), metal, false)
	box(world, Vector3(BX, 2.66, -1.35), Vector3(3.1, 0.10, 1.6), roof, false)
	box(world, Vector3(BX, 2.58, -1.35), Vector3(3.0, 0.06, 1.5), Color("#d8e2de"), false)
	box(world, Vector3(BX, 0.46, -1.95), Vector3(2.6, 0.10, 0.42), Color("#8a6a4a"), false)
	for px in [BX - 1.1, BX + 1.1]:
		box(world, Vector3(px, 0.24, -1.95), Vector3(0.10, 0.44, 0.36), metal, false)
	box(world, Vector3(BX - 1.45, 1.62, -1.20), Vector3(0.06, 0.60, 0.90), Color("#1f4f7a"), false)
	var sign := Label3D.new()
	sign.text = "موقف"
	sign.font_size = 64
	sign.pixel_size = 0.0032
	sign.width = 0
	sign.modulate = Color("#f2f4f0")
	sign.outline_size = 6
	sign.position = Vector3(BX - 1.45, 1.62, -1.14)
	sign.rotation.y = PI * 0.5
	world.add_child(sign)

# محطة أتوبيس: تختار الوجهة، تدفع الأجرة، والوقت بيعدي وانت مستني
var _bus_from := 0

func _open_bus_stop(i: int) -> void:
	if mug_panel == null or mug_open:
		return
	_fit_card(3)
	_bus_from = i
	_panel_mode = "bus_stop"
	mug_open = true
	controls_locked = true
	move_input = Vector2.ZERO
	mug_panel.visible = true
	mug_title.text = String(BUS_STOPS[i]["name"]) + "\nالأجرة " + ar_num(str(BUS_FARE_STOP)) + " ج.م و" + ar_num(str(int(BUS_MINUTES_STOP))) + " دقايق استنى. تروح فين؟"
	var slot := 0
	for j in BUS_STOPS.size():
		if j == i:
			continue
		mug_buttons[slot].visible = true
		mug_buttons[slot].disabled = false
		mug_buttons[slot].text = "→ " + String(BUS_STOPS[j]["name"])
		slot += 1
	mug_buttons[slot].text = "بطل"
	mug_buttons[slot].disabled = false
	mug_buttons[slot].visible = true

func _bus_stop_choice(id: String) -> void:
	if id != "pay" and id != "fight" and id != "run":
		_bus_close()
		return
	var order: Array = []
	for j in BUS_STOPS.size():
		if j != _bus_from:
			order.append(j)
	var slot := 0 if id == "pay" else (1 if id == "fight" else 2)
	if slot >= order.size():
		_bus_close()
		return
	var dest: int = int(order[slot])
	if int(stats["money"]) < BUS_FARE_STOP:
		_bus_close()
		_show_toast("معاكش " + ar_num(str(BUS_FARE_STOP)) + " جنيه أجرة.", 3.0)
		return
	stats["money"] = int(stats["money"]) - BUS_FARE_STOP
	clock_min += BUS_MINUTES_STOP
	var p: Vector3 = BUS_STOPS[dest]["pos"]
	_bus_close()
	player.global_position = Vector3(p.x, 0.86, p.z)
	player.velocity = Vector3.ZERO
	_show_toast("ركبت الأتوبيس ونزلت " + String(BUS_STOPS[dest]["name"]) + ". " + ar_num(str(BUS_FARE_STOP)) + " جنيه و" + ar_num(str(int(BUS_MINUTES_STOP))) + " دقيقة.", 4.0)
	_save()

func _bus_wait() -> void:
	if bus_waiting or controls_locked:
		return
	bus_waiting = true
	bus_timer = 6.0
	_show_toast("الأتوبيس جاي… استنى في الموقف.", 3.0)

func _bus_tick(delta: float) -> void:
	if not bus_waiting:
		return
	bus_timer -= delta
	if bus_timer > 0.0:
		return
	bus_waiting = false
	if location == "street" and world != null:
		bus_body = _make_traffic_vehicle("bus", 10.4, 1.55, 1)
		world.add_child(bus_body)
	_open_bus_panel()

func _open_bus_panel() -> void:
	_fit_card(3)
	if mug_panel == null or mug_open:
		return
	_panel_mode = "bus"
	mug_open = true
	controls_locked = true
	move_input = Vector2.ZERO
	mug_panel.visible = true
	mug_title.text = "الأتوبيس وقف — الأجرة " + ar_num(str(BUS_FARE)) + " جنيه.\nرايح فين؟"
	mug_buttons[0].text = "الشركة (٥ ج.م)"
	mug_buttons[1].text = "البيت (٥ ج.م)"
	mug_buttons[2].text = "مش راكب"

func _bus_close() -> void:
	mug_open = false
	controls_locked = false
	if mug_panel:
		mug_panel.visible = false
	if bus_body != null:
		bus_body.queue_free()
		bus_body = null

func _bus_choice(id: String) -> void:
	var dest := ""
	match id:
		"pay":
			dest = "office"
		"fight":
			dest = "home"
		_:
			_bus_close()
			_show_toast("سيبت الأتوبيس.", 2.0)
			return
	if int(stats["money"]) < BUS_FARE:
		_bus_close()
		_show_toast("معاكش " + ar_num(str(BUS_FARE)) + " جنيه للأجرة. امشي أحسن.", 3.5)
		return
	stats["money"] = int(stats["money"]) - BUS_FARE
	var mins := 18.0 + float(_mug_rng.randi() % 15)
	clock_min += mins
	stats["energy"] = clampf(float(stats["energy"]) - 3.0, 0.0, 100.0)
	stats["mood"] = clampf(float(stats["mood"]) - 5.0, 0.0, 100.0)
	var crowd: String = str([
		"الأتوبيس زحمة، واقفين كتف في كتف لحد الشركة.",
		"السواق وقف يمين وشمال يلمّ ناس. الوقت بيعدي.",
		"واحد وطى على رجلك ونزل من غير ما يعتذر.",
		"قعدت جانب الشباك، وحد لازق فيك وحاطط شنطة على رجلك.",
][_mug_rng.randi() % 4])
	_bus_close()
	_apply_time_of_day(true)
	_show_toast(crowd + " (" + ar_num(str(int(mins))) + " دقيقة)", 4.0)
	_save()
	_go_to(dest)

# ============ العربية والسواقة ============
func _make_car_mesh(kind: String) -> Node3D:
	var root := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var L := 4.05
	var W := 1.66
	var paint := Color("#b6bcc2")
	var trim := Color("#3a4148")
	var glass := Color("#38505c")
	var body_h := 0.54
	var cab_h := 0.48
	var cab_len := 1.90
	var cab_x := -0.05
	var body_y := 0.60
	match kind:
		"128":
			L = 3.70
			W = 1.52
			paint = Color("#c6bda6")
			body_h = 0.52
			cab_h = 0.60
			cab_len = 1.90
			cab_x = -0.02
			body_y = 0.56
		"accent":
			L = 4.10
			W = 1.66
			paint = Color("#b6bcc2")
			body_h = 0.50
			cab_h = 0.50
			cab_len = 1.95
			cab_x = -0.10
			body_y = 0.56
		"verna":
			L = 4.24
			W = 1.71
			paint = Color("#2f4b6e")
			body_h = 0.48
			cab_h = 0.48
			cab_len = 2.10
			cab_x = -0.14
			body_y = 0.55
	# جسم + كبوت + شنطة + كابينة (٣ بوكسات) عشان الشكل يبقى عربية مش صندوق
	_det_box(st, Vector3(0, body_y, 0), Vector3(L, body_h, W), paint)
	var cab_y: float = body_y + body_h * 0.5 + cab_h * 0.5
	_det_box(st, Vector3(cab_x, cab_y, 0), Vector3(cab_len, cab_h, W * 0.94), paint)
	# شبابيك على الجنبين + زجاج قدام وورا
	_det_box(st, Vector3(cab_x + cab_len * 0.26, cab_y + 0.02, 0), Vector3(cab_len * 0.30, cab_h * 0.58, W * 0.955), glass)
	_det_box(st, Vector3(cab_x - cab_len * 0.28, cab_y + 0.02, 0), Vector3(cab_len * 0.26, cab_h * 0.58, W * 0.955), glass)
	_det_box(st, Vector3(cab_x + cab_len * 0.5 - 0.02, cab_y - 0.02, 0), Vector3(0.06, cab_h * 0.52, W * 0.80), glass)
	_det_box(st, Vector3(cab_x - cab_len * 0.5 + 0.02, cab_y - 0.02, 0), Vector3(0.06, cab_h * 0.50, W * 0.80), glass)
	# سقف أفتح شوية
	_det_box(st, Vector3(cab_x, cab_y + cab_h * 0.5 + 0.01, 0), Vector3(cab_len * 0.96, 0.04, W * 0.90), paint.darkened(0.12))
	_det_box(st, Vector3(L * 0.5 - 0.02, body_y - 0.03, 0), Vector3(0.11, 0.19, W * 0.98), trim)
	_det_box(st, Vector3(-L * 0.5 + 0.02, body_y - 0.03, 0), Vector3(0.11, 0.19, W * 0.98), trim)
	for sgn in [-1.0, 1.0]:
		_det_box(st, Vector3(L * 0.5 - 0.03, body_y + 0.15, sgn * W * 0.33), Vector3(0.06, 0.13, 0.27), Color("#f3efd8"))
		_det_box(st, Vector3(-L * 0.5 + 0.03, body_y + 0.13, sgn * W * 0.33), Vector3(0.06, 0.11, 0.23), Color("#8f2a24"))
	if kind == "128":
		# صدأ وخبطات في العربية المتهانة
		_det_box(st, Vector3(L * 0.42, body_y - 0.16, W * 0.42), Vector3(0.34, 0.14, 0.06), Color("#8a5a3c"))
		_det_box(st, Vector3(-L * 0.30, body_y + 0.10, -W * 0.50), Vector3(0.42, 0.16, 0.04), Color("#7a5238"))
	for sx in [-L * 0.31, L * 0.31]:
		for sz in [-W * 0.46, W * 0.46]:
			var wheel := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.30
			cm.bottom_radius = 0.30
			cm.height = 0.20
			cm.radial_segments = 10
			wheel.mesh = cm
			var wm := StandardMaterial3D.new()
			wm.albedo_color = Color("#1e2226")
			wm.roughness = 1.0
			wm.metallic_specular = 0.1
			wheel.material_override = wm
			wheel.position = Vector3(sx, 0.30, sz)
			wheel.rotation.x = PI * 0.5
			root.add_child(wheel)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _shop_product_mat()
	root.add_child(mi)
	return root

func _build_vehicle(pos: Vector3, target_length: float) -> void:
	vehicle = VehicleBody3D.new()
	vehicle.set_script(load("res://scripts/vehicle.gd"))
	var kind := str(stats.get("car_kind", "corolla"))
	# كل عربية نفس موديل السيدان، بمقاس ولون وارتفاع مختلف
	var spec := {"len": 4.36, "tint": Color(0.96, 0.95, 0.92), "dust": 0.18, "yf": 1.0}
	match kind:
		"128":
			spec = {"len": 3.62, "tint": Color(0.98, 0.90, 0.72), "dust": 0.46, "yf": 1.10}
		"accent":
			spec = {"len": 4.00, "tint": Color(0.80, 0.83, 0.86), "dust": 0.24, "yf": 1.02}
		"verna":
			spec = {"len": 4.22, "tint": Color(0.42, 0.52, 0.78), "dust": 0.18, "yf": 0.97}
	var asset := load("res://assets/tripo/sedan.glb").instantiate() as Node3D
	var bounds := AABB()
	var first := true
	for child in asset.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		var bb: AABB = mi.transform * mi.get_aabb()
		var par := mi.get_parent()
		while par != null and par != asset:
			if par is Node3D:
				bb = (par as Node3D).transform * bb
			par = par.get_parent()
		bounds = bb if first else bounds.merge(bb)
		first = false
	if not first:
		var long_side: float = maxf(bounds.size.x, bounds.size.z)
		var yaw: float = 0.0 if bounds.size.x >= bounds.size.z else PI * 0.5
		var s: float = float(spec["len"]) / long_side
		var yf: float = float(spec["yf"])
		var placed: AABB = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3.ZERO) * bounds
		var center := placed.get_center()
		asset.scale = Vector3(s, s * yf, s)
		asset.rotation.y = yaw
		asset.position = Vector3(-center.x, -0.30 - placed.position.y * yf, -center.z)
	_dust_materials(asset, spec["tint"], float(spec["dust"]))
	vehicle.add_child(asset)
	vehicle.fuel_burn = 1.0
	vehicle.top_scale = 1.0
	if kind == "128":
		vehicle.fuel_burn = 1.8
		vehicle.top_scale = 0.82
		vehicle.rough = true
	vehicle.position = Vector3(pos.x, pos.y + 0.30, pos.z)
	# الشارع بيمتد على محور X، فبنلف جسم العربية يبقى قدّامه -Z
	vehicle.rotation.y = PI * 0.5
	world.add_child(vehicle)
	vehicle.fuel = car_fuel

func _build_pump(pos: Vector3) -> void:
	var base := box(world, pos + Vector3(0, 0.12, 0), Vector3(1.5, 0.24, 0.9), Color("#8d8b84"))
	box(world, pos + Vector3(0, 0.95, 0), Vector3(0.62, 1.5, 0.42), Color("#d8d3c6"))
	box(world, pos + Vector3(0, 1.32, 0.22), Vector3(0.44, 0.30, 0.04), Color("#2f4f63"), false)
	box(world, pos + Vector3(0, 0.62, 0.22), Vector3(0.36, 0.36, 0.05), Color("#6fb3ad"), false, true)
	box(world, pos + Vector3(0.42, 1.05, 0.05), Vector3(0.10, 0.62, 0.10), Color("#3a4247"), false)
	var sign_lb := Label3D.new()
	sign_lb.text = "بنزين"
	sign_lb.font = font_b
	sign_lb.font_size = 64
	sign_lb.pixel_size = 0.0032
	sign_lb.width = 0
	sign_lb.modulate = Color("#f1e8ce")
	sign_lb.position = pos + Vector3(0, 1.72, 0.24)
	world.add_child(sign_lb)

func _enter_car() -> void:
	if vehicle == null:
		return
	driving = true
	controls_locked = true
	cam.top_level = true
	# اللاعب بيختفي من الفيزيا وهو راكب، وإلا جسمه بيدفع العربية لفوق
	player.collision_layer = 0
	player.collision_mask = 0
	_show_toast("اربط الحزام. السواقة: العصا يمين/شمال للدركسيون، فوق/تحت للبنزين والفرامل.", 4.5)

func _exit_car() -> void:
	driving = false
	controls_locked = false
	player.collision_layer = 1
	player.collision_mask = 1
	car_fuel = vehicle.fuel
	car_pos = vehicle.global_position
	cam.top_level = false
	cam.position = Vector3(0, TP_CAM_Y, TP_CAM_Z)
	cam.rotation = Vector3(pitch, 0, 0)
	var out := vehicle.global_position + vehicle.global_transform.basis.x * -2.3
	player.global_position = Vector3(out.x, 0.86, out.z)
	player.velocity = Vector3.ZERO
	vehicle.set_inputs(0, 0, 1)
	_save()

func _drive_update(delta: float) -> void:
	if vehicle == null:
		return
	var th := -move_input.y
	var st := -move_input.x
	if _stop_requested:
		# العسكري وقّفك: فرملة من غير ما اللاعب يتحكم
		th = 0.0
		st = 0.0
		# فرملة العربية نفسها ضعيفة، فبنهدّ السرعة قدام الحاجز على طول
		vehicle.linear_velocity = vehicle.linear_velocity.lerp(Vector3.ZERO, clampf(delta * 2.6, 0.0, 1.0))
	vehicle.set_inputs(th, st, 1.0 if _stop_requested else 0.0)
	player.global_position = vehicle.global_position
	player.velocity = Vector3.ZERO
	var back := vehicle.global_transform.basis.z
	var want := vehicle.global_position + back * 7.4 + Vector3(0, 3.1, 0)
	cam.global_position = cam.global_position.lerp(want, clampf(delta * 4.0, 0.0, 1.0))
	cam.look_at(vehicle.global_position + Vector3(0, 1.1, 0), Vector3.UP)

# ============ الشرطة: كمين + مطلوب + مطاردة ============
func _build_police() -> void:
	police = Police.new()
	crime = Crime.new()
	case_file = CaseFile.new()
	case_file.record = int(stats.get("record", 0))
	case_file.cases = Array(stats.get("cases", []))
	police.docs = {"license": bool(stats.get("license", false)), "car_license": bool(stats.get("car_license", false)), "insurance": bool(stats.get("insurance", false)), "id": _id_valid()}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# حاجز الكمين على نص الطريق الشمال، وفتحة من ناحية الجنوب
	for i in 6:
		var zz := -2.1 + float(i) * 0.82
		_det_box(st, Vector3(checkpoint_x, 0.64, zz), Vector3(0.44, 0.26, 0.58), Color("#d9d3c6") if i % 2 == 0 else Color("#bf3a2f"))
		_det_box(st, Vector3(checkpoint_x, 0.30, zz), Vector3(0.10, 0.60, 0.10), Color("#8b8f93"))
	# قاعدة على الأرض عشان الحاجز يبان لازق في الأسفلت مش طاير
	_det_box(st, Vector3(checkpoint_x, 0.03, 0.0), Vector3(0.30, 0.07, 4.95), Color("#7f858a"))
	# عارضتين بيوصلوا البوستات ببعض عشان الحاجز يبان حاجز مش بلوكات طايرة
	_det_box(st, Vector3(checkpoint_x, 0.80, 0.0), Vector3(0.11, 0.11, 4.85), Color("#9aa0a4"))
	_det_box(st, Vector3(checkpoint_x, 0.42, 0.0), Vector3(0.09, 0.09, 4.85), Color("#8b8f93"))
	for zz2 in [-2.35, 2.35]:
		_det_box(st, Vector3(checkpoint_x, 0.44, zz2), Vector3(0.58, 0.88, 0.58), Color("#9aa0a4"))
	for k in 5:
		_det_box(st, Vector3(checkpoint_x - 1.15, 0.20 + float(k % 2) * 0.32, -1.7 + float(k) * 0.44), Vector3(0.74, 0.32, 0.40), Color("#b8a880"))
	# شماسة/خيمة الكمين: قمة مدببة على درجات + أربع دراعات + كسوة على الحرف
	var canopy := Color("#d7dcd6")
	var metal := Color("#8b8f93")
	var cxx: float = checkpoint_x - 2.6
	_det_box(st, Vector3(cxx, 1.26, -3.4), Vector3(3.00, 0.06, 2.80), canopy)
	_det_pyramid(st, Vector3(cxx, 1.29, -3.4), 3.00, 2.80, 0.46, canopy)
	# أضلاع المظلة من القمة للحرف
	for px in [-1.5, 1.5]:
		for pz in [-1.4, 1.4]:
			_det_box(st, Vector3(cxx + px * 0.5, 1.34, -3.4 + pz * 0.5), Vector3(0.045, 0.045, absf(pz) * 0.98), Color("#b9c0ba"))
			_det_box(st, Vector3(cxx + px * 0.5, 1.34, -3.4 + pz * 0.5), Vector3(absf(px) * 0.98, 0.045, 0.045), Color("#b9c0ba"))
	_det_box(st, Vector3(cxx, 1.76, -3.4), Vector3(0.12, 0.14, 0.12), Color("#9aa19b"))
	# كسوة على الحرف (زي الشماسات المصرية)
	for sz in [-4.75, -2.05]:
		_det_box(st, Vector3(cxx, 1.19, sz), Vector3(2.92, 0.22, 0.05), Color("#c8cfc9"))
	for sx in [-4.05, -1.15]:
		_det_box(st, Vector3(cxx + sx, 1.19, -3.4), Vector3(0.05, 0.22, 2.72), Color("#c8cfc9"))
	# أربع دراعات + ذراع تقوية مايل جوه
	for px in [-1.40, 1.40]:
		for pz in [-1.30, 1.30]:
			_det_box(st, Vector3(cxx + px, 0.65, -3.4 + pz), Vector3(0.08, 1.30, 0.08), metal)
			_det_box(st, Vector3(cxx + px * 0.55, 1.20, -3.4 + pz), Vector3(absf(px) * 0.95, 0.05, 0.05), metal)
			_det_box(st, Vector3(cxx + px, 1.20, -3.4 + pz * 0.55), Vector3(0.05, 0.05, absf(pz) * 0.95), metal)
	# عساكر الكمين: واقفين ورا الحاجز، وشاوشين على الطريق
	_det_soldier(st, checkpoint_x - 1.05, 0.55, 1.0, 0)
	_det_soldier(st, checkpoint_x - 1.05, -1.15, 0.94, 1)
	_batch_commit(st, _detail_mat())
	police_car = _build_police_car(Vector3(checkpoint_x + 6.5, 0.02, 5.3))
	world.add_child(police_car)

# عسكري واقف بيبص ناحية +X (ناحية العربيات الجاية). كله مكعبات مدمجة، صفر كريديت.
func _build_traffic_light() -> void:
	var pole := Color("#3a4249")
	cyl(world, Vector3(signal_x, 1.7, -0.62), 0.09, 3.4, pole)
	box(world, Vector3(signal_x, 3.32, 0.42), Vector3(0.10, 0.10, 2.10), pole, false)
	box(world, Vector3(signal_x, 2.96, 1.42), Vector3(0.26, 0.98, 0.40), Color("#22282c"), false)
	# الأضواء الثلاثة على الوش اللي بيقابل السواقة الجاية من الشرق
	signal_lamps = []
	var cols := [Color("#d94b3a"), Color("#e0b23a"), Color("#3fae5a")]
	for i in 3:
		var lamp := box(world, Vector3(signal_x + 0.16, 3.24 - i * 0.28, 1.42), Vector3(0.05, 0.22, 0.22), cols[i], false, true)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		signal_lamps.append(lamp)
	# خط الوقوف على الأسفلت
	box(world, Vector3(signal_x, 0.06, 1.55), Vector3(0.30, 0.04, 3.50), Color("#e8e2d2"), false)
	# لوحة الرادار عند الكمين
	box(world, Vector3(checkpoint_x + 8.0, 1.15, -0.9), Vector3(0.34, 0.62, 0.20), Color("#2f3b44"), false)
	box(world, Vector3(checkpoint_x + 8.0, 1.15, -0.79), Vector3(0.24, 0.34, 0.04), Color("#7fd8c0"), false, true)
	cyl(world, Vector3(checkpoint_x + 8.0, 0.42, -0.9), 0.05, 0.84, Color("#5c6670"))

func _signal_update(delta: float) -> void:
	signal_t = fmod(signal_t + delta, 24.0)
	signal_red = signal_t < 10.0
	var yellow: bool = signal_t >= 10.0 and signal_t < 12.5
	var green: bool = signal_t >= 12.5
	var states := [signal_red, yellow, green]
	for i in signal_lamps.size():
		var mi = signal_lamps[i]
		if not is_instance_valid(mi):
			continue
		var m := mi.material_override as StandardMaterial3D
		if m:
			m.emission_energy_multiplier = 2.4 if bool(states[i]) else 0.10
# هرم بأربع وشوش — للمظلة/الشماسة
func _det_pyramid(st: SurfaceTool, c: Vector3, w: float, d: float, h: float, col: Color) -> void:
	var hw := w * 0.5
	var hd := d * 0.5
	var apex: Vector3 = c + Vector3(0, h, 0)
	var p := [c + Vector3(-hw, 0, -hd), c + Vector3(hw, 0, -hd), c + Vector3(hw, 0, hd), c + Vector3(-hw, 0, hd)]
	for i in 4:
		var a: Vector3 = p[i]
		var b: Vector3 = p[(i + 1) % 4]
		var n: Vector3 = (b - a).cross(apex - a).normalized()
		if n.y < 0.0:
			n = -n
		for v in [a, b, apex]:
			st.set_normal(n)
			st.set_color(col)
			st.add_vertex(v)

func _det_soldier(st: SurfaceTool, px: float, pz: float, sc: float, pose: int) -> void:
	var uniform := Color("#3f4a34")
	var boots := Color("#26261f")
	var belt := Color("#20242a")
	var skin := Color("#dcaa80")
	var cap := Color("#333c2c")
	var gun := Color("#2a2d30")
	for sgn in [-1.0, 1.0]:
		_det_box(st, Vector3(px, 0.06 * sc, pz + sgn * 0.11 * sc), Vector3(0.36, 0.12, 0.16) * sc, boots)
		_det_box(st, Vector3(px, 0.46 * sc, pz + sgn * 0.11 * sc), Vector3(0.28, 0.74, 0.15) * sc, uniform)
	_det_box(st, Vector3(px, 0.90 * sc, pz), Vector3(0.31, 0.11, 0.46) * sc, belt)
	_det_box(st, Vector3(px, 1.20 * sc, pz), Vector3(0.35, 0.52, 0.47) * sc, uniform)
	_det_box(st, Vector3(px - 0.02, 1.34 * sc, pz), Vector3(0.37, 0.26, 0.50) * sc, Color("#4a563c"))
	_det_box(st, Vector3(px, 1.49 * sc, pz), Vector3(0.13, 0.09, 0.15) * sc, skin)
	_det_box(st, Vector3(px, 1.62 * sc, pz), Vector3(0.23, 0.24, 0.23) * sc, skin)
	# وش بسيط: عينين وشنب
	for ez in [-0.058, 0.058]:
		_det_box(st, Vector3(px + 0.118 * sc, 1.655 * sc, pz + ez * sc), Vector3(0.02, 0.035, 0.048) * sc, Color("#20262a"))
	_det_box(st, Vector3(px + 0.118 * sc, 1.585 * sc, pz), Vector3(0.02, 0.030, 0.115) * sc, Color("#3a2b22"))
	_det_box(st, Vector3(px + 0.116 * sc, 1.50 * sc, pz), Vector3(0.02, 0.020, 0.075) * sc, Color("#8f4a3c"))
	_det_box(st, Vector3(px, 1.77 * sc, pz), Vector3(0.27, 0.09, 0.27) * sc, cap)
	_det_box(st, Vector3(px + 0.10 * sc, 1.73 * sc, pz), Vector3(0.14, 0.04, 0.25) * sc, cap)
	if pose == 0:
		# شايل عصاية الإشارة رافعها
		_det_box(st, Vector3(px + 0.02 * sc, 1.28 * sc, pz + 0.26 * sc), Vector3(0.12, 0.40, 0.13) * sc, uniform)
		_det_box(st, Vector3(px + 0.02 * sc, 1.52 * sc, pz + 0.26 * sc), Vector3(0.11, 0.34, 0.12) * sc, uniform)
		_det_box(st, Vector3(px + 0.02 * sc, 1.70 * sc, pz + 0.26 * sc), Vector3(0.10, 0.09, 0.10) * sc, skin)
		_det_box(st, Vector3(px + 0.02 * sc, 1.94 * sc, pz + 0.26 * sc), Vector3(0.035, 0.40, 0.035) * sc, Color("#c9cdd0"))
		_det_box(st, Vector3(px + 0.02 * sc, 2.12 * sc, pz + 0.26 * sc), Vector3(0.05, 0.10, 0.05) * sc, Color("#c8342c"))
		# الإيد التانية على الحزام
		_det_box(st, Vector3(px + 0.02 * sc, 1.06 * sc, pz - 0.24 * sc), Vector3(0.11, 0.34, 0.12) * sc, uniform)
		_det_box(st, Vector3(px + 0.06 * sc, 0.94 * sc, pz - 0.20 * sc), Vector3(0.10, 0.09, 0.09) * sc, skin)
	else:
		# إيد على الحزام وإيد ماسكة البندقية
		_det_box(st, Vector3(px + 0.02 * sc, 1.10 * sc, pz - 0.25 * sc), Vector3(0.11, 0.38, 0.12) * sc, uniform)
		_det_box(st, Vector3(px + 0.08 * sc, 0.92 * sc, pz - 0.14 * sc), Vector3(0.16, 0.09, 0.10) * sc, skin)
		_det_box(st, Vector3(px + 0.02 * sc, 1.16 * sc, pz + 0.25 * sc), Vector3(0.11, 0.34, 0.12) * sc, uniform)
		_det_box(st, Vector3(px + 0.10 * sc, 1.02 * sc, pz + 0.22 * sc), Vector3(0.10, 0.09, 0.09) * sc, skin)
		# البندقية على كتفه
		_det_box(st, Vector3(px + 0.17 * sc, 1.10 * sc, pz + 0.26 * sc), Vector3(0.06, 0.92, 0.06) * sc, gun)
		_det_box(st, Vector3(px + 0.17 * sc, 1.44 * sc, pz + 0.26 * sc), Vector3(0.09, 0.16, 0.09) * sc, gun)

func _det_cashier(st: SurfaceTool, px: float, pz: float, sc: float) -> void:
	var shirt := Color("#e6e9e2")
	var apron := Color("#4a8f8a")
	var pants := Color("#39434d")
	var shoe := Color("#23262a")
	var skin := Color("#d6a179")
	var hair := Color("#231c18")
	for sgn in [-1.0, 1.0]:
		_det_box(st, Vector3(px + sgn * 0.10 * sc, 0.06 * sc, pz), Vector3(0.16, 0.12, 0.32) * sc, shoe)
		_det_box(st, Vector3(px + sgn * 0.10 * sc, 0.44 * sc, pz), Vector3(0.15, 0.72, 0.27) * sc, pants)
	_det_box(st, Vector3(px, 0.88 * sc, pz), Vector3(0.44, 0.10, 0.29) * sc, Color("#2a2f36"))
	_det_box(st, Vector3(px, 1.20 * sc, pz), Vector3(0.45, 0.54, 0.33) * sc, shirt)
	_det_box(st, Vector3(px, 1.16 * sc, pz + 0.17 * sc), Vector3(0.33, 0.50, 0.03) * sc, apron)
	_det_box(st, Vector3(px, 1.50 * sc, pz), Vector3(0.13, 0.09, 0.13) * sc, skin)
	_det_box(st, Vector3(px, 1.63 * sc, pz), Vector3(0.24, 0.25, 0.23) * sc, skin)
	_det_box(st, Vector3(px, 1.755 * sc, pz - 0.01 * sc), Vector3(0.25, 0.09, 0.24) * sc, hair)
	# وش كامل زي العساكر: بياض عين وحواجب وشنب وبق ووش
	for ex in [-0.062, 0.062]:
		_det_box(st, Vector3(px + ex * sc, 1.657 * sc, pz + 0.116 * sc), Vector3(0.052, 0.042, 0.014) * sc, Color("#f2efe6"))
		_det_box(st, Vector3(px + ex * sc, 1.657 * sc, pz + 0.121 * sc), Vector3(0.024, 0.026, 0.014) * sc, Color("#20262a"))
		_det_box(st, Vector3(px + ex * sc, 1.687 * sc, pz + 0.117 * sc), Vector3(0.058, 0.014, 0.014) * sc, Color("#241c17"))
	_det_box(st, Vector3(px, 1.632 * sc, pz + 0.128 * sc), Vector3(0.036, 0.052, 0.024) * sc, Color("#c9976f"))
	_det_box(st, Vector3(px, 1.578 * sc, pz + 0.120 * sc), Vector3(0.086, 0.022, 0.018) * sc, Color("#2e231c"))
	_det_box(st, Vector3(px, 1.556 * sc, pz + 0.116 * sc), Vector3(0.062, 0.012, 0.014) * sc, Color("#8f4a3c"))
	_det_box(st, Vector3(px, 1.532 * sc, pz + 0.116 * sc), Vector3(0.040, 0.010, 0.012) * sc, Color("#c08a6a"))
	for sgn in [-1.0, 1.0]:
		_det_box(st, Vector3(px + sgn * 0.28 * sc, 1.24 * sc, pz + 0.05 * sc), Vector3(0.13, 0.40, 0.14) * sc, shirt)
		_det_box(st, Vector3(px + sgn * 0.28 * sc, 1.02 * sc, pz + 0.20 * sc), Vector3(0.12, 0.26, 0.12) * sc, shirt)
		_det_box(st, Vector3(px + sgn * 0.28 * sc, 0.94 * sc, pz + 0.26 * sc), Vector3(0.10, 0.10, 0.10) * sc, skin)

# تركيب عربية الملاكي على الأرض بالظبط — مستخدم في عربية اللاعب وعربية الدورية
func _fit_sedan_road(asset: Node3D, target_length: float) -> void:
	var bounds := AABB()
	var first := true
	for child in asset.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		var bb: AABB = mi.transform * mi.get_aabb()
		var par := mi.get_parent()
		while par != null and par != asset:
			if par is Node3D:
				bb = (par as Node3D).transform * bb
			par = par.get_parent()
		bounds = bb if first else bounds.merge(bb)
		first = false
	if first:
		return
	var long_side: float = maxf(bounds.size.x, bounds.size.z)
	var yaw: float = 0.0 if bounds.size.x >= bounds.size.z else PI * 0.5
	var s: float = target_length / long_side
	var placed: AABB = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3.ZERO) * bounds
	var center := placed.get_center()
	asset.scale = Vector3.ONE * s
	asset.rotation.y = yaw
	asset.position = Vector3(-center.x, -0.30 - placed.position.y, -center.z)

func _build_police_car(pos: Vector3) -> Node3D:
	var body := AnimatableBody3D.new()
	# من غير sync: إحنا اللي بنحرّكها كل فريم، والـsync كان بيرجّع مكانها القديم
	body.sync_to_physics = false
	body.position = Vector3(pos.x, pos.y + 0.30, pos.z)
	body.rotation.y = PI
	# نفس عربية الملاكي بالظبط (نفس الموديل والعجل والشبابيك والفوانيس)
	var asset := load("res://assets/tripo/sedan.glb").instantiate() as Node3D
	_fit_sedan_road(asset, 4.36)
	_dust_materials(asset, Color(0.99, 0.99, 1.0), 0.16)
	body.add_child(asset)
	# الدهان الكحلي بتاع الدورية: شريط على الجناب + الكابوت
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var navy := Color("#16243a")
	_det_box(st, Vector3(-0.55, 0.40, 0.900), Vector3(1.15, 0.15, 0.012), navy)
	_det_box(st, Vector3(-0.55, 0.40, -0.900), Vector3(1.15, 0.15, 0.012), navy)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _detail_mat()
	body.add_child(mi)
	# كلمة شرطة على الشريط الكحلي
	for side_z in [-0.912, 0.912]:
		var lbl := Label3D.new()
		lbl.text = "شرطة"
		lbl.font = font_b
		lbl.font_size = 56
		lbl.pixel_size = 0.0026
		lbl.width = 0
		lbl.double_sided = false
		lbl.modulate = Color("#f2f5f7")
		lbl.position = Vector3(-0.55, 0.40, side_z)
		lbl.rotation.y = 0.0 if side_z > 0.0 else PI
		body.add_child(lbl)
	# الفانوس اللي بينوّر أزرق وأحمر
	police_lights = []
	for i in 2:
		var lb := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.30, 0.09, 0.34)
		lb.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#1f52d8") if i == 0 else Color("#d02a22")
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 2.6
		lb.material_override = m
		lb.position = Vector3(0.05, 1.04, -0.19 + float(i) * 0.38)
		body.add_child(lb)
		police_lights.append(lb)
	# جسم تصادم زي عربية الملاكي
	var col := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = Vector3(4.20, 1.30, 1.80)
	col.shape = shp
	col.position = Vector3(0, 0.52, 0)
	body.add_child(col)
	return body

# ============ قطاع الطرق ============
const Crime = preload("res://data/crime.gd")
var crime
var mugger: Node3D
var mug_panel: Control
var mug_title: Label
var mug_buttons: Array = []
var mug_card: Panel
var mug_open := false
var _panel_mode := "mug"
var _mug_cool := 0.0
var _mug_pos := Vector3.ZERO
var _mug_rng := RandomNumberGenerator.new()
var _mug_t := 0.0

func _is_night() -> bool:
	var h: float = clock_min / 60.0
	return h >= 20.5 or h < 5.0

# ============ ناس القصة: شكل لكل واحد ============
func _det_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (b - a).cross(d - a).normalized()
	for v in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.set_color(col)
		st.add_vertex(v)

# مقطع مربع بين نقطتين — دراعات ورجلين بمفاصل مش صناديق
func _det_prism(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: Vector2, r1: Vector2, col: Color) -> void:
	var axis := (p1 - p0).normalized()
	var up := Vector3(0, 1, 0) if absf(axis.dot(Vector3(0, 1, 0))) < 0.95 else Vector3(1, 0, 0)
	var side := axis.cross(up).normalized()
	var fwd := side.cross(axis).normalized()
	var c0 := [p0 + side * r0.x + fwd * r0.y, p0 - side * r0.x + fwd * r0.y, p0 - side * r0.x - fwd * r0.y, p0 + side * r0.x - fwd * r0.y]
	var c1 := [p1 + side * r1.x + fwd * r1.y, p1 - side * r1.x + fwd * r1.y, p1 - side * r1.x - fwd * r1.y, p1 + side * r1.x - fwd * r1.y]
	for i in 4:
		var j := (i + 1) % 4
		_det_quad(st, c0[i], c0[j], c1[j], c1[i], col)
	_det_quad(st, c0[0], c0[1], c0[2], c0[3], col)
	_det_quad(st, c1[3], c1[2], c1[1], c1[0], col)

func _det_hand(st: SurfaceTool, px: float, py: float, pz: float, skin: Color, sgn: float) -> void:
	_det_box(st, Vector3(px, py, pz), Vector3(0.062, 0.085, 0.036), skin)
	for f in 4:
		var fx: float = px + sgn * (-0.021 + f * 0.014)
		_det_box(st, Vector3(fx, py - 0.052, pz + 0.004), Vector3(0.012, 0.045, 0.028), skin)
	_det_box(st, Vector3(px + sgn * 0.030, py - 0.012, pz + 0.016), Vector3(0.020, 0.030, 0.024), skin)

# جسم آدمي: أكتاف أوسع من الوسط، دراعات بمفاصل، رجلين بركبة، راس بملامح
func _det_person(body: SurfaceTool, head: SurfaceTool, kind: String) -> void:
	var skin := Color("#d2a077")
	var shirt := Color("#8fb4c9")
	var pants := Color("#39434d")
	var shoe := Color("#23262a")
	var hair := Color("#241c18")
	var dress := Color("#3d4a52")
	var scarf := Color("#5b2f3a")
	var skin_d := skin.darkened(0.10)
	if kind == "mom":
		skin = Color("#d9a982"); skin_d = skin.darkened(0.10)
		shirt = Color("#3d4a52"); dress = Color("#3d4a52"); pants = dress; shoe = Color("#2a2226"); scarf = Color("#6b3341")
	elif kind == "boss":
		shirt = Color("#e8eef3"); pants = Color("#2f3a44"); shoe = Color("#1b1d20")
	elif kind == "karim":
		shirt = Color("#2f3a3f"); pants = Color("#31435a"); shoe = Color("#20242a"); hair = Color("#22262a")
	elif kind.begins_with("crowd"):
		var ci := int(kind.substr(5)) % 5
		var pal: Array = [
			[Color("#8fb4c9"), Color("#39434d")],
			[Color("#c9b8a0"), Color("#3a3f46")],
			[Color("#a8b6a0"), Color("#2f3540")],
			[Color("#b9a2a2"), Color("#404a55")],
			[Color("#9aa6b8"), Color("#333a42")],
		][ci]
		shirt = pal[0]; pants = pal[1]
		skin = [Color("#d2a077"), Color("#bd8757"), Color("#e0b48c"), Color("#a9754a"), Color("#d8a982")][ci]
		skin_d = skin.darkened(0.10)
		if ci == 2:
			hair = Color("#3a2f28")

	# ===== رجلين =====
	var dress_hide := kind == "mom"
	for sgn in [-1.0, 1.0]:
		var hip := Vector3(sgn * 0.085, 0.90, 0.0)
		var knee := Vector3(sgn * 0.095, 0.47, 0.015)
		var ankle := Vector3(sgn * 0.095, 0.09, -0.01)
		if dress_hide:
			pass
		else:
			_det_prism(body, hip, knee, Vector2(0.078, 0.082), Vector2(0.058, 0.062), pants)
			_det_prism(body, knee, ankle, Vector2(0.055, 0.060), Vector2(0.042, 0.048), pants)
		_det_box(body, Vector3(sgn * 0.095, 0.035, 0.045), Vector3(0.105, 0.070, 0.235), shoe)
	# تنورة الأم
	if dress_hide:
		_det_prism(body, Vector3(0, 1.03, 0), Vector3(0, 0.55, 0), Vector2(0.150, 0.100), Vector2(0.175, 0.115), dress)
		_det_prism(body, Vector3(0, 0.55, 0), Vector3(0, 0.12, 0), Vector2(0.175, 0.115), Vector2(0.190, 0.125), dress)
		_det_box(body, Vector3(0, 0.075, 0.02), Vector3(0.30, 0.055, 0.22), shoe)
	# ===== حوض ووسط =====
	_det_prism(body, Vector3(0, 0.86, 0), Vector3(0, 1.03, 0), Vector2(0.150, 0.100), Vector2(0.140, 0.092), pants if not dress_hide else dress)
	# ===== صدر وأكتاف =====
	if kind == "mom":
		_det_prism(body, Vector3(0, 1.03, 0), Vector3(0, 1.39, 0), Vector2(0.132, 0.090), Vector2(0.176, 0.100), shirt)
	else:
		_det_prism(body, Vector3(0, 1.03, 0), Vector3(0, 1.39, 0), Vector2(0.140, 0.092), Vector2(0.196, 0.105), shirt)
	if kind == "mom":
		_det_box(body, Vector3(0, 1.376, 0.0), Vector3(0.272, 0.052, 0.162), shirt)
	else:
		_det_box(body, Vector3(0, 1.378, 0.0), Vector3(0.345, 0.070, 0.185), shirt)
		for sgn in [-1.0, 1.0]:
			_det_box(body, Vector3(sgn * 0.172, 1.330, 0.0), Vector3(0.095, 0.115, 0.150), shirt)
	if kind == "boss":
		_det_box(body, Vector3(0, 1.24, 0.108), Vector3(0.048, 0.30, 0.020), Color("#2f4d78"))
		_det_box(body, Vector3(0, 1.05, 0.096), Vector3(0.44, 0.045, 0.020), Color("#2b333b"))
	# ===== دراعات =====
	for sgn in [-1.0, 1.0]:
		var sh := Vector3(sgn * 0.182, 1.355, 0.0)
		var el := Vector3(sgn * 0.232, 1.09, 0.030)
		var wr := Vector3(sgn * 0.212, 0.83, 0.075)
		if kind == "mom":
			sh = Vector3(sgn * 0.132, 1.372, 0.0)
			el = Vector3(sgn * 0.206, 1.075, 0.030)
			wr = Vector3(sgn * 0.196, 0.83, 0.075)
		var sleeve := shirt if kind != "mom" else dress
		_det_prism(body, sh, el, Vector2(0.068, 0.062) if kind == "mom" else Vector2(0.055, 0.058), Vector2(0.045, 0.048), sleeve)
		_det_prism(body, el, wr, Vector2(0.043, 0.046), Vector2(0.032, 0.035), skin if kind == "karim" else sleeve)
		_det_hand(body, wr.x, wr.y - 0.045, wr.z, skin, sgn)
	if kind == "mom":
		_det_box(body, Vector3(0, 1.352, 0.010), Vector3(0.240, 0.070, 0.180), scarf)
		_det_box(body, Vector3(-0.055, 1.240, 0.098), Vector3(0.105, 0.240, 0.040), scarf)
		_det_box(body, Vector3(0.055, 1.240, 0.098), Vector3(0.105, 0.240, 0.040), scarf)
	# ===== رقبة =====
	if kind == "mom":
		_det_prism(body, Vector3(0, 1.35, 0), Vector3(0, 1.53, 0), Vector2(0.078, 0.070), Vector2(0.058, 0.054), scarf)
	else:
		_det_prism(body, Vector3(0, 1.38, 0), Vector3(0, 1.50, 0), Vector2(0.048, 0.048), Vector2(0.044, 0.044), skin_d)

	# ===== الراس (حول محور الرقبة) =====
	var hy := 0.0
	if kind == "mom":
		_det_box(head, Vector3(0, hy + 0.145, 0.0), Vector3(0.164, 0.140, 0.186), skin)
	else:
		_det_prism(head, Vector3(0, hy + 0.005, 0.005), Vector3(0, hy + 0.075, 0.008), Vector2(0.072, 0.078), Vector2(0.090, 0.094), skin)  # فك
		_det_box(head, Vector3(0, hy + 0.142, 0.0), Vector3(0.190, 0.135, 0.195), skin)  # جمجمة
	# قفا الراس
	_det_box(head, Vector3(0, hy + 0.142, -0.078), Vector3(0.180, 0.132, 0.068), hair if kind != "mom" else scarf)
	# عينين
	for ex in [-0.048, 0.048]:
		_det_box(head, Vector3(ex, hy + 0.150, 0.096), Vector3(0.050, 0.030, 0.016), Color("#f4f1e8"))
		_det_box(head, Vector3(ex, hy + 0.150, 0.104), Vector3(0.021, 0.024, 0.010), Color("#20262a"))
		_det_box(head, Vector3(ex, hy + 0.180, 0.098), Vector3(0.052, 0.013, 0.012), Color("#241c17"))
	# أنف
	_det_prism(head, Vector3(0, hy + 0.158, 0.096), Vector3(0, hy + 0.124, 0.114), Vector2(0.022, 0.010), Vector2(0.030, 0.014), skin_d)
	# فم
	_det_box(head, Vector3(0, hy + 0.092, 0.100), Vector3(0.052, 0.013, 0.012), Color("#8f4a3c"))
	_det_box(head, Vector3(0, hy + 0.080, 0.098), Vector3(0.044, 0.011, 0.010), skin_d)
	# ودان
	for sgn in [-1.0, 1.0]:
		_det_box(head, Vector3(sgn * 0.096, hy + 0.145, 0.0), Vector3(0.022, 0.055, 0.040), skin_d)
	# شعر / طرحة / كاب
	if kind == "mom":
		# طرحة: غلاف حوالين الراس والرقبة والوش باين من قدام
		_det_box(head, Vector3(0, hy + 0.145, -0.022), Vector3(0.190, 0.164, 0.190), scarf)   # غلاف الراس
		_det_box(head, Vector3(0, hy + 0.208, 0.052), Vector3(0.178, 0.044, 0.084), scarf)    # غطا الجبهة
		_det_box(head, Vector3(0, hy - 0.030, -0.020), Vector3(0.176, 0.244, 0.186), scarf)   # تحت الدقن والرقبة
		_det_box(head, Vector3(0, hy - 0.082, -0.020), Vector3(0.162, 0.112, 0.146), scarf)   # نازل على الكتفين من ورا
	elif kind == "karim":
		_det_box(head, Vector3(0, hy + 0.232, 0.0), Vector3(0.205, 0.055, 0.205), hair)
		_det_box(head, Vector3(0, hy + 0.208, 0.128), Vector3(0.190, 0.020, 0.090), hair)
	else:
		_det_prism(head, Vector3(0, hy + 0.195, 0.0), Vector3(0, hy + 0.250, -0.004), Vector2(0.098, 0.102), Vector2(0.062, 0.066), hair)
		_det_box(head, Vector3(0, hy + 0.200, -0.088), Vector3(0.185, 0.120, 0.045), hair)
	# شنطة كريم
	if kind == "karim":
		_det_prism(body, Vector3(-0.10, 1.36, 0.02), Vector3(0.245, 0.99, -0.03), Vector2(0.016, 0.012), Vector2(0.016, 0.012), Color("#3a3128"))
		_det_box(body, Vector3(0.255, 0.90, -0.05), Vector3(0.115, 0.165, 0.075), Color("#5a4a35"))
		_det_box(body, Vector3(0.255, 0.985, -0.05), Vector3(0.120, 0.030, 0.080), Color("#4a3d2c"))

var npcs: Array = []

func _build_npc(kind: String, pos: Vector3, face_y: float) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = face_y
	world.add_child(n)
	var body_st := SurfaceTool.new()
	body_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var head_st := SurfaceTool.new()
	head_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_det_person(body_st, head_st, kind)
	var bmi := MeshInstance3D.new()
	bmi.mesh = body_st.commit()
	bmi.material_override = _detail_mat()
	n.add_child(bmi)
	var hp := Node3D.new()
	hp.position = Vector3(0, 1.49, 0)
	hp.scale = Vector3(1.16, 1.02, 1.16)
	n.add_child(hp)
	var hmi := MeshInstance3D.new()
	hmi.mesh = head_st.commit()
	hmi.material_override = _detail_mat()
	hp.add_child(hmi)
	npcs.append({"root": n, "head": hp, "base_y": 1.50, "phase": randf() * TAU})
	return n

func _npc_idle(delta: float) -> void:
	if npcs.is_empty():
		return
	var t := Time.get_ticks_msec() / 1000.0
	for e in npcs:
		var root: Node3D = e["root"]
		var head: Node3D = e["head"]
		if root == null or not is_instance_valid(root):
			continue
		var breath := sin(t * 1.5 + float(e["phase"])) * 0.006
		head.position.y = float(e["base_y"]) + breath
		var to := player.global_position - root.global_position
		var want := atan2(to.x, to.z) - root.rotation.y
		while want > PI:
			want -= TAU
		while want < -PI:
			want += TAU
		want = clampf(want, -0.85, 0.85)
		head.rotation.y = lerp_angle(head.rotation.y, want, clampf(delta * 2.2, 0.0, 1.0))

func _build_mugger(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hoodie := Color("#3a3f46")
	var jeans := Color("#2f3a4a")
	var shoes := Color("#1d1f22")
	var skin := Color("#c2916a")
	var blade := Color("#b9c0c6")
	# رجلين وجزم
	for sgn in [-1.0, 1.0]:
		_det_box(st, Vector3(0.0, 0.06, sgn * 0.10), Vector3(0.30, 0.12, 0.15), shoes)
		_det_box(st, Vector3(0.0, 0.45, sgn * 0.10), Vector3(0.24, 0.72, 0.15), jeans)
	# جسم وهودي
	_det_box(st, Vector3(0.0, 1.05, 0.0), Vector3(0.36, 0.56, 0.46), hoodie)
	_det_box(st, Vector3(0.0, 1.34, 0.0), Vector3(0.40, 0.22, 0.50), hoodie)
	# وش داخل الكابوشن
	_det_box(st, Vector3(0.06, 1.40, 0.0), Vector3(0.16, 0.20, 0.22), skin)
	_det_box(st, Vector3(-0.06, 1.47, 0.0), Vector3(0.14, 0.24, 0.44), Color("#2f343a"))
	# إيدين
	_det_box(st, Vector3(0.02, 1.02, 0.26), Vector3(0.12, 0.40, 0.12), hoodie)
	_det_box(st, Vector3(0.14, 0.94, -0.24), Vector3(0.12, 0.36, 0.12), hoodie)
	_det_box(st, Vector3(0.20, 0.80, -0.24), Vector3(0.09, 0.09, 0.09), skin)
	# مطواة في إيده
	_det_box(st, Vector3(0.24, 0.80, -0.24), Vector3(0.02, 0.20, 0.02), blade)
	_det_box(st, Vector3(0.24, 0.68, -0.24), Vector3(0.05, 0.08, 0.05), Color("#4a4f55"))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _detail_mat()
	n.add_child(mi)
	return n

func _mug_spawn() -> void:
	if mugger != null or world == null:
		return
	var side: float = 1.0 if player.global_position.x < 0.0 else -1.0
	_mug_pos = Vector3(player.global_position.x + side * 9.0, 0.02, player.global_position.z)
	mugger = _build_mugger(_mug_pos)
	world.add_child(mugger)
	crime.start(int(stats["money"]))
	_show_toast("واحد واقفلك في الطريق.", 3.0)

func _mug_update(delta: float) -> void:
	if crime == null:
		crime = Crime.new()
	_mug_cool = maxf(0.0, _mug_cool - delta)
	if mug_open:
		return
	if location != "street" or world == null:
		if mugger != null:
			mugger.queue_free()
			mugger = null
		return
	if mugger == null:
		if driving or controls_locked or _mug_cool > 0.0 or not _is_night():
			return
		_mug_t += delta
		if _mug_t > 3.0:
			_mug_t = 0.0
			if _mug_rng.randf() < 0.5:
				_mug_spawn()
		return
	# بيمشي نحيتك
	var to: Vector3 = player.global_position - _mug_pos
	to.y = 0.0
	var d := to.length()
	if d > 2.5:
		_mug_pos += to.normalized() * minf(2.1 * delta, d - 2.3)
		mugger.position = _mug_pos
		mugger.rotation.y = atan2(to.x, to.z) + PI
	else:
		mugger.rotation.y = atan2(to.x, to.z) + PI
		_open_mug_panel()

func _build_mug_panel(parent: Control) -> void:
	mug_panel = Control.new()
	mug_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mug_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	mug_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	mug_panel.visible = false
	parent.add_child(mug_panel)
	var card := Panel.new()
	var mug_dim := ColorRect.new()
	mug_dim.color = Color(0.03, 0.05, 0.08, 0.92)
	mug_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mug_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mug_panel.add_child(mug_dim)
	card.add_theme_stylebox_override("panel", _panel_style(Color("#1b2a4a"), 22, Color("#ffc940")))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = -300
	card.offset_right = 300
	card.offset_top = -366
	card.offset_bottom = -40
	mug_card = card
	mug_panel.add_child(card)
	mug_title = _label(card, "", font_b, 18, Color("#f3ecdd"), Vector2(20, 14), Vector2(560, 132))
	mug_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mug_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mug_buttons = []
	var y := 152.0
	for id in ["pay", "fight", "run", "extra"]:
		var b := Button.new()
		if font_b:
			b.add_theme_font_override("font", font_b)
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_color_override("font_color", Color("#2a1414"))
		b.add_theme_stylebox_override("normal", _panel_style(Color(0.93, 0.89, 0.81, 0.95), 16, Color(1, 1, 1, 0.3)))
		b.add_theme_stylebox_override("pressed", _panel_style(Color(0.95, 0.78, 0.74, 0.98), 16))
		b.add_theme_stylebox_override("hover", _panel_style(Color(0.97, 0.94, 0.87, 0.98), 16))
		b.position = Vector2(20, y)
		b.size = Vector2(560, 46)
		b.pressed.connect(_panel_choice.bind(id))
		card.add_child(b)
		if id == "extra":
			b.visible = false
		mug_buttons.append(b)
		y += 52.0

func _fit_card(n: int) -> void:
	if mug_card:
		mug_card.offset_top = -float(210 + n * 52)

func _open_mug_panel() -> void:
	_fit_card(3)
	if mug_panel == null or mug_open:
		return
	_panel_mode = "mug"
	mug_open = true
	controls_locked = true
	move_input = Vector2.ZERO
	mug_panel.visible = true
	var lbl := "قطاع طريق — «هات اللي في جيبك.»"
	mug_title.text = lbl + "\nبيطلب " + ar_num(str(crime.demand)) + " ج.م."
	mug_buttons[0].text = "اديله الفلوس  (" + ar_num(str(crime.demand)) + " ج.م)"
	mug_buttons[1].text = "اضربه"
	mug_buttons[2].text = "اجري"

func _panel_choice(id: String) -> void:
	if sfx:
		sfx.play_click()
	if _panel_mode == "shop":
		_shop_choice(id)
	elif _panel_mode == "bus":
		_bus_choice(id)
	elif _panel_mode == "dealer":
		_dealer_choice(id)
	elif _panel_mode == "dealer_fin":
		_dealer_fin_choice(id)
	elif _panel_mode == "dealer_sell":
		_dealer_sell_choice(id)
	elif _panel_mode == "doc":
		_doc_choice(id)
	elif _panel_mode == "bus_stop":
		_bus_stop_choice(id)
	elif _panel_mode == "story":
		_story_choice(id)
	else:
		_mug_choice(id)

func _open_shop_panel() -> void:
	_fit_card(3)
	if mug_panel == null or mug_open:
		return
	_panel_mode = "shop"
	mug_open = true
	controls_locked = true
	move_input = Vector2.ZERO
	mug_panel.visible = true
	if _is_night():
		mug_title.text = "البقالة — الكاشير سرحان في الموبايل والدرج قدامك.\nتعمل إيه؟"
	else:
		mug_title.text = "البقالة — الكاشير واقف ورا الكاشير.\nتعمل إيه؟"
	mug_buttons[0].text = "افتح الدرج وخد اللي فيه" if _is_night() else "افتح الدرج قدامه"
	mug_buttons[1].text = "اسأل الكاشير على حاجة"
	mug_buttons[2].text = "امشي"

func _shop_choice(id: String) -> void:
	if crime == null:
		return
	_panel_mode = "mug"
	mug_open = false
	controls_locked = false
	if mug_panel:
		mug_panel.visible = false
	match id:
		"pay":
			var r: Dictionary = crime.rob_shop(_mug_rng, _is_night())
			stats["money"] = int(stats["money"]) + int(r["money"])
			if float(r["heat"]) > 0.0 and police != null:
				police.report("steal_shop")
			_show_toast(str(r["text"]), 4.5)
			_save()
			_file_case("steal_shop")
		"fight":
			var line := ""
			if spent_today > 0:
				line = "الكاشير: مشترياتك النهاردة " + ar_num(str(spent_today)) + " جنيه. شكرًا."
			elif crime.shop_taken:
				line = "الكاشير: الدرج فاضي خلاص النهاردة، روح اشتري من بره."
			else:
				var lines := [
					"الكاشير: الأرز بـ" + ar_num("25") + " والزيت بـ" + ar_num("65") + ". هات اللي أنت عايزه وأنا أحاسبك.",
					"الكاشير: الدرج مليان النهاردة، اليوم ماشي حاله والحمد لله.",
					"الكاشير: الكاميرا اللي فوق الباب شغالة، خد بالك وأنت داخل.",
					"الكاشير: لو محتاج حاجة مش موجودة قولي وأنا أجيبها بكرة.",
				]
				line = str(lines[_mug_rng.randi() % lines.size()])
			_show_toast(line, 4.0)
		_:
			_show_toast("سيبتها ومشيت.", 2.5)

func _mug_choice(id: String) -> void:
	if crime == null:
		return
	var r: Dictionary = crime.resolve(id, int(stats["money"]), _mug_rng)
	stats["money"] = maxi(0, int(stats["money"]) + int(r["money"]))
	stats["health"] = clampf(float(stats["health"]) + float(r["health"]), 0.0, 100.0)
	if float(r["heat"]) > 0.0 and police != null:
		police.report("mugging" if id == "fight" else "resist")
		if id == "fight":
			_file_case("mugging")
	_mug_close()
	_show_toast(str(r["text"]), 4.5)
	_save()

func _mug_close() -> void:
	mug_open = false
	controls_locked = false
	_mug_cool = 240.0
	if mug_panel:
		mug_panel.visible = false
	if mugger != null:
		mugger.queue_free()
		mugger = null

func _police_update(delta: float) -> void:
	if police == null:
		return
	police.tick(delta)
	_signal_update(delta)
	if sfx:
		sfx.set_siren(police.chase and driving)
	police.cash_on_hand = int(stats["money"])
	_police_cool = maxf(0.0, _police_cool - delta)
	_light_t += delta
	# الرادار والإشارة: بيتقاسوا وانت سايق بس
	if driving and vehicle:
		var vx: float = vehicle.global_position.x
		var spd: float = vehicle.speed_kmh()
		if _last_car_x > signal_x and vx <= signal_x and signal_red and not _red_flag:
			_red_flag = true
			police.report("run_red")
			_show_toast("عدّيت الإشارة وهي حمرا. العسكري شافك.", 3.5)
		if vx < checkpoint_x + 14.0 and vx > checkpoint_x + 4.0:
			_radar_speed = maxf(_radar_speed, spd)
		elif vx <= checkpoint_x + 4.0 and _radar_speed > 0.0 and not _radar_flag:
			if _radar_speed > 40.0:
				_radar_flag = true
				police.report("speeding")
				_show_toast("الرادار جابك على " + ar_num(str(int(round(_radar_speed)))) + " كم/س.", 3.5)
		_last_car_x = vx
	var on := fmod(_light_t, 0.62) < 0.31
	for i in police_lights.size():
		if is_instance_valid(police_lights[i]):
			var lm := police_lights[i].material_override as StandardMaterial3D
			if lm:
				var bright: bool = on if i == 0 else (not on)
				lm.emission_energy_multiplier = 2.6 if bright else 0.55
	if police_car == null:
		return
	# AnimatableBody3D بترجّع مكان قديم في نفس الفريم، فبنحتفظ بالمكان عندنا
	if not _police_pos_ready:
		_police_pos = police_car.global_position
		_police_pos_ready = true
	var pc: Vector3 = _police_pos
	# مطاردة: الدورية بتحاول تلحق العربية
	if police.chase and driving and vehicle:
		var to: Vector3 = vehicle.global_position - pc
		to.y = 0.0
		var dist := to.length()
		if dist > 6.4:
			var spd: float = 13.0 + float(police.level) * 3.5
			var step: float = minf(spd * delta, dist - 6.4)
			pc += to.normalized() * step
			_police_pos = pc
			police_car.global_position = pc
			police_car.rotation.y = atan2(-to.z, to.x)
	if police_open or _police_cool > 0.0:
		return
	# العسكري بيشاورلك تقف عند الحاجز
	if driving and vehicle:
		var vx2: float = vehicle.global_position.x
		if not _stop_requested and vx2 <= checkpoint_x + 5.0 and vx2 > checkpoint_x - 8.0:
			_stop_requested = true
			_stop_t = 0.0
			_show_toast("العسكري بيشاورلك: قف على جنب.", 3.0)
		if _stop_requested:
			if vehicle.speed_kmh() < 4.0:
				_stop_t += delta
				if _stop_t > 0.7:
					_open_police_panel()
			else:
				_stop_t = 0.0
		elif police.chase and police.level >= 2:
			var d2: float = Vector2(vx2 - pc.x, vehicle.global_position.z - pc.z).length()
			if d2 < 7.0 and vehicle.speed_kmh() < 7.0:
				_stop_t += delta
				if _stop_t > 1.0:
					_open_police_panel()
			else:
				_stop_t = 0.0

func _police_witness() -> bool:
	# حد شافك؟ لو فيه عربية زحمة أو حد قريب
	if traffic == null:
		return false
	for m in traffic.movers:
		if is_instance_valid(m) and (m as Node3D).global_position.distance_to(player.global_position) < 14.0:
			return true
	return false

# ===== المتجر =====
var btn_store: Button
var store_panel: Control
var store_title: Label
var store_buttons: Array = []
var pay_stub_panel: Control
var pay_stub_title: Label
var _pay_pending := ""

func _build_store_panel(parent: Control) -> void:
	store_panel = Control.new()
	store_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	store_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	store_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	store_panel.visible = false
	parent.add_child(store_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.08, 0.92)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	store_panel.add_child(dim)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _panel_style(Color("#1b2436"), 24, Color(1, 0.85, 0.55, 0.35)))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = -320
	card.offset_right = 320
	card.offset_top = -470
	card.offset_bottom = -40
	store_panel.add_child(card)
	store_title = _label(card, "", font_b, 18, Color("#f3ecdd"), Vector2(20, 12), Vector2(600, 150))
	store_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	store_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	store_buttons = []
	var y := 170.0
	for i in 5:
		var b := Button.new()
		if font_b:
			b.add_theme_font_override("font", font_b)
		b.add_theme_font_size_override("font_size", 19)
		b.add_theme_color_override("font_color", Color("#12222c"))
		b.add_theme_stylebox_override("normal", _panel_style(Color(0.93, 0.89, 0.81, 0.95), 16, Color(1, 1, 1, 0.3)))
		b.add_theme_stylebox_override("pressed", _panel_style(Color(0.72, 0.88, 0.85, 0.98), 16))
		b.add_theme_stylebox_override("hover", _panel_style(Color(0.97, 0.94, 0.87, 0.98), 16))
		b.position = Vector2(20, y)
		b.size = Vector2(600, 44)
		b.pressed.connect(_store_choice.bind(i))
		card.add_child(b)
		store_buttons.append(b)
		y += 50.0
	# بانل الدفع (stub)
	pay_stub_panel = Control.new()
	pay_stub_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pay_stub_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	pay_stub_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	pay_stub_panel.visible = false
	parent.add_child(pay_stub_panel)
	var dim2 := ColorRect.new()
	dim2.color = Color(0.03, 0.05, 0.08, 0.92)
	dim2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pay_stub_panel.add_child(dim2)
	var card2 := Panel.new()
	card2.add_theme_stylebox_override("panel", _panel_style(Color("#241b2a"), 24, Color(1, 0.85, 0.55, 0.35)))
	card2.anchor_left = 0.5
	card2.anchor_right = 0.5
	card2.anchor_top = 1.0
	card2.anchor_bottom = 1.0
	card2.offset_left = -300
	card2.offset_right = 300
	card2.offset_top = -330
	card2.offset_bottom = -60
	pay_stub_panel.add_child(card2)
	pay_stub_title = _label(card2, "", font_b, 18, Color("#f3ecdd"), Vector2(20, 16), Vector2(560, 170))
	pay_stub_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pay_stub_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var back := Button.new()
	if font_b:
		back.add_theme_font_override("font", font_b)
	back.text = "رجوع"
	back.add_theme_font_size_override("font_size", 20)
	back.add_theme_color_override("font_color", Color("#12222c"))
	back.add_theme_stylebox_override("normal", _panel_style(Color(0.93, 0.89, 0.81, 0.95), 16, Color(1, 1, 1, 0.3)))
	back.position = Vector2(20, 200)
	back.size = Vector2(560, 46)
	back.pressed.connect(_close_pay_stub)
	card2.add_child(back)

func _sub_active() -> bool:
	return int(stats.get("sub_until_day", 0)) >= day

func _open_store() -> void:
	if store_panel == null or mug_open or police_open:
		return
	controls_locked = true
	move_input = Vector2.ZERO
	store_panel.visible = true
	store_title.text = "المتجر — معاك " + ar_money(int(stats["money"])) + " ج.م في اللعبة\nالأسعار بالجنيه المصري الحقيقي. الدفع لسه مش موصول."
	var labels := []
	for pk in STORE_PACKS:
		labels.append(ar_money(int(pk["coins"])) + " ج.م في اللعبة  —  " + ar_num(str(int(pk["price"]))) + " ج.م حقيقي")
	labels.append("اشتراك شهري: " + ar_num(str(SUB_PRICE)) + " ج.م — " + ar_money(SUB_DAILY) + " ج.م كل يوم لمدة " + ar_num(str(SUB_DAYS)) + " يوم" + ("  (شغال)" if _sub_active() else ""))
	labels.append("رجوع")
	for i in store_buttons.size():
		store_buttons[i].text = String(labels[i])
		store_buttons[i].disabled = false

func _store_choice(i: int) -> void:
	if i == 4:
		store_panel.visible = false
		controls_locked = false
		return
	if i == 3:
		_open_pay_stub("اشتراك شهري — " + ar_num(str(SUB_PRICE)) + " ج.م", "sub")
		return
	var pk: Dictionary = STORE_PACKS[i]
	_open_pay_stub(ar_money(int(pk["coins"])) + " ج.م في اللعبة — " + ar_num(str(int(pk["price"]))) + " ج.م حقيقي", String(pk["id"]))

# خطوة الدفع: واجهة منفصلة مستنية بوابة الدفع. مفيش أي اتصال شبكة هنا.
func _open_pay_stub(what: String, pending: String) -> void:
	_pay_pending = pending
	store_panel.visible = false
	pay_stub_panel.visible = true
	pay_stub_title.text = "الدفع\n" + what + "\n\nبوابة الدفع لسه مش موصولة. أول ما تتوصل (Play Billing أو بوابة مصرية) الشغل هنا بيتم في دالة واحدة: `_payment_complete()`."

func _close_pay_stub() -> void:
	pay_stub_panel.visible = false
	_pay_pending = ""
	controls_locked = false
	_open_store()

# بتتنادى من بوابة الدفع بعد ما الدفع ينجح. دلوقتي مفيش حاجة بتناديها.
func _payment_complete() -> void:
	if _pay_pending == "":
		return
	if _pay_pending == "sub":
		stats["sub_until_day"] = maxi(int(stats.get("sub_until_day", 0)), day) + SUB_DAYS
		stats["sub_claim_day"] = -1
		_show_toast("الاشتراك اتفعّل " + ar_num(str(SUB_DAYS)) + " يوم. " + ar_money(SUB_DAILY) + " كل يوم.", 4.5)
	else:
		for pk in STORE_PACKS:
			if String(pk["id"]) == _pay_pending:
				stats["money"] = int(stats["money"]) + int(pk["coins"])
				_show_toast("اتضاف " + ar_money(int(pk["coins"])) + " ج.م.", 4.0)
	_pay_pending = ""
	pay_stub_panel.visible = false
	controls_locked = false
	_save()

# الاشتراك: مكافأة يومية مرة واحدة في اليوم
# جايزة أحسن موظف: كل ٣٠ يوم، لو خلّصت مهام كفاية، بتاخد جايزة واحدة من ٣ (فلوس/عربية/شقة).
# الترتيب مقروء للاعب: عدد المهام اللي سلّمتها في الشهر هو المقياس.
const AWARD_EVERY_DAYS := 30
const AWARD_NEED_POINTS := 15
const AWARD_CASH := 100000

func _award_progress() -> int:
	return int(stats.get("perf_points", 0))

func _award_check() -> void:
	if day < AWARD_EVERY_DAYS:
		return
	if int(stats.get("award_day", 0)) >= day:
		return
	if _award_progress() < AWARD_NEED_POINTS:
		return
	stats["award_day"] = day
	stats["perf_points"] = 0
	var n := int(stats.get("awards", 0))
	var kind: String = ["cash", "car", "home"][n % 3]
	if kind == "car" and not bool(stats.get("has_car", false)):
		stats["has_car"] = true
		stats["car_kind"] = "corolla"
		stats["car_name"] = "تويوتا كورولا"
		stats["car_value"] = 48000
		car_pos = Vector3(6.50, 0.34, 1.35)
		# لو اللاعب واقف في الشارع دلوقتي، ننزّل العربية على طول قدام البيت
		if location == "street" and world != null and vehicle == null:
			_build_vehicle(Vector3(6.50, 0.015, 1.55), 4.36)
		_show_toast("جايزة أحسن موظف: الشركة إدتك عربية! نزلت قصاد البيت. شوف كارت هدفك.", 6.0)
	elif kind == "home":
		stats["home_tier"] = int(stats.get("home_tier", 0)) + 1
		_show_toast("جايزة أحسن موظف: شقة أحسن! اتأجرتلك شقة أكبر.", 6.0)
	else:
		stats["money"] = int(stats["money"]) + AWARD_CASH
		_show_toast("جايزة أحسن موظف: " + ar_money(AWARD_CASH) + " جنيه نزلوا حسابك.", 6.0)
	stats["awards"] = n + 1
	_save()

# ============ عقد اليومية + الإيجار ============
# الدورة: عقد النهاردة → فلوس → إيجار → لازم عقد بكرة. من غير الاتنين مع بعض،
# الفلوس مجرد رقم بيزيد ومفيش حاجة بتطارد اللاعب.

const RENT_EVERY_DAYS := 7
const RENT_AMOUNT := 600
const CONTRACT_DEADLINE := 22.0 * 60.0

var contract_panel: Panel = null
var contract_title: Label = null
var contract_line: Label = null
var rent_line: Label = null
var _contract_cache := ""

func _contract_text() -> String:
	match String(stats.get("contract_id", "lessons")):
		"work":
			return "خلّص مهمة شغل في الشركة"
		"errand":
			return "عدّي على السجل المدني"
	return "سلّم ٣ دروس برمجة"

func _contract_target() -> int:
	match String(stats.get("contract_id", "lessons")):
		"work":
			return 1
		"errand":
			return 1
	return 3

func _contract_pay() -> int:
	match String(stats.get("contract_id", "lessons")):
		"work":
			return 400
		"errand":
			return 250
	return 350

func _contract_prog_now() -> int:
	match String(stats.get("contract_id", "lessons")):
		"work":
			return int(stats.get("today_work", 0))
		"errand":
			return int(stats.get("today_errand", 0))
	return int(stats.get("today_lessons", 0))

func _contract_new_day() -> void:
	stats["today_lessons"] = 0
	stats["today_work"] = 0
	stats["today_errand"] = 0
	stats["contract_done"] = false
	stats["contract_prog"] = 0
	stats["contract_day"] = day
	var pool := ["lessons", "work", "errand"]
	var pick: String = String(pool[posmod(day * 7 + 3, pool.size())])
	if day < 2:
		pick = "lessons"
	stats["contract_id"] = pick
	_contract_cache = ""
	_contract_paint()
	_show_toast("عقد اليومية: " + _contract_text() + " — قبل ١٠ بالليل.", 5.5)

func _contract_tick() -> void:
	if int(stats.get("contract_day", -1)) != day:
		return
	if String(stats.get("contract_id", "lessons")) == "errand" and location == "civil":
		stats["today_errand"] = 1
	var prog := _contract_prog_now()
	stats["contract_prog"] = prog
	if not bool(stats.get("contract_done", false)):
		if prog >= _contract_target():
			stats["contract_done"] = true
			var pay := _contract_pay()
			stats["money"] = int(stats["money"]) + pay
			stats["mood"] = minf(100.0, float(stats["mood"]) + 8.0)
			_show_toast("العقد خلص. " + ar_money(pay) + " جنيه نزلوا، ومزاجك اتحسن.", 4.5)
			_save()
		elif clock_min >= CONTRACT_DEADLINE:
			stats["contract_done"] = true
			stats["mood"] = maxf(0.0, float(stats["mood"]) - 12.0)
			stats["energy"] = maxf(0.0, float(stats["energy"]) - 6.0)
			stats["money"] = maxi(0, int(stats["money"]) - 50)
			_show_toast("فوّت عقد اليومية. مزاجك نزل، و٥٠ جنيه غرامة.", 5.0)
			_save()
	_contract_paint()

func _rent_check() -> void:
	var due := int(stats.get("rent_due_day", RENT_EVERY_DAYS))
	if day < due:
		return
	stats["rent_due_day"] = due + RENT_EVERY_DAYS
	if int(stats["money"]) >= RENT_AMOUNT:
		stats["money"] = int(stats["money"]) - RENT_AMOUNT
		_show_toast("الإيجار: " + ar_money(RENT_AMOUNT) + " جنيه اتخصموا. فاضل ٧ أيام.", 5.0)
	elif not bool(stats.get("rent_helped", false)):
		stats["rent_helped"] = true
		_show_toast("الإيجار كان هيعدّي. أمك سددته المرة دي — دي آخر مرة.", 6.0)
	else:
		stats["mood"] = maxf(0.0, float(stats["mood"]) - 20.0)
		stats["energy"] = maxf(0.0, float(stats["energy"]) - 10.0)
		var t := int(stats.get("home_tier", 0))
		if t > 0:
			stats["home_tier"] = t - 1
			_show_toast("مقدرتش تسدد الإيجار. نزلت لسكن أرخص، ومزاجك في الأرض.", 6.0)
		else:
			_show_toast("مقدرتش تسدد الإيجار. مزاجك في الأرض وطاقتك نزلت.", 6.0)
	_save()
	_contract_cache = ""
	_contract_paint()

func _build_contract_panel(parent: Control) -> void:
	contract_panel = Panel.new()
	contract_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.106, 0.165, 0.29, 0.94), 16, Color(1, 0.79, 0.25, 0.30)))
	contract_panel.anchor_left = 1.0
	contract_panel.anchor_right = 1.0
	contract_panel.anchor_top = 0.0
	contract_panel.anchor_bottom = 0.0
	contract_panel.offset_left = -330
	contract_panel.offset_right = -24
	contract_panel.offset_top = 384
	contract_panel.offset_bottom = 496
	contract_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	contract_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(contract_panel)
	contract_title = Label.new()
	contract_title.text = "عقد اليومية"
	if font_b:
		contract_title.add_theme_font_override("font", font_b)
	contract_title.add_theme_font_size_override("font_size", 17)
	contract_title.add_theme_color_override("font_color", Color("#ffc940"))
	contract_title.position = Vector2(14, 10)
	contract_title.size = Vector2(282, 24)
	contract_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	contract_title.layout_direction = Control.LAYOUT_DIRECTION_RTL
	contract_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contract_panel.add_child(contract_title)
	contract_line = Label.new()
	if font_b:
		contract_line.add_theme_font_override("font", font_b)
	contract_line.add_theme_font_size_override("font_size", 16)
	contract_line.add_theme_color_override("font_color", Color("#f3ecdd"))
	contract_line.position = Vector2(14, 36)
	contract_line.size = Vector2(282, 46)
	contract_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	contract_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	contract_line.layout_direction = Control.LAYOUT_DIRECTION_RTL
	contract_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contract_panel.add_child(contract_line)
	rent_line = Label.new()
	if font_b:
		rent_line.add_theme_font_override("font", font_b)
	rent_line.add_theme_font_size_override("font_size", 15)
	rent_line.add_theme_color_override("font_color", Color("#9fe8ff"))
	rent_line.position = Vector2(14, 86)
	rent_line.size = Vector2(282, 24)
	rent_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rent_line.layout_direction = Control.LAYOUT_DIRECTION_RTL
	rent_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contract_panel.add_child(rent_line)
	_contract_cache = ""
	_contract_paint()

func _contract_paint() -> void:
	if contract_line == null or rent_line == null:
		return
	var left := int(round(CONTRACT_DEADLINE - clock_min))
	var state := ""
	if bool(stats.get("contract_done", false)):
		state = "خلص النهاردة"
	else:
		state = "%d/%d · فاضل %d ساعة" % [_contract_prog_now(), _contract_target(), maxi(0, int(left / 60.0))]
	var rent_left := int(stats.get("rent_due_day", RENT_EVERY_DAYS)) - day
	var rent_txt := ""
	if rent_left <= 0:
		rent_txt = "الإيجار مستحق النهاردة"
	elif rent_left == 1:
		rent_txt = "الإيجار بكرة · " + ar_money(RENT_AMOUNT)
	else:
		rent_txt = "الإيجار بعد %d يوم · %s" % [rent_left, ar_money(RENT_AMOUNT)]
	var key := _contract_text() + "|" + state + "|" + rent_txt
	if key == _contract_cache:
		return
	_contract_cache = key
	contract_line.text = _contract_text() + "\n" + state
	rent_line.text = rent_txt
	rent_line.add_theme_color_override("font_color", Color("#ff8f7a") if rent_left <= 1 else Color("#9fe8ff"))

func _sub_daily_tick() -> void:
	if not _sub_active():
		return
	if int(stats.get("sub_claim_day", -1)) == day:
		return
	stats["sub_claim_day"] = day
	stats["money"] = int(stats["money"]) + SUB_DAILY
	_show_toast("اشتراكك: اتضاف " + ar_money(SUB_DAILY) + " ج.م النهاردة.", 3.5)
	_save()

func _build_police_panel(parent: Control) -> void:
	police_panel = Control.new()
	police_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	police_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	police_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	police_panel.visible = false
	parent.add_child(police_panel)
	var p_dim := ColorRect.new()
	p_dim.color = Color(0.03, 0.05, 0.08, 0.92)
	p_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	police_panel.add_child(p_dim)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _panel_style(Color("#1b2436"), 24, Color(1, 0.78, 0.78, 0.35)))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = -320
	card.offset_right = 320
	card.offset_top = -448
	card.offset_bottom = -40
	police_panel.add_child(card)
	police_title = _label(card, "", font_b, 18, Color("#f3ecdd"), Vector2(20, 12), Vector2(600, 158))
	police_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	police_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	police_buttons = []
	var ids := ["show", "bribe", "refuse", "run"]
	var y := 174.0
	for id in ids:
		var b := Button.new()
		if font_b:
			b.add_theme_font_override("font", font_b)
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_color_override("font_color", Color("#12222c"))
		b.add_theme_stylebox_override("normal", _panel_style(Color(0.93, 0.89, 0.81, 0.95), 16, Color(1, 1, 1, 0.3)))
		b.add_theme_stylebox_override("pressed", _panel_style(Color(0.72, 0.88, 0.85, 0.98), 16))
		b.add_theme_stylebox_override("hover", _panel_style(Color(0.97, 0.94, 0.87, 0.98), 16))
		b.position = Vector2(20, y)
		b.size = Vector2(600, 46)
		b.pressed.connect(_police_choice.bind(id))
		card.add_child(b)
		police_buttons.append(b)
		y += 52.0

func _open_police_panel() -> void:
	_fit_card(3)
	if police == null or police_panel == null:
		return
	police_open = true
	controls_locked = true
	move_input = Vector2.ZERO
	if vehicle:
		vehicle.set_inputs(0.0, 0.0, 1.0)
	police_panel.visible = true
	_police_refresh()

func _police_refresh() -> void:
	if police == null:
		return
	# الأوراق بتتقرا من حالة اللاعب دلوقتي — الرخصة والبطاقة والتأمين
	police.docs = {"license": bool(stats.get("license", false)), "car_license": bool(stats.get("car_license", false)), "insurance": bool(stats.get("insurance", false)), "id": _id_valid()}
	police.cash_on_hand = int(stats["money"])
	var missing: Array = police.missing_docs()
	var doc_names := {"license": "رخصة قيادة", "car_license": "رخصة عربية", "insurance": "تأمين", "id": "بطاقة قومية سارية"}
	var miss_txt := ""
	if missing.is_empty():
		miss_txt = "الأوراق كلها معاك."
	else:
		var parts := []
		for m in missing:
			parts.append(str(doc_names[m]))
		miss_txt = "ناقصك: " + "، ".join(parts)
	var road_txt := ""
	if _radar_flag:
		road_txt += "\nالرادار جابك على " + ar_num(str(int(round(_radar_speed)))) + " كم/س."
	if _red_flag:
		road_txt += "\nوعدّيت الإشارة الحمرا."
	police_title.text = "كمين شرطة — العسكري بيقول: «الأوراق لو سمحت.»\n" + miss_txt + road_txt
	var road_fine := 0
	if _radar_flag:
		road_fine += 150
	if _red_flag:
		road_fine += 250
	var opts: Array = police.checkpoint_options()
	for i in police_buttons.size():
		var o: Dictionary = opts[i]
		var txt: String = str(o["label"])
		var oid := str(o["id"])
		if oid == "show" or oid == "no_docs":
			var total: int = int(o["cost"]) + road_fine
			if total > 0:
				txt += "  (غرامة %s ج.م)" % ar_num(str(total))
		elif oid == "call_home":
			var ch_total: int = int(o["cost"]) + road_fine
			txt += "  (مصاريف %s ج.م)" % ar_num(str(ch_total))
		if not bool(o["ok"]):
			txt += "  — مش متاح"
		police_buttons[i].text = txt
		police_buttons[i].disabled = false

func _police_choice(id: String) -> void:
	if police == null:
		return
	var r: Dictionary = police.resolve(id, _police_witness())
	var fine: int = int(r["fine"])
	var pocket: int = int(r["pocket"])
	# مخالفات الطريق (رادار/إشارة) بتتحسب مع غرامة الأوراق لو اخترت توريهم
	var road_fine := 0
	if id == "show" or id == "no_docs" or id == "call_home":
		if _radar_flag:
			road_fine += 150
		if _red_flag:
			road_fine += 250
	fine += road_fine
	var waited: int = int(r.get("wait", 0))
	if waited > 0:
		clock_min += float(waited)
		_show_toast("استنيت " + ar_num(str(waited)) + " دقيقة في الكمين.", 3.0)
	if fine > 0:
		stats["money"] = maxi(0, int(stats["money"]) - fine)
	if pocket > 0:
		stats["money"] = maxi(0, int(stats["money"]) - pocket)
	var msg: String = str(r["text"])
	if road_fine > 0:
		msg += " ومخالفات طريق " + ar_money(road_fine) + " جنيه."
	police.cash_on_hand = int(stats["money"])
	if police.level >= 5:
		_police_close()
		_start_prison()
		return
	if police.level >= 4:
		var a: Dictionary = police.arrest()
		stats["money"] = maxi(0, int(stats["money"]) - int(a["pocket_taken"]))
		clock_min += float(a["hours"]) * 60.0
		_police_close()
		_go_to("home")
		_show_toast(str(a["text"]), 5.0)
		_save()
		return
	_police_close()
	_show_toast(msg, 4.0)
	_save()

func _police_close() -> void:
	police_open = false
	controls_locked = false
	_stop_t = 0.0
	_stop_requested = false
	_red_flag = false
	_radar_flag = false
	_radar_speed = 0.0
	_police_cool = 14.0
	if police_panel:
		police_panel.visible = false


# ============ البقالة ============
var spent_today := 0
var salary_day := 0
var work_steps: Array = []
var work_checks: Array = []
var work_time_label: Label
var work_popup: Control
var work_reward_label: Label
var _iv_company := ""

# ============ القهوة ============
# ============ الجامع ============
# ============ السجل المدني ============
func _build_civil() -> void:
	world = Node3D.new()
	world.name = "Civil"
	add_child(world)
	var W := 10.0
	var D := 8.0
	var H := 3.4
	var wall := Color("#e9e6d8")
	var terrazo := _texmat(load("res://assets/textures/Tiles139_Color_512.jpg"), Color("#efe9db"), 9.0, 0.40)
	boxm(world, Vector3(0, -0.1, 0), Vector3(W * 2, 0.2, D * 2), terrazo)
	box(world, Vector3(0, H + 0.1, 0), Vector3(W * 2, 0.2, D * 2), Color("#f4f1e6"), false)
	box(world, Vector3(0, H / 2, -D), Vector3(W * 2, H, 0.2), wall)
	box(world, Vector3(-W, H / 2, 0), Vector3(0.2, H, D * 2), wall)
	box(world, Vector3(W, H / 2, 0), Vector3(0.2, H, D * 2), wall)
	box(world, Vector3(-6.5, H / 2, D), Vector3(7.0, H, 0.2), wall)
	box(world, Vector3(6.5, H / 2, D), Vector3(7.0, H, 0.2), wall)
	box(world, Vector3(0, 3.1, D), Vector3(4.0, 1.0, 0.2), wall, false)
	# شبابيك الخدمة
	box(world, Vector3(0, 0.62, -6.6), Vector3(16.0, 1.24, 0.9), Color("#8a8272"))
	box(world, Vector3(0, 1.30, -6.6), Vector3(16.2, 0.10, 1.05), Color("#cdc6b4"), false)
	for i in 3:
		var wx := -4.6 + i * 4.6
		box(world, Vector3(wx, 2.05, -6.55), Vector3(2.6, 1.4, 0.12), Color("#9fb6bf"), false)
		box(world, Vector3(wx, 2.05, -6.48), Vector3(2.7, 0.10, 0.16), Color("#6f6a5e"), false)
		box(world, Vector3(wx, 1.62, -6.35), Vector3(1.2, 0.16, 0.30), Color("#d8d2c0"), false)
		# موظف ورا الشباك
		if _build_rigged("res://assets/people/woman_formal.glb", Vector3(wx, 0.0, -7.2), 0.0, 1.62, "Idle") == null:
			_build_npc("crowd%d" % (i + 2), Vector3(wx, 0.0, -7.2), 0.0)
	# إضاءة الصالة
	for lz3 in [-4.0, 1.6]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 2.55, lz3)
		lamp.light_energy = 0.75
		lamp.omni_range = 14.0
		lamp.light_color = Color("#fff3dc")
		world.add_child(lamp)
	# حبل الطابور
	for i in 5:
		box(world, Vector3(-6.4 + i * 3.2, 0.55, -3.6), Vector3(0.10, 1.1, 0.10), Color("#6f6a5e"), false)
	box(world, Vector3(0, 0.95, -3.6), Vector3(12.6, 0.05, 0.05), Color("#8f2a24"), false)
	# زحمة الناس: واقفين في الطابور ومتكدسين على الشبابيك
	var crowd := [
		[-5.6, -3.0, 0.2], [-4.2, -3.1, 0.1], [-2.6, -2.9, -0.2], [-1.0, -3.0, 0.3],
		[0.6, -3.2, 0.0], [2.2, -2.9, 0.25], [3.8, -3.1, -0.15], [5.4, -3.0, 0.1],
		[-3.4, -4.6, 0.15], [-0.2, -4.8, -0.1], [3.0, -4.7, 0.2], [6.2, -4.5, 0.0],
	]
	var models := ["res://assets/people/casual_2.glb", "res://assets/people/casual_2.glb", "res://assets/people/casual_2.glb", "res://assets/people/casual_2.glb"]
	var tints := [Color("#ffffff"), Color("#c8d2e0"), Color("#e2d8c4"), Color("#b9c4b2"), Color("#d9d2dc"), Color("#cfc6b4"), Color("#ffffff"), Color("#c2ccd8"), Color("#e6ddcf"), Color("#b6bfc6"), Color("#d2c8bc"), Color("#cbd6c2")]
	var facings := [3.14, 3.30, 2.95, 3.45, 3.05, 2.80, 3.35, 3.10, 3.50, 2.90, 3.25, 3.00]
	for ci in crowd.size():
		var c: Array = crowd[ci]
		var who := _build_rigged("res://assets/people/casual_2.glb", Vector3(float(c[0]), 0.0, float(c[1])), float(facings[ci % facings.size()]), 1.58 + 0.09 * float(ci % 4), "Idle_Neutral", tints[ci % tints.size()])
		if who == null:
			_build_npc("crowd%d" % (ci % 5), Vector3(float(c[0]), 0.0, float(c[1])), float(facings[ci % facings.size()]))
	# ستات واقفة في الصالة (لبس محتشم)
	_build_rigged("res://assets/people/woman_casual.glb", Vector3(-8.6, 0.0, -2.6), 2.6, 1.60, "Idle")
	_build_rigged("res://assets/people/woman_formal.glb", Vector3(8.6, 0.0, -2.2), 3.5, 1.62, "Idle")
	# كراسي بلاستيك في الصالة + شاشة أرقام
	for side in [-1.0, 1.0]:
		for col in 2:
			for row in 3:
				var cx: float = float(side) * (8.55 + float(col) * 0.62)
				var cz: float = 0.6 + float(row) * 1.02
				var cc := Color("#b8412f") if (col + row) % 2 == 0 else Color("#2f5f8a")
				box(world, Vector3(cx, 0.40, cz), Vector3(0.34, 0.05, 0.34), cc, false)
				box(world, Vector3(cx, 0.60, cz + 0.17), Vector3(0.34, 0.34, 0.05), cc, false)
				for lx in [-0.11, 0.11]:
					for lz in [-0.11, 0.11]:
						box(world, Vector3(cx + lx, 0.19, cz + lz), Vector3(0.04, 0.38, 0.04), Color("#8f8a7e"), false)
	for nz in [-3.0, 0.6, 3.6]:
		box(world, Vector3(0, H - 0.12, nz), Vector3(9.0, 0.08, 0.22), Color("#f2f4e8"), false, true)
	box(world, Vector3(2.4, 2.55, -6.9), Vector3(2.4, 0.7, 0.10), Color("#1f2a30"), false)
	var disp := Label3D.new()
	disp.text = "٢٤٧"
	disp.font = font_b
	disp.font_size = 150
	disp.pixel_size = 0.006
	disp.width = 0
	disp.modulate = Color("#7dffa0")
	disp.position = Vector3(2.4, 2.55, -6.82)
	world.add_child(disp)
	# ورق وطوابع وأباجورة على الكونتر
	for i in 7:
		box(world, Vector3(-6.0 + i * 1.9, 1.38, -6.5), Vector3(0.42, 0.05, 0.30), Color("#f4f1e4"), false)
	box(world, Vector3(4.0, 1.52, -6.5), Vector3(0.30, 0.26, 0.22), Color("#2f3338"), false)
	box(world, Vector3(4.0, 1.74, -6.5), Vector3(0.12, 0.18, 0.12), Color("#c9c2b0"), false)
	# لافتات الصالة ولوحة إعلانات
	for sx2 in [-5.2, 0.0, 5.2]:
		box(world, Vector3(sx2, 2.99, -7.90), Vector3(2.6, 0.52, 0.08), Color("#2f5346"), false)
	box(world, Vector3(-7.6, 1.9, -6.85), Vector3(1.8, 1.2, 0.06), Color("#cfc6b0"), false)
	for ni in 3:
		box(world, Vector3(-7.6, 2.15 - ni * 0.34, -6.80), Vector3(1.3, 0.22, 0.02), Color("#f2eee2"), false)
	var sg1 := Label3D.new()
	sg1.text = "سجل مدني"
	sg1.font = font_b
	sg1.font_size = 80
	sg1.pixel_size = 0.006
	sg1.width = 0
	sg1.modulate = Color("#f4ecd8")
	sg1.position = Vector3(-5.2, 2.99, -7.84)
	world.add_child(sg1)
	var sg2 := Label3D.new()
	sg2.text = "أحوال مدنية"
	sg2.font = font_b
	sg2.font_size = 70
	sg2.pixel_size = 0.006
	sg2.width = 0
	sg2.modulate = Color("#f4ecd8")
	sg2.position = Vector3(0.0, 2.99, -7.84)
	world.add_child(sg2)
	var sg3 := Label3D.new()
	sg3.text = "شباك ٣ — بطاقات"
	sg3.font = font_b
	sg3.font_size = 62
	sg3.pixel_size = 0.006
	sg3.width = 0
	sg3.modulate = Color("#f4ecd8")
	sg3.position = Vector3(5.2, 2.99, -7.84)
	world.add_child(sg3)
	# ماكينة تذاكر ولافتة تعليمات
	box(world, Vector3(-8.6, 0.9, 1.2), Vector3(0.8, 1.8, 0.6), Color("#4a5560"))
	box(world, Vector3(-8.6, 1.62, 1.2), Vector3(0.62, 0.36, 0.06), Color("#9fd0b0"), false)
	box(world, Vector3(-8.9, 2.4, -2.0), Vector3(0.08, 1.2, 2.4), Color("#f2ecdd"), false)
	# كراسي انتظار على اليمين
	for i in 3:
		box(world, Vector3(7.4, 0.45, -1.0 + i * 1.4), Vector3(1.6, 0.08, 0.42), Color("#5c6470"), false)
		box(world, Vector3(7.4, 0.75, -1.0 + i * 1.4), Vector3(1.6, 0.5, 0.08), Color("#5c6470"), false)
	box(world, Vector3(0, H - 0.35, 0), Vector3(1.6, 0.10, 0.6), Color("#cfc9b8"), false, true)

func _build_mosque() -> void:
	world = Node3D.new()
	world.name = "Mosque"
	add_child(world)
	var W := 9.0
	var D := 9.0
	var H := 4.6
	var wall := Color("#efe8d6")
	box(world, Vector3(0, -0.1, 0), Vector3(W * 2, 0.2, D * 2), Color("#8d7f63"))
	box(world, Vector3(0, 0.02, 0.6), Vector3(W * 2 - 1.0, 0.04, D * 2 - 3.0), Color("#6d2f33"), false)
	for i in 9:
		box(world, Vector3(0, 0.05, -2.6 + i * 0.9), Vector3(W * 2 - 1.2, 0.01, 0.06), Color("#b9905a"), false)
	box(world, Vector3(0, H + 0.1, 0), Vector3(W * 2, 0.2, D * 2), Color("#f4eeda"), false)
	box(world, Vector3(0, H / 2, -D), Vector3(W * 2, H, 0.2), wall)
	box(world, Vector3(-W, H / 2, 0), Vector3(0.2, H, D * 2), wall)
	box(world, Vector3(W, H / 2, 0), Vector3(0.2, H, D * 2), wall)
	box(world, Vector3(-6.0, H / 2, D), Vector3(6.0, H, 0.2), wall)
	box(world, Vector3(6.0, H / 2, D), Vector3(6.0, H, 0.2), wall)
	box(world, Vector3(0, 3.7, D), Vector3(6.0, 1.8, 0.2), wall, false)
	# المحراب
	box(world, Vector3(0, 1.5, -D + 0.30), Vector3(2.2, 3.0, 0.55), Color("#3f6b58"), false)
	box(world, Vector3(0, 1.5, -D + 0.50), Vector3(1.7, 2.6, 0.30), Color("#2f5346"), false)
	box(world, Vector3(0, 2.95, -D + 0.42), Vector3(2.6, 0.18, 0.5), Color("#c9b27a"), false)
	# المنبر
	for i in 4:
		box(world, Vector3(3.2, 0.22 + i * 0.34, -D + 0.9 + i * 0.42), Vector3(1.3, 0.34, 0.42), Color("#6b4a33"), false)
	box(world, Vector3(3.2, 1.72, -D + 2.4), Vector3(1.4, 0.5, 0.5), Color("#7a5533"), false)
	# أعمدة ونجف
	for px in [-4.6, 4.6]:
		for pz in [-3.6, 1.6]:
			box(world, Vector3(px, H / 2, pz), Vector3(0.36, H, 0.36), Color("#e0d7c0"), false)
	box(world, Vector3(0, H - 0.5, -1.0), Vector3(1.2, 0.18, 1.2), Color("#c9b27a"), true, true)
	box(world, Vector3(0, H - 0.75, -1.0), Vector3(0.12, 0.5, 0.12), Color("#8a8577"), false)
	# رف الجزمة عند الباب
	box(world, Vector3(-6.4, 0.5, 7.4), Vector3(2.6, 0.1, 0.9), Color("#7a5533"), false)
	box(world, Vector3(-6.4, 0.22, 7.4), Vector3(0.12, 0.5, 0.8), Color("#5c3f28"), false)
	for i in 5:
		box(world, Vector3(-7.4 + i * 0.5, 0.60, 7.4), Vector3(0.26, 0.10, 0.42), Color("#3a3630") if i % 2 == 0 else Color("#6b5a44"), false)
	# سجادة وبساط صغير جانب
	box(world, Vector3(-4.8, 0.045, 2.6), Vector3(2.4, 0.02, 3.4), Color("#7a3a3a"), false)

func _build_cafe() -> void:
	world = Node3D.new()
	world.name = "Cafe"
	add_child(world)
	var W := 8.0
	var D := 6.0
	var H := 3.3
	var wall := Color("#e6dcc6")
	var wood := Color("#7a5533")
	var dark := Color("#4a3a2a")
	box(world, Vector3(0, -0.1, 0), Vector3(W * 2, 0.2, D * 2), Color("#b9a98d"))
	box(world, Vector3(0, H + 0.1, 0), Vector3(W * 2, 0.2, D * 2), Color("#f2ecdd"), false)
	box(world, Vector3(0, H / 2, -D), Vector3(W * 2, H, 0.2), wall)
	box(world, Vector3(-W, H / 2, 0), Vector3(0.2, H, D * 2), wall)
	box(world, Vector3(W, H / 2, 0), Vector3(0.2, H, D * 2), wall)
	box(world, Vector3(-5.0, H / 2, D), Vector3(6.0, H, 0.2), wall)
	box(world, Vector3(5.0, H / 2, D), Vector3(6.0, H, 0.2), wall)
	box(world, Vector3(0, 2.9, D), Vector3(2.0, 0.8, 0.2), wall, false)
	# كاشير وركنة الشاي
	box(world, Vector3(0, 0.55, -4.6), Vector3(6.4, 1.1, 0.9), wood)
	box(world, Vector3(0, 1.13, -4.6), Vector3(6.6, 0.08, 1.0), Color("#d9cfb8"), false)
	box(world, Vector3(-1.7, 1.42, -4.75), Vector3(0.75, 0.55, 0.55), Color("#8f959b"), false)
	box(world, Vector3(-1.7, 1.70, -4.75), Vector3(0.6, 0.08, 0.42), Color("#c3c8cc"), false)
	for i in 5:
		box(world, Vector3(0.4 + i * 0.42, 1.28, -4.72), Vector3(0.16, 0.22, 0.16), Color("#efe9da"), false)
	# رفوف الكوبايات على الحيطة
	for r in 2:
		box(world, Vector3(2.6, 1.9 + r * 0.55, -5.85), Vector3(2.6, 0.06, 0.28), Color("#8d6a44"), false)
		for i in 6:
			box(world, Vector3(1.6 + i * 0.40, 2.02 + r * 0.55, -5.85), Vector3(0.13, 0.17, 0.13), Color("#e7e0cf"), false)
	# طرابيزات وقعدات
	for tz in [-1.4, 1.6]:
		for tx in [-4.4, -1.4, 1.6, 4.4]:
			box(world, Vector3(tx, 0.74, tz), Vector3(1.0, 0.08, 1.0), Color("#9a7448"), false)
			box(world, Vector3(tx, 0.37, tz), Vector3(0.12, 0.74, 0.12), dark, false)
			for side in [-1.0, 1.0]:
				box(world, Vector3(tx + side * 0.78, 0.45, tz), Vector3(0.44, 0.06, 0.44), Color("#6b5a3f"), false)
				box(world, Vector3(tx + side * 0.96, 0.66, tz), Vector3(0.06, 0.44, 0.44), Color("#6b5a3f"), false)
	# تليفزيون وشيشة
	box(world, Vector3(-W + 0.16, 2.0, 1.2), Vector3(0.1, 1.1, 1.8), Color("#2b2f33"), false)
	box(world, Vector3(-W + 0.24, 2.0, 1.2), Vector3(0.04, 0.95, 1.6), Color("#7fa9b8"), false)
	for sx in [-2.9, 2.9]:
		box(world, Vector3(sx, 0.14, -0.4), Vector3(0.42, 0.28, 0.42), Color("#8a6a3c"), false)
		box(world, Vector3(sx, 0.62, -0.4), Vector3(0.10, 0.75, 0.10), Color("#5c5347"), false)
		box(world, Vector3(sx, 1.02, -0.4), Vector3(0.26, 0.16, 0.26), Color("#3c3a34"), false)
	_build_npc("owner", Vector3(0.2, 0.0, -5.2), 0.0)

# ============ الورشة ============
func _build_garage() -> void:
	world = Node3D.new()
	world.name = "Garage"
	add_child(world)
	var W := 10.0
	var D := 8.0
	var H := 4.2
	var wall := Color("#9c9a92")
	box(world, Vector3(0, -0.1, 0), Vector3(W * 2, 0.2, D * 2), Color("#7f7d76"))
	box(world, Vector3(0, H + 0.1, 0), Vector3(W * 2, 0.2, D * 2), Color("#8d8b84"), false)
	box(world, Vector3(0, H / 2, -D), Vector3(W * 2, H, 0.2), wall)
	box(world, Vector3(-W, H / 2, 0), Vector3(0.2, H, D * 2), wall)
	box(world, Vector3(W, H / 2, 0), Vector3(0.2, H, D * 2), wall)
	box(world, Vector3(-6.5, H / 2, D), Vector3(7.0, H, 0.2), wall)
	box(world, Vector3(6.5, H / 2, D), Vector3(7.0, H, 0.2), wall)
	box(world, Vector3(0, 3.6, D), Vector3(6.0, 1.2, 0.2), Color("#6f7470"), false)
	# رافعة
	box(world, Vector3(0, 0.16, 0.6), Vector3(3.4, 0.16, 1.9), Color("#4c5157"), false)
	box(world, Vector3(0, 0.34, 0.6), Vector3(3.1, 0.08, 1.7), Color("#6d737a"), false)
	for sx in [-1.5, 1.5]:
		box(world, Vector3(sx, 1.2, 0.6), Vector3(0.22, 2.0, 0.22), Color("#3d4247"), false)
		box(world, Vector3(sx, 2.1, 0.6), Vector3(0.44, 0.14, 0.44), Color("#2f3338"), false)
	# حيطة العِدة
	box(world, Vector3(0, 2.2, -D + 0.14), Vector3(6.0, 2.0, 0.08), Color("#6b6a63"), false)
	for i in 7:
		box(world, Vector3(-2.4 + i * 0.8, 2.6, -D + 0.20), Vector3(0.08, 0.9, 0.08), Color("#b9bdc2"), false)
		box(world, Vector3(-2.4 + i * 0.8, 2.15, -D + 0.20), Vector3(0.24, 0.12, 0.08), Color("#8f9398"), false)
	# بنش شغل وبراميل
	box(world, Vector3(-6.6, 0.45, -3.2), Vector3(3.2, 0.12, 1.2), Color("#6a4f34"), false)
	box(world, Vector3(-6.6, 0.22, -3.2), Vector3(0.2, 0.45, 1.0), Color("#4a3a2a"), false)
	box(world, Vector3(-7.4, 0.62, -3.2), Vector3(0.5, 0.22, 0.5), Color("#3f4b58"), false)
	for k in 4:
		box(world, Vector3(6.4, 0.20 + k * 0.30, -4.4), Vector3(0.66, 0.28, 0.66), Color("#26282a"), false)
	for k in 3:
		box(world, Vector3(8.2, 0.45, -1.0 - k * 0.9), Vector3(0.58, 0.9, 0.58), Color("#8a5a2a") if k % 2 == 0 else Color("#3f4b58"), false)
	box(world, Vector3(-8.4, 2.4, 3.0), Vector3(0.9, 0.6, 0.6), Color("#b8412f"), false)
	# عربية على الرافعة
	var work_car := _make_car_mesh("128")
	work_car.position = Vector3(0, 0.40, 0.6)
	work_car.rotation.y = PI * 0.5
	world.add_child(work_car)
	# بقع زيت وأرضية مبلولة
	for spot in [[-3.4, 0.02, 2.4, 1.6], [3.8, 0.02, -1.6, 1.2], [-1.2, 0.02, -3.4, 0.9]]:
		box(world, Vector3(spot[0], spot[1], spot[2]), Vector3(spot[3], 0.02, spot[3] * 0.7), Color("#3a3a36"), false)
	# رف قطع غيار على الحيطة اليمين
	box(world, Vector3(W - 0.35, 1.2, -1.0), Vector3(0.5, 2.0, 3.2), Color("#5c5a53"), false)
	for r in 3:
		box(world, Vector3(W - 0.55, 0.6 + r * 0.65, -1.0), Vector3(0.55, 0.06, 3.0), Color("#7a7870"), false)
		for i in 4:
			box(world, Vector3(W - 0.55, 0.78 + r * 0.65, -2.1 + i * 0.72), Vector3(0.34, 0.26, 0.34), Color("#6b7078") if (i + r) % 2 == 0 else Color("#8a5a2a"), false)
	_build_npc("owner", Vector3(-6.0, 0.0, -2.6), 1.2)

func _build_shop() -> void:
	world = Node3D.new()
	world.name = "Shop"
	add_child(world)
	var W := 5.5
	var D := 4.0
	var H := 3.2
	var wall := Color("#e1dcd1")
	var floor_mat := _street_surface(_tile_tex(Color("#a7a296"), Color("#8f8a7f")), 0.42, 0.72)
	boxm(world, Vector3(0, -0.1, 0), Vector3(W * 2, 0.2, D * 2), floor_mat)
	box(world, Vector3(0, H + 0.1, 0), Vector3(W * 2, 0.2, D * 2), wall, false)
	box(world, Vector3(0, H / 2, -D), Vector3(W * 2, H, 0.2), wall)
	box(world, Vector3(-W, H / 2, 0), Vector3(0.2, H, D * 2), wall)
	box(world, Vector3(W, H / 2, 0), Vector3(0.2, H, D * 2), wall)
	box(world, Vector3(-3.0, H / 2, D), Vector3(5.0, H, 0.2), wall)
	box(world, Vector3(3.0, H / 2, D), Vector3(5.0, H, 0.2), wall)
	box(world, Vector3(0, 2.85, D), Vector3(1.6, 0.7, 0.2), wall, false)
	box(world, Vector3(0, 1.1, D - 0.06), Vector3(1.5, 2.2, 0.1), Color("#687e7f"), false)
	var band := Color("#557770")
	box(world, Vector3(0, 2.49, -D + 0.12), Vector3(W * 2, 0.27, 0.045), band, false)
	for x in [-W + 0.12, W - 0.12]:
		box(world, Vector3(x, 2.49, 0), Vector3(0.045, 0.27, D * 2 - 0.2), band, false)
	for z in [-1.65, 1.15]:
		box(world, Vector3(0, H - 0.055, z), Vector3(2.25, 0.06, 0.23), Color("#6c7373"), false)
		var diffuser := box(world, Vector3(0, H - 0.089, z), Vector3(2.16, 0.025, 0.16), Color("#e7e0cc"), false, true)
		diffuser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Downward spot instead of an omni: an omni blew a white hotspot across the ceiling.
	var light := SpotLight3D.new()
	light.position = Vector3(0, 3.02, 0.15)
	light.rotation.x = -PI * 0.5
	light.light_color = Color("#fff6e6")
	light.light_energy = 2.7
	light.light_specular = 0.03
	light.spot_range = 8.5
	light.spot_angle = 80.0
	light.spot_angle_attenuation = 0.9
	light.shadow_enabled = false
	world.add_child(light)
	# Low fill so the walls and ceiling do not go flat grey under the spot.
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 1.72, 0.55)
	fill.light_color = Color("#fff3e0")
	fill.light_energy = 0.5
	fill.light_specular = 0.0
	fill.omni_range = 6.5
	fill.shadow_enabled = false
	world.add_child(fill)

	var goods := SurfaceTool.new()
	goods.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shop_shelf(Vector3(-3.4, 0, -1.6), "أرز ومكرونة", 0, goods)
	_shop_shelf(Vector3(-1.1, 0, -1.6), "معلبات", 1, goods)
	_shop_shelf(Vector3(1.2, 0, -1.6), "بسكويت", 2, goods)
	# ظل تلامس ناعم تحت الأرفف وعلى حواف الحيطة
	for sx in [-3.4, -1.1, 1.2]:
		_contact(Vector3(sx, 0.012, -1.28), Vector2(2.2, 0.7), 0.22)
	_contact(Vector3(0, 0.012, -D + 0.3), Vector2(W * 2.0, 0.5), 0.2)
	_contact(Vector3(-W + 0.3, 0.012, 0), Vector2(0.5, D * 2.0), 0.2)
	_contact(Vector3(W - 0.3, 0.012, 0), Vector2(0.5, D * 2.0), 0.2)
	_contact(Vector3(4.40, 0.012, -2.1), Vector2(1.9, 0.8), 0.22)

	var trim := Color("#4b676d")
	var inner := Color("#8fa9ae")
	box(world, Vector3(4.40, 1.13, -2.88), Vector3(1.61, 2.26, 0.28), inner)
	for x in [3.62, 5.18]:
		box(world, Vector3(x, 1.13, -2.48), Vector3(0.10, 2.26, 0.61), trim, false)
	for y in [0.15, 0.72, 1.27, 1.82, 2.20]:
		box(world, Vector3(4.40, y, -2.44), Vector3(1.54, 0.055, 0.58), trim, false)
	_shop_sign(Vector3(4.40, 2.37, -2.25), "مياه", 0.90)
	var cooler := OmniLight3D.new()
	cooler.position = Vector3(4.40, 1.95, -2.05)
	cooler.light_color = Color("#eaf4ff")
	cooler.light_energy = 1.25
	cooler.light_specular = 0.0
	cooler.omni_range = 3.6
	cooler.shadow_enabled = false
	world.add_child(cooler)
	for row in 3:
		for col in 5:
			_shop_bottle(goods, Vector3(3.92 + col * 0.24, 0.18 + row * 0.55, -2.29), col % 2 == 0)
	_batch_commit(goods)

	# الكاونتر: بلوكس ملوّنة بدل موديل الـglb — الموديل كان بيطلع كتلة سودة كبيرة بالليل
	box(world, Vector3(3.55, 0.50, 2.7), Vector3(2.6, 1.00, .90), band)
	box(world, Vector3(3.55, 0.09, 2.7), Vector3(2.64, 0.18, 0.94), Color("#3f565d"))
	box(world, Vector3(3.55, 0.66, 2.25), Vector3(2.50, 0.09, 0.03), Color("#7f9a94"), false)
	box(world, Vector3(3.55, 0.34, 2.25), Vector3(2.50, 0.09, 0.03), Color("#7f9a94"), false)
	for px in [-1.15, -0.38, 0.38, 1.15]:
		box(world, Vector3(3.55 + px, 0.50, 2.245), Vector3(0.05, 0.64, 0.02), Color("#496A6E"), false)
	box(world, Vector3(3.55, 1.03, 2.7), Vector3(2.72, 0.08, 1.0), Color("#cfb98e"), false)
	# الكاشير (الماكينة) على طرف الكاونتر مش في نص النظر — كانت بتسد الشاشة كلها
	box(world, Vector3(2.62, 1.14, 2.72), Vector3(0.40, 0.15, 0.28), Color("#5d7078"), false)
	box(world, Vector3(2.62, 1.30, 2.80), Vector3(0.44, 0.26, 0.07), Color("#6c8088"), false)
	box(world, Vector3(2.62, 1.31, 2.755), Vector3(0.35, 0.19, 0.014), Color("#a9cfd2"), false)
	box(world, Vector3(2.62, 1.16, 2.575), Vector3(0.34, 0.09, 0.02), Color("#c9d3cf"), false)
	# لمبة فوق الكاشير: من غيرها الصندوق والرف بيبقوا كتلة سودة بالليل
	box(world, Vector3(3.55, H - 0.055, 2.62), Vector3(1.9, 0.06, 0.2), Color("#6c7373"), false)
	var cdiff := box(world, Vector3(3.55, H - 0.089, 2.62), Vector3(1.8, 0.025, 0.14), Color("#fff3d6"), false, true)
	cdiff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var counter_light := OmniLight3D.new()
	counter_light.position = Vector3(3.55, H - 0.38, 2.55)
	counter_light.light_color = Color("#fff3d6")
	counter_light.light_energy = 1.05
	counter_light.light_specular = 0.02
	counter_light.omni_range = 5.2
	counter_light.shadow_enabled = false
	world.add_child(counter_light)
	_shop_sign(Vector3(3.55, 2.10, 3.88), "الكاشير", 1.22, -1.0)
	# الكاشير: راجل واقف ورا الكاونتر، بيبص للزبون
	var clerk := SurfaceTool.new()
	clerk.begin(Mesh.PRIMITIVE_TRIANGLES)
	_det_cashier(clerk, 3.35, 1.95, 1.0)
	_batch_commit(clerk)
	# سلة الزبالة كانت بتطلع كتلة سودة على الأرض — فتحنا لونها وحطينا حرف بلاستيك فاتح
	box(world, Vector3(-4.40, 0.31, 2.92), Vector3(0.66, 0.62, 0.62), Color("#7b9096"))
	box(world, Vector3(-4.40, 0.645, 2.92), Vector3(0.72, 0.07, 0.70), Color("#a8bcbf"), false)
	box(world, Vector3(-4.40, 0.52, 2.92), Vector3(0.68, 0.06, 0.66), Color("#5d757c"), false)
	_plant(Vector3(-4.82, 0, -2.98), 1.55)

func _shop_sign(pos: Vector3, text: String, width: float, side := 1.0) -> void:
	box(world, pos, Vector3(width, 0.24, 0.055), Color("#3e5e59"), false)
	var label := Label3D.new()
	label.text = text
	label.font = font_b
	label.font_size = 68
	label.pixel_size = 0.0028
	label.width = 0
	label.double_sided = false
	label.rotation.y = 0.0 if side > 0 else PI
	label.position = pos + Vector3(0, 0.007, side * 0.035)
	label.modulate = Color("#faf1dc")
	world.add_child(label)

func _shop_shelf(pos: Vector3, category: String, kind: int, goods: SurfaceTool) -> void:
	var metal := Color("#5d6662")
	var wood := _texmat(_wood_tex(Color("#987552"), 0.55), Color.WHITE, 1.9, 0.96)
	box(world, pos + Vector3(0, 1.02, -0.24), Vector3(1.82, 2.04, 0.15), Color("#7d7668"))
	for x in [-0.89, 0.89]:
		box(world, pos + Vector3(x, 1.04, 0.01), Vector3(0.075, 2.08, 0.61), metal)
	_shop_sign(pos + Vector3(0, 2.19, 0.32), category, 1.82)
	var tones := [Color("#b7583e"), Color("#597e63"), Color("#c19b4d"), Color("#597d91")]
	for row in 4:
		var sy := 0.22 + 0.46 * row
		boxm(world, pos + Vector3(0, sy, 0.015), Vector3(1.72, 0.045, 0.56), wood, false)
		box(world, pos + Vector3(0, sy - 0.008, 0.30), Vector3(1.72, 0.052, 0.03), metal, false)
		for col in 5:
			var product := pos + Vector3(-0.66 + col * 0.33, sy + 0.023, 0.16)
			var tone: Color = tones[(row + col + kind) % tones.size()]
			var pick := (row * 5 + col + kind * 3) % 4
			if kind == 1:
				if pick < 2:
					_shop_jar(goods, product, tone)
				else:
					_shop_can(goods, product, tone)
			elif kind == 2:
				_shop_carton(goods, product, tone, true)
			elif pick < 2:
				_shop_bag(goods, product, tone)
			else:
				_shop_carton(goods, product, tone, false)

# ============ منتجات البقالة ============
# Every product type is one merged mesh sharing one printed atlas, so the whole
# shop floor of goods costs five draw calls.
var _shop_atlas: ImageTexture = null
var UV_CARTON := Rect2(0.0, 0.0, 0.5, 0.4)
var UV_JAR := Rect2(0.5, 0.0, 0.5, 0.4)
var UV_BAG := Rect2(0.0, 0.4, 0.5, 0.4)
var UV_BOTTLE := Rect2(0.5, 0.4, 0.5, 0.4)
var UV_METAL := Rect2(0.0, 0.8, 0.5, 0.2)
var UV_GLASS := Rect2(0.5, 0.8, 0.5, 0.2)

func _shop_atlas_tex() -> ImageTexture:
	if _shop_atlas != null:
		return _shop_atlas
	var img := Image.create(512, 640, false, Image.FORMAT_RGB8)
	img.fill(Color("#c9c3b4"))
	# كرتونة: كرتون كرافت مطبوع
	img.fill_rect(Rect2i(0, 0, 256, 256), Color("#c8a97c"))
	img.fill_rect(Rect2i(0, 0, 256, 12), Color("#a98a5f"))
	img.fill_rect(Rect2i(14, 34, 228, 116), Color("#f2ead6"))
	for i in 5:
		img.fill_rect(Rect2i(26, 48 + i * 19, 190 - i * 26, 7), Color("#6f5539"))
	img.fill_rect(Rect2i(14, 166, 228, 30), Color("#8d4a33"))
	img.fill_rect(Rect2i(14, 206, 110, 18), Color("#6f5539"))
	img.fill_rect(Rect2i(150, 204, 92, 22), Color("#7c8f5a"))
	# برطمان: لافتة كريمي بشريط أحمر
	img.fill_rect(Rect2i(256, 0, 256, 256), Color("#efe7d4"))
	img.fill_rect(Rect2i(268, 26, 232, 40), Color("#9c3f30"))
	img.fill_rect(Rect2i(276, 82, 216, 60), Color("#fbf6ea"))
	for i in 3:
		img.fill_rect(Rect2i(288, 94 + i * 16, 180 - i * 30, 6), Color("#6b5a45"))
	img.fill_rect(Rect2i(268, 156, 232, 8), Color("#b99a6c"))
	img.fill_rect(Rect2i(268, 176, 140, 46), Color("#d9c9a6"))
	# كيس: بلاستيك فاتح ببلوك مطبوع
	img.fill_rect(Rect2i(0, 256, 256, 256), Color("#dfe4e6"))
	img.fill_rect(Rect2i(0, 256, 256, 26), Color("#b9c3c7"))
	img.fill_rect(Rect2i(30, 306, 196, 86), Color("#fbf8f0"))
	for i in 3:
		img.fill_rect(Rect2i(44, 322 + i * 22, 168 - i * 40, 8), Color("#4a5a63"))
	img.fill_rect(Rect2i(30, 410, 196, 22), Color("#8fa4ad"))
	img.fill_rect(Rect2i(0, 486, 256, 26), Color("#b9c3c7"))
	# زجاجة مياه: لافتة بيضا وشريط أزرق
	img.fill_rect(Rect2i(256, 256, 256, 256), Color("#eef4f6"))
	img.fill_rect(Rect2i(256, 256, 256, 40), Color("#3f7fa6"))
	img.fill_rect(Rect2i(272, 316, 224, 70), Color("#ffffff"))
	for i in 3:
		img.fill_rect(Rect2i(286, 330 + i * 18, 196 - i * 34, 7), Color("#5c7a86"))
	img.fill_rect(Rect2i(272, 402, 224, 14), Color("#8fb9cf"))
	img.fill_rect(Rect2i(256, 470, 256, 42), Color("#d5e4ea"))
	# معدن: غطا وألمنيوم
	img.fill_rect(Rect2i(0, 512, 256, 128), Color("#b6bbbf"))
	img.fill_rect(Rect2i(0, 512, 256, 16), Color("#d6dade"))
	img.fill_rect(Rect2i(0, 612, 256, 28), Color("#9aa0a5"))
	# زجاج: لمعة رأسية خفيفة
	img.fill_rect(Rect2i(256, 512, 256, 128), Color("#dfe9e6"))
	img.fill_rect(Rect2i(256, 512, 256, 10), Color("#eef5f2"))
	img.fill_rect(Rect2i(276, 520, 34, 112), Color("#f4fbf9"))
	img.fill_rect(Rect2i(392, 520, 18, 112), Color("#cddbd7"))
	img.fill_rect(Rect2i(256, 616, 256, 24), Color("#c2d0cc"))
	_shop_atlas = ImageTexture.create_from_image(img)
	return _shop_atlas

func _shop_product_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _shop_atlas_tex()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	mat.metallic_specular = 0.32
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _shop_jar(st: SurfaceTool, pos: Vector3, tone: Color) -> void:
	var glass := Color("#ffffff").lerp(tone, 0.18)
	_bt_cyl_uv(st, pos + Vector3(0, 0.002, 0), 0.062, 0.088, glass, UV_GLASS)
	_bt_cyl_uv(st, pos + Vector3(0, 0.090, 0), 0.064, 0.082, Color("#ffffff"), UV_JAR)
	_bt_frustum_uv(st, pos + Vector3(0, 0.172, 0), 0.062, 0.040, 0.024, glass, UV_GLASS)
	_bt_cyl_uv(st, pos + Vector3(0, 0.196, 0), 0.040, 0.014, glass, UV_GLASS)
	_bt_cyl_uv(st, pos + Vector3(0, 0.210, 0), 0.046, 0.030, Color("#ffffff"), UV_METAL)

func _shop_carton(st: SurfaceTool, pos: Vector3, tone: Color, short: bool) -> void:
	var h := 0.28 if not short else 0.19
	var w := 0.19 if not short else 0.17
	var tint := Color("#ffffff").lerp(tone, 0.16)
	_bt_box_uv(st, pos + Vector3(0, h * 0.5, 0), Vector3(w, h, 0.16), tint, UV_CARTON)
	_bt_box_uv(st, pos + Vector3(0, h + 0.004, 0), Vector3(w * 0.95, 0.009, 0.14), Color("#c8a97c"), UV_METAL)

func _shop_bag(st: SurfaceTool, pos: Vector3, tone: Color) -> void:
	var tint := Color("#ffffff").lerp(tone, 0.12)
	_bt_taper_box_uv(st, pos + Vector3(0, 0.002, 0), Vector2(0.21, 0.14), Vector2(0.17, 0.10), 0.30, tint, UV_BAG)
	_bt_box_uv(st, pos + Vector3(0, 0.306, 0), Vector3(0.175, 0.012, 0.105), Color("#c8d0d4"), UV_METAL)

func _shop_can(st: SurfaceTool, pos: Vector3, tone: Color) -> void:
	var tint := Color("#ffffff").lerp(tone, 0.34)
	_bt_cyl_uv(st, pos + Vector3(0, 0.001, 0), 0.086, 0.145, tint, UV_BOTTLE)
	_bt_cyl_uv(st, pos + Vector3(0, 0.146, 0), 0.088, 0.013, Color("#ffffff"), UV_METAL)
	_bt_cyl_uv(st, pos + Vector3(0, -0.008, 0), 0.088, 0.010, Color("#ffffff"), UV_METAL)

func _shop_bottle(st: SurfaceTool, pos: Vector3, green: bool) -> void:
	var tint := Color("#dff0ee") if green else Color("#e8f2f7")
	_bt_cyl_uv(st, pos + Vector3(0, 0.001, 0), 0.060, 0.058, tint, UV_GLASS)
	_bt_cyl_uv(st, pos + Vector3(0, 0.059, 0), 0.062, 0.100, Color("#ffffff"), UV_BOTTLE)
	_bt_frustum_uv(st, pos + Vector3(0, 0.159, 0), 0.062, 0.034, 0.075, tint, UV_GLASS)
	_bt_cyl_uv(st, pos + Vector3(0, 0.234, 0), 0.034, 0.036, tint, UV_GLASS)
	_bt_cyl_uv(st, pos + Vector3(0, 0.270, 0), 0.036, 0.030, Color("#3f7fa6"), UV_METAL)

func _batch_commit(st: SurfaceTool, mat: Material = null) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat if mat != null else _shop_product_mat()
	world.add_child(mi)

func _uv_add(st: SurfaceTool, p: Vector3, n: Vector3, uv: Vector2, color: Color) -> void:
	st.set_normal(n)
	st.set_uv(uv)
	st.set_color(color)
	st.add_vertex(p)

func _bt_box_uv(st: SurfaceTool, center: Vector3, size: Vector3, color: Color, uv: Rect2) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)],
	]
	var a := Vector2(uv.position.x, uv.end.y)
	var b := Vector2(uv.end.x, uv.end.y)
	var c := Vector2(uv.end.x, uv.position.y)
	var d := Vector2(uv.position.x, uv.position.y)
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var ctr := center + n * (absf(n.x) * h.x + absf(n.y) * h.y + absf(n.z) * h.z)
		var eu := u * (absf(u.x) * h.x + absf(u.y) * h.y + absf(u.z) * h.z)
		var ev := v * (absf(v.x) * h.x + absf(v.y) * h.y + absf(v.z) * h.z)
		var p0 := ctr - eu - ev
		var p1 := ctr + eu - ev
		var p2 := ctr + eu + ev
		var p3 := ctr - eu + ev
		_uv_add(st, p0, n, a, color)
		_uv_add(st, p2, n, c, color)
		_uv_add(st, p1, n, b, color)
		_uv_add(st, p0, n, a, color)
		_uv_add(st, p3, n, d, color)
		_uv_add(st, p2, n, c, color)

func _bt_cyl_uv(st: SurfaceTool, base: Vector3, radius: float, height: float, color: Color, uv: Rect2, sides := 8) -> void:
	var top := base + Vector3(0, height, 0)
	var cu := uv.get_center()
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var p0 := base + Vector3(cos(a0) * radius, 0, sin(a0) * radius)
		var p1 := base + Vector3(cos(a1) * radius, 0, sin(a1) * radius)
		var q0 := p0 + Vector3(0, height, 0)
		var q1 := p1 + Vector3(0, height, 0)
		var n := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
		var u0 := uv.position.x + uv.size.x * float(i) / float(sides)
		var u1 := uv.position.x + uv.size.x * float(i + 1) / float(sides)
		var vb := uv.end.y
		var vt := uv.position.y
		_uv_add(st, p0, n, Vector2(u0, vb), color)
		_uv_add(st, q1, n, Vector2(u1, vt), color)
		_uv_add(st, p1, n, Vector2(u1, vb), color)
		_uv_add(st, p0, n, Vector2(u0, vb), color)
		_uv_add(st, q0, n, Vector2(u0, vt), color)
		_uv_add(st, q1, n, Vector2(u1, vt), color)
		for cap in [[base, Vector3.DOWN, p1, p0], [top, Vector3.UP, q0, q1]]:
			_uv_add(st, cap[2], cap[1], cu, color)
			_uv_add(st, cap[3], cap[1], cu, color)
			_uv_add(st, cap[0], cap[1], cu, color)

func _bt_frustum_uv(st: SurfaceTool, base: Vector3, r_bottom: float, r_top: float, height: float, color: Color, uv: Rect2, sides := 8) -> void:
	var cu := uv.get_center()
	var top := base + Vector3(0, height, 0)
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var p0 := base + Vector3(cos(a0) * r_bottom, 0, sin(a0) * r_bottom)
		var p1 := base + Vector3(cos(a1) * r_bottom, 0, sin(a1) * r_bottom)
		var q0 := top + Vector3(cos(a0) * r_top, 0, sin(a0) * r_top)
		var q1 := top + Vector3(cos(a1) * r_top, 0, sin(a1) * r_top)
		var mid := (a0 + a1) * 0.5
		var n := Vector3(cos(mid) * height, r_bottom - r_top, sin(mid) * height).normalized()
		var u0 := uv.position.x + uv.size.x * float(i) / float(sides)
		var u1 := uv.position.x + uv.size.x * float(i + 1) / float(sides)
		var vb := uv.end.y
		var vt := uv.position.y
		_uv_add(st, p0, n, Vector2(u0, vb), color)
		_uv_add(st, q1, n, Vector2(u1, vt), color)
		_uv_add(st, p1, n, Vector2(u1, vb), color)
		_uv_add(st, p0, n, Vector2(u0, vb), color)
		_uv_add(st, q0, n, Vector2(u0, vt), color)
		_uv_add(st, q1, n, Vector2(u1, vt), color)
		for cap in [[top, Vector3.UP, q0, q1]]:
			_uv_add(st, cap[2], cap[1], cu, color)
			_uv_add(st, cap[3], cap[1], cu, color)
			_uv_add(st, cap[0], cap[1], cu, color)

func _bt_taper_box_uv(st: SurfaceTool, base: Vector3, size_bottom: Vector2, size_top: Vector2, height: float, color: Color, uv: Rect2) -> void:
	var hb := size_bottom * 0.5
	var ht := size_top * 0.5
	var bot := [Vector3(-hb.x, 0, -hb.y), Vector3(hb.x, 0, -hb.y), Vector3(hb.x, 0, hb.y), Vector3(-hb.x, 0, hb.y)]
	var tp := [Vector3(-ht.x, height, -ht.y), Vector3(ht.x, height, -ht.y), Vector3(ht.x, height, ht.y), Vector3(-ht.x, height, ht.y)]
	var u0 := uv.position.x
	var u1 := uv.end.x
	var v0 := uv.position.y
	var v1 := uv.end.y
	for i in 4:
		var j := (i + 1) % 4
		var p0: Vector3 = base + bot[i]
		var p1: Vector3 = base + bot[j]
		var q0: Vector3 = base + tp[i]
		var q1: Vector3 = base + tp[j]
		var n := (p1 - p0).cross(q0 - p0).normalized()
		_uv_add(st, p0, n, Vector2(u0, v1), color)
		_uv_add(st, q1, n, Vector2(u1, v0), color)
		_uv_add(st, p1, n, Vector2(u1, v1), color)
		_uv_add(st, p0, n, Vector2(u0, v1), color)
		_uv_add(st, q0, n, Vector2(u0, v0), color)
		_uv_add(st, q1, n, Vector2(u1, v0), color)
	var cu := uv.get_center()
	for cap in [[0.0, Vector3.DOWN, hb], [height, Vector3.UP, ht]]:
		var y: float = cap[0]
		var n: Vector3 = cap[1]
		var s: Vector2 = cap[2]
		var q0 := base + Vector3(-s.x, y, -s.y)
		var q1 := base + Vector3(s.x, y, -s.y)
		var q2 := base + Vector3(s.x, y, s.y)
		var q3 := base + Vector3(-s.x, y, s.y)
		for p in [q0, q1, q2, q0, q2, q3]:
			_uv_add(st, p, n, cu, color)

# ============ اللاعب ============
# كاميرا التالت-بيرسون: ورا اللاعب بشوية وبصّالة على ضهره
# كاميرا المنظور التالت: أقرب وأضيق — البيت والتفاصيل تبان (كانت ١٫٦٨ / ٤٫٠٥ / fov ٦٨)
# منظور الشخص الأول: الكاميرا عين اللاعب على ١٫٧م، مفيش مجسم لاعب قدامها.
const FIRST_PERSON := true
const FP_EYE := 1.70
const TP_CAM_Y := 1.70
const TP_CAM_Z := 0.0

var body_root: Node3D
var body_arm_l: Node3D
var body_arm_r: Node3D
var body_leg_l: Node3D
var body_leg_r: Node3D
var walk_phase := 0.0

func _pm_mesh(mesh: PrimitiveMesh, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.86
	m.metallic = 0.0
	m.metallic_specular = 0.12
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi

func _pm_capsule(r: float, h: float, col: Color) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 16
	c.rings = 6
	return _pm_mesh(c, col)

func _pm_sphere(r: float, col: Color) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 10
	return _pm_mesh(s, col)

# جسم اللاعب: هودي كحلي، جينز، جزمة بيضا، شعر أسود — **من غير أي ملامح للوش**
const PLAYER_GLB := "res://assets/models/player.glb"
var player_model: Node3D = null
var player_anim: AnimationPlayer = null
var _anim_cur := ""

func _build_player_body() -> void:
	var ps: PackedScene = load(PLAYER_GLB)
	if ps == null:
		push_warning("player.glb مش موجود — اللاعب هيفضل من غير موديل")
		return
	player_model = ps.instantiate()
	player_model.name = "PlayerModel"
	player_model.position = Vector3(0, -0.86, 0)   # الأصل عند قاعدة الجسم
	player_model.rotation.y = PI                   # ضهره للكاميرا
	player.add_child(player_model)
	_fix_player_materials(player_model)
	for mi in player_model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# أول-بيرسون: الكاميرا هي عين اللاعب، فمجسمه ما يبانش قدامها
	if FIRST_PERSON:
		player_model.visible = false
	for ap in player_model.find_children("*", "AnimationPlayer", true, false):
		player_anim = ap as AnimationPlayer
		break
	if player_anim != null:
		player_anim.playback_default_blend_time = 0.18
		# كل أنيميشن في ملف اللاعب loop_mode = none، فالمشي كان بيتشغّل مرة واحدة
		# ويقف على آخر فريم والجسم يفضل يزحلق — ده اللي كان باين كأن المشي «معلّق».
		# بنلفّ الحركات المتكررة هنا بدل ما نعدّل الملف نفسه.
		for nm in player_anim.get_animation_list():
			var an: Animation = player_anim.get_animation(nm)
			if an == null:
				continue
			if nm.begins_with("Walk") or nm.begins_with("Run") or nm.begins_with("Idle"):
				an.loop_mode = Animation.LOOP_LINEAR
		_play_anim("Idle")

# ملف اللاعب ألوانه الأصلية مضروبة في تكستشر فاتح، لكن قيم baseColor شبه سودا
# (كحلي 0.01) فالجسم كله كان بيطلع سيلويت. بنفرض ألوان مقروءة هنا.
const PLAYER_COLORS := {
	"Skin": Color(0.66, 0.45, 0.31),
	"Navy": Color(0.15, 0.18, 0.29),
	"Denim": Color(0.25, 0.31, 0.45),
	"Sneaker": Color(0.90, 0.90, 0.92),
	"Bag": Color(0.22, 0.16, 0.13),
	"Glyph": Color(0.92, 0.93, 0.98),
}

func _fix_player_materials(root_node: Node3D) -> void:
	for mi in root_node.find_children("*", "MeshInstance3D", true, false):
		var mm := (mi as MeshInstance3D)
		if mm.mesh == null:
			continue
		for si in mm.mesh.get_surface_count():
			var mat: Material = mm.mesh.surface_get_material(si)
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				var nm := sm.resource_name
				if PLAYER_COLORS.has(nm):
					var dup: StandardMaterial3D = sm.duplicate()
					dup.albedo_color = PLAYER_COLORS[nm]
					dup.metallic = 0.0
					dup.roughness = 0.72
					dup.metallic_specular = 0.35
					mm.set_surface_override_material(si, dup)

func _play_anim(nm: String) -> void:
	if player_anim == null or _anim_cur == nm:
		return
	if not player_anim.has_animation(nm):
		return
	_anim_cur = nm
	player_anim.play(nm, 0.18)

func _animate_body(delta: float, walking: bool, speed_scale: float) -> void:
	if player_model == null:
		return
	player_model.visible = not driving
	if driving:
		return
	if walking:
		_play_anim("Walk")
		if player_anim != null:
			player_anim.speed_scale = clampf(speed_scale, 0.7, 1.5)
	else:
		_play_anim("Idle")
		if player_anim != null:
			player_anim.speed_scale = 1.0

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0.5, 0.86, 2.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	cs.shape = cap
	player.add_child(cs)
	cam = Camera3D.new()
	cam.position = Vector3(0, TP_CAM_Y, TP_CAM_Z)
	cam.fov = 56.0
	cam.near = 0.05
	player.add_child(cam)
	add_child(player)
	player.rotation.y = yaw
	_build_player_body()
	# الظل عند رجل اللاعب مش عند أصله: أصل اللاعب على 0.86 فوق الأرض
	_add_blob(player, 0.42, -0.84)   # ظل مرسوم بدل الظل الحقيقي

const DOOR_IDS := ["door", "home_door", "shop_door", "cafe_door", "garage_door", "mosque_door", "civil_door", "office_exit", "shop_exit", "cafe_exit", "garage_exit", "mosque_exit", "civil_exit", "tech_door"]
var _door_cool := 0.0
var home_door_mi: MeshInstance3D = null
# المشاهد المبنية بتتحفظ هنا: الخروج والدخول بيبقى تبديل ظهور، مش بناء من الصفر
var _worlds := {}
var _home_door_ref: MeshInstance3D = null
var _door_tw: Tween = null
const HOME_DOOR_OPEN := 0.9

# الأبواب بتفتح باللمس: أول ما تدخل في الباب بجسمك بيفتح على طول، من غير زرار
func _auto_doors(delta: float) -> void:
	_door_cool = maxf(0.0, _door_cool - delta)
	if _door_cool > 0.0 or driving or controls_locked:
		return
	if police_open or mug_open or store_panel != null and store_panel.visible:
		return
	if near_target.is_empty():
		return
	if not DOOR_IDS.has(String(near_target["id"])):
		return
	_door_cool = 1.5
	_interact()

func _physics_process(delta: float) -> void:
	_police_update(delta)
	_mug_update(delta)
	_world_safety(delta)
	_camera_safety()
	if map_view:
		player.position = Vector3(0.0, 6.4, 0.4)
	# الوقت
	clock_min += delta * minutes_per_second
	if clock_min >= 24.0 * 60.0:
		clock_min -= 24.0 * 60.0
		day += 1
		spent_today = 0
		_id_daily_warning()
		_check_interview_no_show()
		_sub_daily_tick()
		_contract_new_day()
		_rent_check()
		_court_reminder()
		_award_check()
		if int(stats.get("installment_left", 0)) > 0:
			var inst := int(stats["installment"])
			stats["money"] = maxi(0, int(stats["money"]) - inst)
			stats["installment_left"] = int(stats["installment_left"]) - 1
			_show_toast("قسط العربية اتخصم: " + ar_money(inst) + " جنيه. فاضل " + ar_num(str(int(stats["installment_left"]))) + " قسط.", 4.5)
			_save()
	_apply_time_of_day()
	stats["energy"] = max(0.0, float(stats["energy"]) - delta * 0.12)

	if driving:
		_drive_update(delta)
	if driving:
		pass
	elif not controls_locked:
		var dir := Vector3(move_input.x, 0, move_input.y)
		# 1.3 م/ث تقريبا 4.7 كم/س — مشي مش جري
		var speed := 1.30
		if dir.length() > 1.0:
			dir = dir.normalized()
		var world_dir := player.transform.basis * dir
		if sitting and dir.length() > 0.1:
			sitting = false
			cam.position = Vector3(0, TP_CAM_Y, TP_CAM_Z)
		# تسريع وتباطؤ ناعم بدل ما السرعة تتقطع فجأة — ده اللي بيخلي المشي «معلق»
		var target := world_dir * (speed if dir.length() > 0.15 else 0.0)
		var k := clampf(delta * 14.0, 0.0, 1.0)
		_move_vel = _move_vel.lerp(target, k)
		if _move_vel.length() < 0.05:
			_move_vel = Vector3.ZERO
		player.velocity.x = _move_vel.x
		player.velocity.z = _move_vel.z
	else:
		player.velocity.x = 0
		player.velocity.z = 0
	var walking: bool = (not driving) and (not controls_locked) and _move_vel.length() > 0.25
	if sfx:
		sfx.tick(delta, walking)
		sfx.tick_ambient(delta, location == "street" and not driving)
		sfx.set_engine(driving)
	# سرعة دورة المشي مربوطة بالسرعة الفعلية عشان الرجل ما تزحلقش على الأرض
	var anim_rate: float = clampf(_move_vel.length() / 3.2, 0.55, 1.45)
	_animate_body(delta, walking, anim_rate)
	if not driving:
		if not player.is_on_floor():
			player.velocity.y -= 14.0 * delta
		else:
			player.velocity.y = -0.1
		var pre := player.global_position
		player.move_and_slide()
		# step-up: CharacterBody3D في Godot 4 مش بيطلع درجة لوحده، فأي سلم في المدينة
		# كان بيوقف اللاعب. الشرط: اتحرك أقل بكتير من المطلوب = محبوس. بنرفعه بمقدار
		# الدرجة، نحرّكه أفقي، ننزّله يلزق في الأرض، ولو كسب ارتفاع حقيقي نكمّل —
		# غير كده نرجّعه مكانه بالظبط، عشان ما يبقاش فيه نطة عند أي حيطة.
		var wanted: float = _move_vel.length() * delta
		var moved: float = Vector2(player.global_position.x - pre.x, player.global_position.z - pre.z).length()
		if player.is_on_floor() and wanted > 0.004 and moved < wanted * 0.25:
			var base := player.global_position
			player.global_position = base + Vector3(0.0, STEP_UP_H, 0.0)
			player.velocity.y = 0.0
			player.move_and_slide()
			player.move_and_collide(Vector3(0.0, -(STEP_UP_H + 0.08), 0.0))
			var gain := player.global_position.y - base.y
			var adv := Vector2(player.global_position.x - base.x, player.global_position.z - base.z).length()
			if not (gain > 0.06 and adv > 0.02):
				player.global_position = base
				player.velocity = Vector3.ZERO
		# لف ناعم بدل القفزة الفورية — القفزة كانت بتخلي الحركة تبان مقطوعة
		player.rotation.y = lerp_angle(player.rotation.y, yaw, clampf(delta * 16.0, 0.0, 1.0))
		cam.rotation.x = pitch if FIRST_PERSON else (pitch - 0.07)
	if map_view:
		cam.global_position = Vector3(0.0, 8.8, 0.25)
		cam.global_rotation = Vector3(-PI / 2.0, 0.0, 0.0)

	_find_target()
	_auto_doors(delta)
	_contract_tick()
	_update_hud()

func _fps_tapped(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		fps_panel.visible = not fps_panel.visible

# لوج أداء: سطر كل ثانية في user://perf.log — عشان لو اللعبة بتهته على التليفون يبقى عندنا أرقام
func _perf_tick(delta: float) -> void:
	perf_acc += delta
	perf_frames += 1
	_apply_fps_visible()
	if perf_acc < 1.0:
		return
	perf_ms = perf_acc / float(max(1, perf_frames)) * 1000.0
	perf_dc = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	perf_prim = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	perf_worst_ms = maxf(perf_worst_ms, perf_ms)
	if fps_label:
		# بنعرض مقاس النافذة والفيوبورت على الشاشة نفسها: أي سكرين شوت من تليفون
		# بيبقى فيه الأرقام دي، فبنعرف نظبط الإرساء على المقاس الحقيقي بدل التخمين.
		var wsz := DisplayServer.window_get_size()
		var vsz := get_viewport().get_visible_rect().size
		fps_label.text = "v%s · %d fps · %d dc · w%dx%d · v%dx%d" % [
			APP_VER, Engine.get_frames_per_second(), perf_dc, wsz.x, wsz.y, int(vsz.x), int(vsz.y)]
	if perf_big_lbl:
		perf_big_lbl.text = "%d fps\n%d k prims" % [Engine.get_frames_per_second(), int(perf_prim / 1000)]
	if perf_file == null:
		perf_file = FileAccess.open("user://perf.log", FileAccess.WRITE)
	if perf_file:
		perf_file.store_line("%s fps=%d avg_ms=%.1f draws=%d prims=%d loc=%s" % [
			Time.get_time_string_from_system(), Engine.get_frames_per_second(), perf_ms, perf_dc, perf_prim, location])
		perf_file.flush()
	perf_acc = 0.0
	perf_frames = 0

func _process(delta: float) -> void:
	# حارس الطبقة الداكنة: لو الشاشة سايبة ألفا وأحنا مش في انتقال، نشيلها
	if fade_rect != null and fade_rect.color.a > 0.02 and not controls_locked:
		fade_stuck_t += delta
		if fade_stuck_t > 1.2:
			_fade_clear("stuck")
	else:
		fade_stuck_t = 0.0
	_perf_tick(delta)
	_obj_tick(delta)
	_npc_idle(delta)
	_bus_tick(delta)
	if autopilot:
		_run_autopilot(delta)
	else:
		# كيبورد للاختبار على الكمبيوتر
		var kx := 0.0
		var ky := 0.0
		if Input.is_key_pressed(KEY_W): ky -= 1.0
		if Input.is_key_pressed(KEY_S): ky += 1.0
		if Input.is_key_pressed(KEY_A): kx -= 1.0
		if Input.is_key_pressed(KEY_D): kx += 1.0
		if kx != 0.0 or ky != 0.0:
			move_input = Vector2(kx, ky)
		elif joy_touch == -1:
			move_input = Vector2.ZERO
		if Input.is_key_pressed(KEY_LEFT): yaw += delta * 1.6
		if Input.is_key_pressed(KEY_RIGHT): yaw -= delta * 1.6
		if Input.is_key_pressed(KEY_UP): pitch = clamp(pitch + delta * 1.0, -1.2, 1.0)
		if Input.is_key_pressed(KEY_DOWN): pitch = clamp(pitch - delta * 1.0, -1.2, 1.0)
		if Input.is_key_pressed(KEY_E):
			_interact()
	if autopilot:
		yaw = lerp_angle(yaw, ap_yaw_target, delta * 3.0)
		pitch = lerp(pitch, ap_pitch_target, delta * 3.0)

# ============ إدخال اللمس والماوس ============
func _unhandled_input(event: InputEvent) -> void:
	if controls_locked:
		return
	if event is InputEventScreenTouch:
		if event.pressed and look_touch == -1 and event.position.x > get_viewport().get_visible_rect().size.x * 0.42:
			look_touch = event.index
			look_last = event.position
		elif not event.pressed and event.index == look_touch:
			look_touch = -1
	elif event is InputEventScreenDrag:
		if event.index == look_touch:
			var d: Vector2 = event.position - look_last
			look_last = event.position
			yaw -= d.x * 0.006
			pitch = clamp(pitch - d.y * 0.005, -1.1, 0.9)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.004
		pitch = clamp(pitch - event.relative.y * 0.004, -1.1, 0.9)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_J:
		_open_salary()

func _on_joy_input(event: InputEvent) -> void:
	if controls_locked:
		return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		var pressed: bool = event.pressed
		if pressed:
			joy_touch = 1
			joy_origin = event.position
			_set_knob(Vector2.ZERO)
		else:
			joy_touch = -1
			move_input = Vector2.ZERO
			_set_knob(Vector2.ZERO)
	elif (event is InputEventScreenDrag or event is InputEventMouseMotion) and joy_touch == 1:
		var v: Vector2 = event.position - joy_origin
		var maxr := 95.0
		if v.length() > maxr:
			v = v.normalized() * maxr
		move_input = v / maxr
		_set_knob(v)

func _set_knob(v: Vector2) -> void:
	if joy_knob:
		joy_knob.position = joy_base.position + joy_base.size * 0.5 + v - joy_knob.size * 0.5

# ============ HUD ============
func _panel_style(bg: Color, radius := 16, border := Color(1, 1, 1, 0.08)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	return sb

# كارت احترافي: تدرج رأسي + حدود فاتحة + ظل خارجي + زوايا مدوّرة كبيرة
func _grad_card(parent: Control, pos: Vector2, sz: Vector2, radius: int, top_c: Color, bot_c: Color, border_c: Color, shadow := 12) -> Panel:
	var p := Panel.new()
	var sb := _panel_style(top_c, radius, border_c)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = shadow
	sb.shadow_offset = Vector2(0, 5)
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.position = pos
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var g := TextureRect.new()
	g.texture = _rounded_grad_tex(int(sz.x) - 4, int(sz.y) - 4, maxi(2, radius - 2), top_c, bot_c)
	g.position = Vector2(2, 2)
	g.size = Vector2(sz.x - 4, sz.y - 4)
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(g)
	return p

# تدرج رأسي جوه زوايا مدوّرة (عشان التيكستشر ميلف مش بيتقص)
func _rounded_grad_tex(w: int, h: int, radius: int, top_c: Color, bot_c: Color) -> ImageTexture:
	w = maxi(w, 4)
	h = maxi(h, 4)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r := float(mini(radius, mini(w, h) / 2))
	for y in h:
		var t := float(y) / float(h - 1)
		var row_c := top_c.lerp(bot_c, t)
		for x in w:
			var dx := 0.0
			var dy := 0.0
			if float(x) < r:
				dx = r - float(x) - 0.5
			elif float(x) > float(w - 1) - r:
				dx = float(x) - (float(w - 1) - r) - 0.5
			if float(y) < r:
				dy = r - float(y) - 0.5
			elif float(y) > float(h - 1) - r:
				dy = float(y) - (float(h - 1) - r) - 0.5
			var a := 1.0
			if dx > 0.0 and dy > 0.0 and dx * dx + dy * dy > r * r:
				a = 0.0
			img.set_pixel(x, y, Color(row_c.r, row_c.g, row_c.b, a))
	return ImageTexture.create_from_image(img)

# شريحة أيقونة ملوّنة (زي أيقونات صفوف المهمة)
func _icon_chip(parent: Control, pos: Vector2, sz: float, kind: String, tint: Color, bg: Color) -> Control:
	var chip := Panel.new()
	chip.add_theme_stylebox_override("panel", _panel_style(bg, int(sz * 0.32), Color(tint.r, tint.g, tint.b, 0.55)))
	chip.position = pos
	chip.size = Vector2(sz, sz)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(chip)
	var ic := Control.new()
	ic.set_script(load("res://scripts/hud_icon.gd"))
	ic.position = Vector2(sz * 0.20, sz * 0.20)
	ic.size = Vector2(sz * 0.60, sz * 0.60)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(ic)
	ic.setup(kind, tint)
	return chip

func _label(parent: Control, txt: String, f: Font, size: int, col: Color, pos: Vector2, sz: Vector2, rtl := true, align := HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var l := Label.new()
	l.text = txt
	if f:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if rtl:
		l.text_direction = Control.TEXT_DIRECTION_RTL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

# الكاميرا ما تدخلش جوه أي مجسم: لو مكانها جوه حاجة، نرفعها لحد ما تبقى بره
var _cam_probe: SphereShape3D
func _camera_safety() -> void:
	if FIRST_PERSON:
		return
	if cam == null or player == null or map_view or driving:
		return
	var want_y := TP_CAM_Y
	if sitting:
		want_y = 1.05
	var want_z := TP_CAM_Z
	# لو في حيطة ورا اللاعب، الكاميرا تتقرّب منه بدل ما تدخل في الطوب
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.from = player.global_position + Vector3(0, want_y, 0)
	ray.to = player.global_position + player.transform.basis * Vector3(0, want_y, want_z)
	ray.exclude = [player.get_rid()]
	var hit := space.intersect_ray(ray)
	if not hit.is_empty():
		var d: float = (hit["position"] - player.global_position).length()
		want_z = clampf(d - 0.30, 0.55, TP_CAM_Z)
	var target := Vector3(0, want_y, want_z)
	cam.position = cam.position.lerp(target, clampf(get_physics_process_delta_time() * 9.0, 0.0, 1.0))

var lbl_mission_title: Label = null
var mission_expanded := false

func _on_mission_tap(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		mission_expanded = not mission_expanded
		_apply_mission_layout()
	elif event is InputEventScreenTouch and event.pressed:
		mission_expanded = not mission_expanded
		_apply_mission_layout()

func _apply_mission_layout() -> void:
	if mission_panel == null:
		return
	if mission_expanded:
		mission_panel.offset_top = 116
		mission_panel.offset_bottom = 268
		lbl_mission.position = Vector2(10, 26)
		lbl_mission.size = Vector2(314, 130)
		lbl_mission.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		lbl_mission.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_mission.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	else:
		mission_panel.offset_top = 116
		mission_panel.offset_bottom = 148
		lbl_mission.position = Vector2(70, 5)
		lbl_mission.size = Vector2(254, 18)
		lbl_mission.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl_mission.autowrap_mode = TextServer.AUTOWRAP_OFF
		lbl_mission.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	# كارت اللاعب (فوق شمال) — زجاجي، ظل ناعم، زوايا مدوّرة
	var card := Panel.new()
	var cs := _panel_style(Color(0.106, 0.165, 0.29, 0.94), 18, Color(1, 0.79, 0.25, 0.35))
	cs.shadow_color = Color(0, 0, 0, 0.35)
	cs.shadow_size = 14
	cs.shadow_offset = Vector2(0, 4)
	card.add_theme_stylebox_override("panel", cs)
	card.anchor_left = 0.0
	card.anchor_right = 0.0
	card.anchor_top = 0.0
	card.anchor_bottom = 0.0
	card.offset_left = 24
	card.offset_right = 324
	card.offset_top = 24
	card.offset_bottom = 224
	card.clip_contents = true
	card.layout_direction = Control.LAYOUT_DIRECTION_LTR
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)

	# بورتريه اللاعب — دايرة بحواف نيون
	var ring := Panel.new()
	var rgs := _panel_style(Color(0, 0, 0, 0), 30, Color("#49d6ff"))
	rgs.border_width_left = 2
	rgs.border_width_top = 2
	rgs.border_width_right = 2
	rgs.border_width_bottom = 2
	rgs.shadow_color = Color(0.29, 0.84, 1.0, 0.40)
	rgs.shadow_size = 8
	ring.add_theme_stylebox_override("panel", rgs)
	ring.position = Vector2(230, 8)
	ring.size = Vector2(62, 62)
	ring.clip_contents = true
	ring.layout_direction = Control.LAYOUT_DIRECTION_LTR
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(ring)
	var av := TextureRect.new()
	av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	av.texture = load("res://assets/ui/player_portrait.png")
	av.position = Vector2(4, 4)
	av.size = Vector2(54, 54)
	av.clip_contents = true
	av.layout_direction = Control.LAYOUT_DIRECTION_LTR
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_child(av)

	lbl_name = _label(card, "عمر هاني", font_b, 20, Color("#f6f0e4"), Vector2(12, 12), Vector2(150, 26))
	lbl_level = _label(card, "المستوى ١", font_m, 13, Color("#9fb4d8"), Vector2(12, 38), Vector2(218, 18))
	# شارة المستوى
	var lvpill := Panel.new()
	lvpill.add_theme_stylebox_override("panel", _panel_style(Color("#2f6fe4"), 10, Color(1, 1, 1, 0.35)))
	lvpill.position = Vector2(166, 13)
	lvpill.size = Vector2(56, 24)
	lvpill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(lvpill)
	_label(lvpill, "Lv.١", font_b, 13, Color("#ffffff"), Vector2(0, 0), Vector2(56, 24), true, HORIZONTAL_ALIGNMENT_CENTER)

	var rows := [
		["health", "الصحة", Color("#e26060"), Color("#f0938c")],
		["energy", "الطاقة", Color("#e8ac5c"), Color("#f5d29a")],
		["mood", "المزاج", Color("#65b7b2"), Color("#a5e0dc")],
	]
	var y := 66.0
	for r in rows:
		var ic := Control.new()
		ic.set_script(load("res://scripts/hud_icon.gd"))
		ic.position = Vector2(264, y - 6)
		ic.size = Vector2(20, 20)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(ic)
		ic.setup(String(r[0]), r[2])
		_label(card, String(r[1]), font_r, 14, Color("#d8d2c6"), Vector2(196, y - 7), Vector2(64, 20))
		var bar := Control.new()
		bar.set_script(load("res://scripts/hud_bar.gd"))
		bar.position = Vector2(38, y)
		bar.size = Vector2(150, 9)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(bar)
		bar.setup(r[2], r[3])
		bar.set_ratio(stats[r[0]] / 100.0)
		bars[r[0]] = bar
		y += 30.0

	# خط فاصل + الفلوس جوه الكارت
	var divider := ColorRect.new()
	divider.color = Color(1, 1, 1, 0.10)
	divider.position = Vector2(14, 150)
	divider.size = Vector2(272, 1)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(divider)
	var coin := Control.new()
	coin.set_script(load("res://scripts/hud_icon.gd"))
	coin.position = Vector2(262, 164)
	coin.size = Vector2(22, 22)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(coin)
	coin.setup("money", Color("#f0c674"))
	lbl_money = _label(card, "", font_b, 25, Color("#bfe6bd"), Vector2(12, 154), Vector2(244, 40))
	lbl_money.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	# شريط المطلوب — بيبان بس لما يكون مطلوب
	var wpanel := Panel.new()
	wpanel.add_theme_stylebox_override("panel", _panel_style(Color(0.45, 0.10, 0.10, 0.72), 16, Color(1, 0.75, 0.75, 0.28)))
	wpanel.anchor_left = 0.0
	wpanel.anchor_right = 0.0
	wpanel.anchor_top = 0.0
	wpanel.anchor_bottom = 0.0
	wpanel.offset_left = 24
	wpanel.offset_right = 324
	wpanel.offset_top = 232
	wpanel.offset_bottom = 268
	wpanel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	wpanel.clip_contents = true
	wpanel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wpanel.visible = false
	root.add_child(wpanel)
	lbl_wanted = _label(wpanel, "", font_b, 18, Color("#ffe1c4"), Vector2(12, 5), Vector2(276, 26))
	lbl_wanted.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# هدفك — عربية، وكل جنيه بيفرّق
	var gpanel := Panel.new()
	gpanel.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.13, 0.16, 0.80), 16, Color(1, 0.85, 0.55, 0.22)))
	gpanel.anchor_left = 0.0
	gpanel.anchor_right = 0.0
	gpanel.anchor_top = 0.0
	gpanel.anchor_bottom = 0.0
	gpanel.offset_left = 24
	gpanel.offset_right = 262
	gpanel.offset_top = 280
	gpanel.offset_bottom = 350
	gpanel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gpanel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.add_child(gpanel)
	goal_panel = gpanel
	goal_title = _label(gpanel, "", font_b, 15, Color("#f5d08a"), Vector2(10, 4), Vector2(218, 22))
	goal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	goal_bar = Control.new()
	goal_bar.set_script(load("res://scripts/hud_bar.gd"))
	goal_bar.position = Vector2(12, 28)
	goal_bar.size = Vector2(214, 8)
	goal_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gpanel.add_child(goal_bar)
	goal_bar.setup(Color("#f0c674"), Color("#8ad6a8"))
	goal_bar.set_ratio(0.0)
	goal_sub = _label(gpanel, "", font_r, 11, Color("#cfd6cf"), Vector2(10, 40), Vector2(218, 26))

	# بطاقتك القومية — التاريخ والصلاحية
	var ipanel := Panel.new()
	ipanel.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.11, 0.15, 0.78), 14, Color(0.7, 0.85, 1.0, 0.20)))
	ipanel.anchor_left = 0.0
	ipanel.anchor_right = 0.0
	ipanel.anchor_top = 0.0
	ipanel.anchor_bottom = 0.0
	ipanel.offset_left = 24
	ipanel.offset_right = 324
	ipanel.offset_top = 378
	ipanel.offset_bottom = 412
	ipanel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ipanel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.add_child(ipanel)
	id_panel = ipanel
	lbl_id = _label(ipanel, "", font_r, 14, Color("#d8e6f0"), Vector2(10, 6), Vector2(280, 24))
	lbl_id.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	goal_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# الساعة (فوق يمين)
	var clock_panel := Panel.new()
	clock_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.11, 0.15, 0.78), 16))
	clock_panel.anchor_left = 1.0
	clock_panel.anchor_right = 1.0
	clock_panel.offset_left = -318
	clock_panel.offset_right = -24
	clock_panel.offset_top = 24
	clock_panel.offset_bottom = 104
	clock_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(clock_panel)
	lbl_clock = _label(clock_panel, "", font_b, 30, Color("#f6f0e4"), Vector2(12, 8), Vector2(270, 44))
	lbl_date = _label(clock_panel, "", font_r, 16, Color("#c9c4ba"), Vector2(12, 50), Vector2(270, 26))


	# أزرار دواير على اليمين (ستايل الإعلان)
	var acts := [
		["health", Color("#e26060")],
		["energy", Color("#e8ac5c")],
		["mood", Color("#4f8fe8")],
		["money", Color("#4fc47a")],
		["star", Color("#b06fe0")],
		["quest", Color("#ffc940")],
	]
	var n_act := acts.size()
	# عمود أيقونات في VBoxContainer مثبت على (1,1) بهامش ٢٤px وبينمو لفوق
	var act_col := VBoxContainer.new()
	act_col.anchor_left = 1.0
	act_col.anchor_right = 1.0
	act_col.anchor_top = 1.0
	act_col.anchor_bottom = 1.0
	act_col.offset_left = -58
	act_col.offset_right = -24
	act_col.offset_top = -24
	act_col.offset_bottom = -24
	act_col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	act_col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	act_col.alignment = BoxContainer.ALIGNMENT_END
	act_col.add_theme_constant_override("separation", 6)
	act_col.layout_direction = Control.LAYOUT_DIRECTION_LTR
	act_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(act_col)
	for a in acts:
		var b := Panel.new()
		var bs := _panel_style(Color(0.106, 0.165, 0.29, 0.92), 17, Color(1, 1, 1, 0.22))
		bs.shadow_color = Color(0, 0, 0, 0.30)
		bs.shadow_size = 8
		b.add_theme_stylebox_override("panel", bs)
		b.custom_minimum_size = Vector2(34, 34)
		b.layout_direction = Control.LAYOUT_DIRECTION_LTR
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		act_col.add_child(b)
		var ic2 := Control.new()
		ic2.set_script(load("res://scripts/hud_icon.gd"))
		ic2.position = Vector2(7, 7)
		ic2.size = Vector2(20, 20)
		ic2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic2)
		ic2.setup(String(a[0]), a[1])

	# شريط الرحلة (تحت، وسط)
	journey_panel = Panel.new()
	journey_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.106, 0.165, 0.29, 0.90), 14, Color(1, 0.79, 0.25, 0.28)))
	journey_panel.anchor_left = 0.5
	journey_panel.anchor_right = 0.5
	journey_panel.anchor_top = 1.0
	journey_panel.anchor_bottom = 1.0
	journey_panel.offset_left = -300
	journey_panel.offset_right = 300
	journey_panel.offset_top = -78
	journey_panel.offset_bottom = -24
	journey_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	journey_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(journey_panel)
	_label(journey_panel, "رحلتك — أول خطواتك", font_b, 14, Color("#ffc940"), Vector2(8, 2), Vector2(584, 20), true, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_journey = _label(journey_panel, "١ اختار تخصصك  ›  ٢ بطاقتك  ›  ٣ اكتب CV  ›  ٤ قدم  ›  ٥ مقابلة  ›  ٦ وظيفتك", font_r, 13, Color("#dbe4f2"), Vector2(8, 24), Vector2(584, 24), true, HORIZONTAL_ALIGNMENT_CENTER)

	# بانل المهمة الحالية (يمين)
	mission_panel = Panel.new()
	mission_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.106, 0.165, 0.29, 0.58), 14, Color(1, 0.79, 0.25, 0.22)))
	mission_panel.anchor_left = 1.0
	mission_panel.anchor_right = 1.0
	mission_panel.offset_left = -336
	mission_panel.offset_right = -24
	mission_panel.offset_top = 116
	mission_panel.offset_bottom = 148
	mission_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	# سطر واحد صغير فوق — بيتمدد لما اللاعب يدوس عليه. في منظور أول
	# البانل الكبير كان بيغطي ربع الشاشة ويحجب اللي قدام اللاعب.
	mission_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	mission_panel.clip_contents = true
	mission_panel.gui_input.connect(_on_mission_tap)
	root.add_child(mission_panel)
	_build_contract_panel(root)
	lbl_mission_title = _label(mission_panel, "⚠ المهمة", font_b, 13, Color("#ffc940"), Vector2(8, 5), Vector2(60, 18), false, HORIZONTAL_ALIGNMENT_RIGHT)
	lbl_mission = _label(mission_panel, "", font_r, 14, Color("#e8eef8"), Vector2(70, 5), Vector2(254, 18), false, HORIZONTAL_ALIGNMENT_RIGHT)
	lbl_mission.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_mission.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl_mission.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# زرار الجرافيك (تحت الساعة)
	btn_gfx = Button.new()
	btn_gfx.text = "جرافيك"
	if font_b:
		btn_gfx.add_theme_font_override("font", font_b)
	btn_gfx.add_theme_font_size_override("font_size", 17)
	btn_gfx.add_theme_color_override("font_color", Color("#12222c"))
	btn_gfx.add_theme_stylebox_override("normal", _panel_style(Color(0.95, 0.91, 0.83, 0.9), 14, Color(1, 1, 1, 0.3)))
	btn_gfx.add_theme_stylebox_override("pressed", _panel_style(Color(0.75, 0.9, 0.87, 0.95), 14))
	btn_gfx.add_theme_stylebox_override("hover", _panel_style(Color(0.97, 0.94, 0.87, 0.95), 14))
	btn_gfx.anchor_left = 1.0
	btn_gfx.anchor_right = 1.0
	btn_gfx.offset_left = -262
	btn_gfx.offset_right = -24
	btn_gfx.offset_top = 112
	btn_gfx.offset_bottom = 152
	btn_gfx.pressed.connect(_toggle_gfx_panel)
	root.add_child(btn_gfx)

	# زرار المتجر — تحت زرار الجرافيك
	btn_store = Button.new()
	btn_store.text = "المتجر"
	if font_b:
		btn_store.add_theme_font_override("font", font_b)
	btn_store.add_theme_font_size_override("font_size", 17)
	btn_store.add_theme_color_override("font_color", Color("#2a1414"))
	btn_store.add_theme_stylebox_override("normal", _panel_style(Color(0.97, 0.85, 0.55, 0.94), 14, Color(1, 1, 1, 0.3)))
	btn_store.add_theme_stylebox_override("pressed", _panel_style(Color(0.9, 0.78, 0.5, 0.96), 14))
	btn_store.add_theme_stylebox_override("hover", _panel_style(Color(1.0, 0.9, 0.62, 0.98), 14))
	btn_store.anchor_left = 1.0
	btn_store.anchor_right = 1.0
	btn_store.offset_left = -262
	btn_store.offset_right = -24
	btn_store.offset_top = 158
	btn_store.offset_bottom = 198
	btn_store.pressed.connect(_open_store)
	root.add_child(btn_store)

	gfx_panel = Panel.new()
	gfx_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.11, 0.15, 0.9), 16))
	gfx_panel.anchor_left = 1.0
	gfx_panel.anchor_right = 1.0
	gfx_panel.offset_left = -318
	gfx_panel.offset_right = -24
	gfx_panel.offset_top = 206
	gfx_panel.offset_bottom = 384
	gfx_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	gfx_panel.visible = false
	root.add_child(gfx_panel)
	var gi := 0
	for opt in [["عالي", 2], ["متوسط", 1], ["منخفض", 0]]:
		var b := Button.new()
		b.text = String(opt[0])
		if font_b:
			b.add_theme_font_override("font", font_b)
		b.add_theme_font_size_override("font_size", 20)
		b.position = Vector2(10, 10 + gi * 56)
		b.size = Vector2(274, 48)
		var lvl: int = opt[1]
		b.pressed.connect(func(): _set_graphics(lvl))
		gfx_panel.add_child(b)
		gfx_buttons[lvl] = b
		gi += 1

	# إرشاد التفاعل
	lbl_prompt = _label(root, "", font_m, 20, Color("#f6f0e4"), Vector2(0, 0), Vector2(600, 34), true, HORIZONTAL_ALIGNMENT_CENTER)

	# ===== عدّاد كبير مقروء: fps + draw calls (مين ١٩ ديسمبر ٣:٠٩م) =====
	perf_big = PanelContainer.new()
	var pbs := StyleBoxFlat.new()
	pbs.bg_color = Color(0.03, 0.06, 0.10, 0.86)
	pbs.set_corner_radius_all(12)
	pbs.set_content_margin_all(10)
	pbs.border_color = Color(1, 0.79, 0.25, 0.55)
	pbs.set_border_width_all(2)
	perf_big.add_theme_stylebox_override("panel", pbs)
	perf_big.anchor_left = 0.0
	perf_big.anchor_right = 0.0
	perf_big.anchor_top = 0.0
	perf_big.anchor_bottom = 0.0
	perf_big.offset_left = 24
	perf_big.offset_right = 300
	perf_big.offset_top = 424
	perf_big.offset_bottom = 486
	perf_big.layout_direction = Control.LAYOUT_DIRECTION_LTR
	perf_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(perf_big)
	perf_big_lbl = Label.new()
	perf_big_lbl.text = "-- fps"
	perf_big_lbl.add_theme_font_override("font", font_b)
	perf_big_lbl.add_theme_font_size_override("font_size", 30)
	perf_big_lbl.add_theme_color_override("font_color", Color("#9fe8ff"))
	perf_big_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	perf_big_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	perf_big_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	perf_big.add_child(perf_big_lbl)

	# ===== عدّاد FPS + لوج أداء (طلب أومر ١٩ ديسمبر) — دوس عليه يختفي/يظهر =====
	fps_panel = PanelContainer.new()
	fps_panel.anchor_left = 0.5
	fps_panel.anchor_right = 0.5
	fps_panel.anchor_top = 0.0
	fps_panel.anchor_bottom = 0.0
	fps_panel.offset_left = -160
	fps_panel.offset_right = 160
	fps_panel.offset_top = 24
	fps_panel.offset_bottom = 50
	fps_panel.custom_minimum_size = Vector2(168, 28)
	fps_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.09, 0.15, 0.80)
	psb.set_corner_radius_all(9)
	psb.set_content_margin_all(4)
	psb.border_color = Color(1, 0.79, 0.25, 0.35)
	psb.set_border_width_all(1)
	fps_panel.add_theme_stylebox_override("panel", psb)
	root.add_child(fps_panel)
	fps_label = Label.new()
	fps_label.text = "-- fps"
	fps_label.add_theme_font_override("font", font_m)
	fps_label.add_theme_font_size_override("font_size", 12)
	fps_label.add_theme_color_override("font_color", Color("#9fe8ff"))
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_panel.add_child(fps_label)
	fps_panel.gui_input.connect(_fps_tapped)
	lbl_prompt.anchor_left = 0.5
	lbl_prompt.anchor_right = 0.5
	lbl_prompt.anchor_top = 1.0
	lbl_prompt.anchor_bottom = 1.0
	lbl_prompt.offset_left = -300
	lbl_prompt.offset_right = 300
	lbl_prompt.offset_top = -186
	lbl_prompt.offset_bottom = -152

	# توست
	var tbg := Panel.new()
	tbg.add_theme_stylebox_override("panel", _panel_style(Color(0.95, 0.92, 0.86, 0.94), 14, Color(1, 1, 1, 0.0)))
	tbg.anchor_left = 0.5
	tbg.anchor_right = 0.5
	tbg.anchor_top = 1.0
	tbg.anchor_bottom = 1.0
	tbg.offset_left = -350
	tbg.offset_right = 350
	tbg.offset_top = -250
	tbg.offset_bottom = -198
	tbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tbg.layout_direction = Control.LAYOUT_DIRECTION_LTR
	tbg.modulate.a = 0.0
	root.add_child(tbg)
	lbl_toast = _label(tbg, "", font_b, 20, Color("#1d2a33"), Vector2(10, 0), Vector2(680, 52), true, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_toast.set_meta("bg", tbg)

	# عصا الحركة
	joy_area = Control.new()
	joy_area.anchor_top = 1.0
	joy_area.anchor_bottom = 1.0
	joy_area.layout_direction = Control.LAYOUT_DIRECTION_LTR
	joy_area.offset_left = 24
	joy_area.offset_right = 324
	joy_area.offset_top = -320
	joy_area.offset_bottom = -24
	joy_area.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(joy_area)
	joy_area.gui_input.connect(_on_joy_input)

	joy_base = Panel.new()
	joy_base.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.08, 0.10, 0.13), 63, Color(1, 1, 1, 0.16)))
	joy_base.position = Vector2(22, 22)
	joy_base.size = Vector2(126, 126)
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_area.add_child(joy_base)
	joy_knob = Panel.new()
	joy_knob.add_theme_stylebox_override("panel", _panel_style(Color(0.93, 0.90, 0.84, 0.34), 26, Color(1, 1, 1, 0.22)))
	joy_knob.size = Vector2(52, 52)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_area.add_child(joy_knob)
	_set_knob(Vector2.ZERO)

	# أيقونة التفاعل السياقية: بتظهر بس جنب الحاجة، وشكلها بيقول الفعل
	btn_interact = Button.new()
	btn_interact.flat = true
	btn_interact.focus_mode = Control.FOCUS_NONE
	btn_interact.anchor_left = 1.0
	btn_interact.anchor_right = 1.0
	btn_interact.anchor_top = 1.0
	btn_interact.anchor_bottom = 1.0
	btn_interact.offset_left = -232
	btn_interact.offset_right = -116
	btn_interact.offset_top = -170
	btn_interact.offset_bottom = -54
	btn_interact.pressed.connect(_interact)
	btn_interact.visible = false
	var ctx_bg := Panel.new()
	var cbs := _panel_style(Color(0.05, 0.10, 0.16, 0.90), 58, Color("#49d6ff"))
	cbs.border_width_left = 2
	cbs.border_width_top = 2
	cbs.border_width_right = 2
	cbs.border_width_bottom = 2
	cbs.shadow_color = Color(0.29, 0.84, 1.0, 0.35)
	cbs.shadow_size = 14
	cbs.shadow_offset = Vector2(0, 3)
	ctx_bg.add_theme_stylebox_override("panel", cbs)
	ctx_bg.position = Vector2(8, 0)
	ctx_bg.size = Vector2(108, 108)
	ctx_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_interact.add_child(ctx_bg)
	ctx_glyph = Control.new()
	ctx_glyph.set_script(load("res://scripts/hud_icon.gd"))
	ctx_glyph.position = Vector2(30, 30)
	ctx_glyph.size = Vector2(48, 48)
	ctx_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctx_bg.add_child(ctx_glyph)
	ctx_glyph.setup("hand", Color("#eaf4ff"))
	ctx_label = _label(ctx_bg, "", font_b, 14, Color("#cfe6ff"), Vector2(0, 80), Vector2(108, 22), true, HORIZONTAL_ALIGNMENT_CENTER)
	_build_police_panel(root)
	_build_court_panel(root)
	_build_nreq_panel(root)
	_build_mug_panel(root)
	_build_store_panel(root)
	root.add_child(btn_interact)

	# لوحة السواقة (بتظهر بس جوه العربية)
	drive_panel = Panel.new()
	var dps := _panel_style(Color(0.07, 0.12, 0.16, 0.66), 18, Color(1, 1, 1, 0.14))
	dps.shadow_color = Color(0, 0, 0, 0.32)
	dps.shadow_size = 12
	drive_panel.add_theme_stylebox_override("panel", dps)
	drive_panel.anchor_left = 0.0
	drive_panel.anchor_right = 0.0
	drive_panel.anchor_top = 1.0
	drive_panel.anchor_bottom = 1.0
	drive_panel.offset_left = 24
	drive_panel.offset_right = 264
	drive_panel.offset_top = -164
	drive_panel.offset_bottom = -70
	drive_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drive_panel.visible = false
	root.add_child(drive_panel)
	lbl_speed = _label(drive_panel, "", font_b, 30, Color("#f6f0e4"), Vector2(12, 6), Vector2(208, 40), true, HORIZONTAL_ALIGNMENT_CENTER)
	var fuel_lbl := _label(drive_panel, "بنزين", font_r, 13, Color("#c9c4ba"), Vector2(12, 52), Vector2(208, 18))
	fuel_bar = Control.new()
	fuel_bar.set_script(load("res://scripts/hud_bar.gd"))
	fuel_bar.position = Vector2(30, 74)
	fuel_bar.size = Vector2(172, 9)
	fuel_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drive_panel.add_child(fuel_bar)
	fuel_bar.setup(Color("#e8ac5c"), Color("#f5d29a"))
	fuel_bar.set_ratio(1.0)

	# تعتيم للنوم
	fade_rect = ColorRect.new()
	# مش أسود: كحلي غامق بلون اللعبة، عشان الشاشة ما تبقاش «سودة» وقت التحميل
	fade_rect.color = Color(0.05, 0.09, 0.16, 0.0)
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.visible = false
	root.add_child(fade_rect)
	hud_root = root
	_hud_v2()
	fade_timer = Timer.new()
	fade_timer.one_shot = true
	fade_timer.wait_time = 3.0
	fade_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	fade_timer.timeout.connect(_fade_timeout)
	add_child(fade_timer)
	_apply_safe_area()
	fade_lbl = _label(root, "بيتحمّل…", font_b, 26, Color("#ffc940"), Vector2(0, 0), Vector2(600, 40), true, HORIZONTAL_ALIGNMENT_CENTER)
	fade_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	fade_lbl.position = Vector2(-300, -20)
	fade_lbl.size = Vector2(600, 40)
	fade_lbl.visible = false

func _id_daily_warning() -> void:
	if int(stats.get("id_warned_day", -1)) == day:
		return
	var left := _id_days_left()
	if left < 0:
		stats["id_warned_day"] = day
		_show_toast("بطاقتك القومية منتهية. مفيش تجديد رخصة ولا ورق، والكمين هيعملها مشكلة. روح السجل المدني.", 6.5)
	elif left <= 3:
		stats["id_warned_day"] = day
		_show_toast("فاضل " + ar_num(str(left)) + " يوم وتنتهي بطاقتك القومية. عدّي على السجل المدني.", 5.5)

const ID_VALID_DAYS := 30

func _init_id() -> void:
	if int(stats.get("id_start_day", 0)) <= 0:
		stats["id_start_day"] = day
	stats["id_expiry"] = int(stats["id_start_day"]) + ID_VALID_DAYS
	if true:
		# الرقم القومي المصري: C + YY + MM + DD + GG + SSSS + K = ١٤ رقم
		var rng := RandomNumberGenerator.new()
		rng.seed = 1987 * 1104 + day
		var by := 1987
		var bm := 11
		var bd := 4
		var cent := "2" if by < 2000 else "3"
		var gov := "01"  # القاهرة
		var serial := "%04d" % rng.randi_range(1000, 9998)
		# آخر رقم في المسلسل فردي للذكر
		var last := int(serial.substr(3, 1))
		if last % 2 == 0:
			last = (last + 1) % 10
			serial = serial.substr(0, 3) + str(last)
		var base := cent + str(by % 100).pad_zeros(2) + str(bm).pad_zeros(2) + str(bd).pad_zeros(2) + gov + serial
		var sum := 0
		for i in base.length():
			sum += int(base[i]) * (i + 3)
		var k := sum % 10
		stats["id_no"] = base + str(k)
	_save()

func _id_days_left() -> int:
	return int(stats.get("id_expiry", 0)) - day

func _id_valid() -> bool:
	return _id_days_left() >= 0

func _id_status_text() -> String:
	var left := _id_days_left()
	if left < 0:
		return "البطاقة القومية منتهية — جدّدها من السجل المدني"
	if left == 0:
		return "البطاقة القومية تنتهي النهاردة"
	if left <= 3:
		return "البطاقة القومية تنتهي بعد " + ar_num(str(left)) + " يوم"
	return "البطاقة القومية سارية — فاضل " + ar_num(str(left)) + " يوم"

func _renew_id() -> void:
	stats["id_expiry"] = day + 60
	stats["id_renewed_day"] = day
	_save()
	_show_toast("البطاقة اتجددت. سارية ٦٠ يوم من النهاردة.", 4.5)

func _goal() -> Dictionary:
	if not bool(stats.get("has_car", false)):
		return {"title": "هدفك: عربية بـ٨٥٬٠٠٠", "target": 85000}
	var cv := int(stats.get("car_value", 0))
	if cv < 85000:
		return {"title": "هدفك: عربيتك " + ar_money(cv) + " — فاضل " + ar_money(85000 - cv), "target": 85000, "have": cv}
	var need := 0
	if not bool(stats.get("car_license", false)):
		need += 1200
	if not bool(stats.get("insurance", false)):
		need += 2400
	if not bool(stats.get("license", false)):
		need += 600
	if need > 0:
		return {"title": "هدفك: رخصة وتأمين العربية", "target": need}
	return {"title": "هدفك: عربية أحسن من دي — ٢٢٠٬٠٠٠", "target": 220000}

func _update_hud() -> void:
	var h := int(clock_min / 60.0) % 24
	var m := int(clock_min) % 60
	var suffix := "ص" if h < 12 else "م"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	lbl_clock.text = ar_num("%d:%02d" % [h12, m]) + " " + suffix
	lbl_date.text = "اليوم " + ar_num(str(day)) + "، " + day_names[(day - 1) % 7]
	if lbl_mission != null:
		for c in COMPANIES:
			var cid2 := String(c["id"])
			var site: Vector3 = COMPANY_SITES[cid2]
			var lbl2 := String(c["name"])
			var ist := _interview_state(cid2)
			if ist == "early" or ist == "ontime" or ist == "late":
				lbl2 = "مقابلة " + _interview_when_text() + " — " + lbl2
			var dup := false
			for t in targets:
				if String(t["id"]) == "co_" + cid2:
					dup = true
					break
			if not dup:
				targets.append({"id": "co_" + cid2, "label": lbl2, "pos": site})
		_obj_paint()
	lbl_money.text = ar_money(int(stats["money"])) + " ج.م"
	if lbl_money_v2 != null:
		lbl_money_v2.text = "\u200e" + _thousands(int(stats["money"])) + "\u200e"
	if hud_v2_food_bar != null:
		# عنصر واحد للأكل والشرب. لو الصحة نزلت تحت 35 الشريط بيحمر كتحذير.
		var fv: float = float(stats.get("food", 100.0))
		hud_v2_food_bar.set_ratio(fv / 100.0)
		hud_v2_food_lbl.text = "\u200e" + str(int(fv)) + " / 100\u200e"
		if float(stats["health"]) < 35.0:
			hud_v2_food_lbl.add_theme_color_override("font_color", Color("#ff8a8a"))
	# شريط خبرة الكارت كان متظبط مرة واحدة على 0.02 و«0 / 100» ومش بيتحدّث خالص
	if hud_v2_pbar != null:
		var xin: int = int(xp) % 100
		hud_v2_pbar.set_ratio(float(xin) / 100.0)
		var pt := hud_v2_pbar.get_parent().get_node_or_null("v2_ptxt") as Label
		if pt != null:
			pt.text = "\u200e" + str(xin) + " / 100\u200e"
	if hud_v2_energy_bar != null:
		var ev: float = float(stats["energy"])
		hud_v2_energy_bar.set_ratio(ev / 100.0)
		hud_v2_energy_lbl.text = "\u200e" + str(int(ev)) + " / 100\u200e"
	lbl_level.text = "المستوى " + ar_num(str(1 + int(xp / 100)))
	for k in bars.keys():
		bars[k].set_ratio(float(stats[k]) / 100.0)
	if lbl_wanted:
		var wp: Control = lbl_wanted.get_parent()
		if police != null and police.level > 0:
			wp.visible = true
			lbl_wanted.text = "مطلوب " + ar_num(str(police.level)) + " / ٥ — نجوم " + "★".repeat(police.level)
		else:
			wp.visible = false
	if lbl_id:
		var left := _id_days_left()
		lbl_id.text = _id_status_text()
		lbl_id.add_theme_color_override("font_color", Color("#f0a0a0") if left < 0 else (Color("#f5d08a") if left <= 3 else Color("#d8e6f0")))
	if goal_panel:
		var g := _goal()
		var target := int(g["target"])
		var have := int(stats["money"])
		if g.has("have"):
			have = int(g["have"])
		var left := maxi(0, target - have)
		goal_title.text = str(g["title"])
		goal_bar.set_ratio(clampf(float(have) / float(target), 0.0, 1.0))
		if left <= 0:
			goal_sub.text = "معاك " + ar_money(have) + " من " + ar_money(target) + " — الهدف خلص، روح اشتري"
		else:
			goal_sub.text = "معاك " + ar_money(have) + " من " + ar_money(target) + " — فاضل " + ar_money(left)
	if drive_panel:
		drive_panel.visible = driving and not police_open and not mug_open
		if driving and vehicle:
			lbl_speed.text = ar_num(str(int(round(vehicle.speed_kmh())))) + " كم/س"
			fuel_bar.set_ratio(vehicle.fuel)
	if driving:
		lbl_prompt.text = "سواقة"
		btn_interact.visible = not police_open and not mug_open
		ctx_glyph.setup("car", Color("#ffd479"))
		ctx_label.text = "انزل"
		return
	if near_target.is_empty():
		lbl_prompt.text = ""
		btn_interact.visible = false
	else:
		lbl_prompt.text = String(near_target["label"])
		btn_interact.visible = true
		var c: Array = _ctx_for(String(near_target["id"]))
		ctx_glyph.setup(String(c[0]), Color("#9fe8ff"))
		ctx_label.text = String(c[1])

func _show_toast(txt: String, secs := 3.0) -> void:
	lbl_toast.text = txt
	var bg: Control = lbl_toast.get_meta("bg")
	var tw := create_tween()
	tw.tween_property(bg, "modulate:a", 1.0, 0.25)
	tw.tween_interval(secs)
	tw.tween_property(bg, "modulate:a", 0.0, 0.5)

# ============ التفاعل ============
# ============ الهدف الحالي: حالة واحدة حقيقية بدل نص ثابت ============
var obj_marker: Node3D = null
var obj_ring: MeshInstance3D = null
var obj_cone: MeshInstance3D = null
var obj_badge: Sprite3D = null
var obj_cur: Dictionary = {}
var obj_t := 0.0
var obj_tick_t := 0.0

func _obj_chain() -> Array:
	return [
		{"id": "learn", "txt": "اتعلم درس برمجة", "hint": "الكمبيوتر اللي في أوضتك", "loc": "home", "tid": "computer", "cond": "lesson"},
		{"id": "apply", "txt": "قدّم في شركة", "hint": "شركة TechNova اللي في الشارع", "loc": "street", "tid": "tech_door", "cond": "applied"},
		{"id": "interview", "txt": "روح المقابلة في ميعادها", "hint": "لو اتأخرت ٢٠ دقيقة الشركة بتلغي", "loc": "street", "tid": "tech_door", "cond": "hired"},
		{"id": "work", "txt": "اشتغل على كمبيوتر الشركة", "hint": "اقعد على الكمبيوتر وخلّص مهمة", "loc": "office", "tid": "work_pc", "cond": "worked"},
		{"id": "car", "txt": "اشترى عربية", "hint": "معرض العربيات في الشارع", "loc": "street", "tid": "dealer", "cond": "car"},
		{"id": "license", "txt": "طلّع رخصة", "hint": "المرور — رخصة وتأمين", "loc": "street", "tid": "traffic", "cond": "license"},
	]

func _obj_loc_name(l: String) -> String:
	match l:
		"home":
			return "شقتك"
		"office":
			return "الشركة"
		"shop":
			return "البقالة"
		"cafe":
			return "القهوة"
		"garage":
			return "الورشة"
		"mosque":
			return "الجامع"
		"civil":
			return "السجل المدني"
	return "الشارع"

func _obj_cond(key: String) -> bool:
	match key:
		"lesson":
			return bool(lesson_done[1]) if lesson_done.size() > 1 else false
		"applied":
			return String(stats.get("interview_company", "")) != ""
		"hired":
			return String(stats.get("job_company", "")) != ""
		"worked":
			return int(stats.get("obj_worked", 0)) > 0
		"car":
			return bool(stats.get("has_car", false))
		"license":
			return bool(stats.get("license", false))
	return false

func _obj_done_ids() -> Array:
	if not stats.has("obj_done"):
		stats["obj_done"] = []
	return stats["obj_done"]

func _obj_refresh() -> void:
	var chain := _obj_chain()
	var cur: Dictionary = {}
	for o in chain:
		var oid := String(o["id"])
		if _obj_cond(String(o["cond"])):
			var done := _obj_done_ids()
			if not done.has(oid):
				done.append(oid)
				stats["obj_done"] = done
				_show_toast("✓ " + String(o["txt"]), 2.6)
				_save()
		elif cur.is_empty():
			cur = o
	obj_cur = cur
	_obj_paint()

func _obj_target_pos(o: Dictionary) -> Vector3:
	var tid := String(o.get("tid", ""))
	for t in targets:
		if String(t["id"]) == tid:
			return Vector3(t["pos"])
	return Vector3.ZERO

func _obj_arrow(to_pos: Vector3) -> String:
	var d := to_pos - player.global_position
	var ang := atan2(d.x, d.z)
	var fw := yaw + PI
	var rel := wrapf(ang - fw, -PI, PI)
	var idx := int(round(rel / (PI / 4.0)))
	idx = posmod(idx, 8)
	return ["↑", "↖", "←", "↙", "↓", "↘", "→", "↗"][idx]

func _obj_paint() -> void:
	if lbl_mission == null:
		return
	if obj_cur.is_empty():
		lbl_mission.text = "» كل حاجة خلصت\n• عيش حياتك\n• جرّب حاجة جديدة"
		return
	var loc := String(obj_cur.get("loc", ""))
	var l1 := "» " + String(obj_cur["txt"])
	var l2 := ""
	if loc == location:
		var p := _obj_target_pos(obj_cur)
		var dist := int(round(player.global_position.distance_to(p)))
		l2 = _obj_arrow(p) + " " + ar_num(str(dist)) + " م"
	else:
		l2 = "→ روح " + _obj_loc_name(loc)
	var l3 := "• " + String(obj_cur.get("hint", ""))
	lbl_mission.text = l1 + "\n" + l2 + "\n" + l3

func _obj_build_marker() -> void:
	if obj_marker != null and is_instance_valid(obj_marker):
		return
	obj_marker = Node3D.new()
	obj_marker.name = "ObjMarker"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#ffc940")
	mat.emission_enabled = true
	mat.emission = Color("#ffc940")
	mat.emission_energy_multiplier = 1.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.82, 0.32, 0.66)
	obj_ring = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.85
	cm.bottom_radius = 0.85
	cm.height = 0.04
	cm.radial_segments = 28
	cm.rings = 1
	obj_ring.mesh = cm
	obj_ring.material_override = mat
	obj_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj_marker.add_child(obj_ring)
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.07
	bm.bottom_radius = 0.07
	bm.height = 6.2
	bm.radial_segments = 6
	bm.rings = 1
	beam.mesh = bm
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(0, 3.1, 0)
	obj_marker.add_child(beam)
	obj_cone = MeshInstance3D.new()
	var cn := CylinderMesh.new()
	cn.top_radius = 0.0
	cn.bottom_radius = 0.26
	cn.height = 0.42
	cn.radial_segments = 12
	obj_cone.mesh = cn
	obj_cone.material_override = mat
	obj_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj_cone.position = Vector3(0, 6.35, 0)
	obj_cone.rotation = Vector3(PI, 0, 0)
	obj_marker.add_child(obj_cone)
	# دايرة بتلف مع الكاميرا — عشان العلامة تبان من بعيد من غير ما تحجب الباب
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for iy in 64:
		for ix in 64:
			var dx := float(ix) - 31.5
			var dy := float(iy) - 31.5
			var rr := sqrt(dx * dx + dy * dy)
			if rr > 21.0 and rr < 29.0:
				img.set_pixel(ix, iy, Color(1.0, 0.82, 0.32, 0.92))
	var badge := Sprite3D.new()
	badge.texture = ImageTexture.create_from_image(img)
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.pixel_size = 0.028
	badge.position = Vector3(0, 6.55, 0)
	badge.no_depth_test = false
	badge.shaded = false
	obj_marker.add_child(badge)
	obj_badge = badge

func _obj_reattach() -> void:
	if obj_marker == null or not is_instance_valid(obj_marker):
		_obj_build_marker()
	if obj_marker.get_parent() != null:
		obj_marker.get_parent().remove_child(obj_marker)
	if world != null:
		world.add_child(obj_marker)

func _obj_tick(delta: float) -> void:
	obj_t += delta
	obj_tick_t += delta
	if obj_tick_t > 0.20:
		obj_tick_t = 0.0
		_obj_refresh()
	if obj_marker == null or not is_instance_valid(obj_marker):
		return
	var show_it := (not obj_cur.is_empty()) and String(obj_cur.get("loc", "")) == location and world != null
	if obj_marker.get_parent() != world:
		_obj_reattach()
	obj_marker.visible = show_it
	if not show_it:
		return
	var p := _obj_target_pos(obj_cur)
	obj_marker.global_position = Vector3(p.x, 0.06 + sin(obj_t * 2.4) * 0.06, p.z)
	obj_cone.position.y = 6.30 + sin(obj_t * 2.4 + 1.0) * 0.12
	if obj_ring != null:
		obj_ring.rotation.y = obj_t * 1.1
	if obj_badge != null:
		obj_badge.position.y = 6.55 + sin(obj_t * 2.4 + 0.6) * 0.14

func _obj_note(id: String) -> void:
	if id == "work_pc":
		stats["obj_worked"] = int(stats.get("obj_worked", 0)) + 1
		stats["today_work"] = int(stats.get("today_work", 0)) + 1
		_save()
	_obj_refresh()

func _setup_targets() -> void:
	if location == "home":
		targets = [
			{"id": "bed", "label": "السرير", "pos": Vector3(-2.4, 0.6, -2.15)},
			{"id": "bedroom_door", "label": "باب الاوضة", "pos": Vector3(0.6, 1.1, -0.30)},
			{"id": "computer", "label": "الكمبيوتر", "pos": Vector3(-2.95, 1.0, 0.15)},
			{"id": "door", "label": "الباب", "pos": Vector3(2.15, 1.0, 2.9)},
			{"id": "mom", "label": "أمك", "pos": Vector3(2.2, 1.1, 0.9)},
			{"id": "couch", "label": "اقعد على الكنبة", "pos": Vector3(-1.5, 0.75, 2.30)},
			{"id": "bathroom", "label": "الحمام", "pos": Vector3(1.95, 1.0, -0.55)},
			{"id": "notes", "label": "ملاحظات تخصصك", "pos": Vector3(-1.75, 1.0, 1.05)},
		]
	elif location == "shop":
		targets = [
			{"id": "buy_food", "label": "أكل (٣٥ ج.م)", "pos": Vector3(-2.25, 1.0, -1.10)},
			{"id": "buy_drink", "label": "مياه (٨ ج.م)", "pos": Vector3(4.4, 1.0, -1.9)},
			{"id": "cashier", "label": "الكاشير", "pos": Vector3(3.55, 1.05, 2.27)},
			{"id": "shop_exit", "label": "باب البقالة", "pos": Vector3(0, 1.1, 3.7)},
		]
	elif location == "cafe":
		targets = [
			{"id": "cafe_tea", "label": "شاي (٥ ج.م)", "pos": Vector3(-1.6, 1.0, -4.0)},
			{"id": "cafe_sit", "label": "اقعد شوية", "pos": Vector3(0.2, 0.7, -1.5)},
			{"id": "cafe_talk", "label": "الأسطى رجب", "pos": Vector3(0.0, 1.1, -4.9)},
			{"id": "cafe_exit", "label": "باب القهوة", "pos": Vector3(0, 1.1, 5.6)},
		]
	elif location == "civil":
		targets = [
			{"id": "civil_queue", "label": "الطابور (تجديد البطاقة)", "pos": Vector3(-1.2, 1.0, -3.4)},
			{"id": "civil_skip", "label": "تعدّي الطابور", "pos": Vector3(2.6, 1.0, -2.4)},
			{"id": "civil_ask", "label": "الموظف", "pos": Vector3(-1.2, 1.1, -5.6)},
			{"id": "civil_exit", "label": "باب المكتب", "pos": Vector3(0, 1.1, 7.8)},
		]
	elif location == "mosque":
		targets = [
			{"id": "mosque_pray", "label": "صلّي ركعتين", "pos": Vector3(0.0, 0.9, -4.4)},
			{"id": "mosque_sit", "label": "اقعد تهدّي", "pos": Vector3(-3.6, 0.7, -1.2)},
			{"id": "mosque_exit", "label": "باب الجامع", "pos": Vector3(0, 1.1, 7.4)},
		]
	elif location == "garage":
		targets = [
			{"id": "garage_fix", "label": "صلّح العربية (١٥٠ ج.م)", "pos": Vector3(0.0, 1.0, 0.2)},
			{"id": "garage_work", "label": "شغل يوم في الورشة", "pos": Vector3(0.0, 1.1, -5.4)},
			{"id": "garage_exit", "label": "باب الورشة", "pos": Vector3(0, 1.1, 7.0)},
		]
	elif location == "office":
		targets = [
			{"id": "work_pc", "label": "كمبيوتر الشغل", "pos": Vector3(-2.6, 1.0, -0.6)},
			{"id": "manager", "label": "المدير", "pos": Vector3(5.2, 1.1, -1.45)},
			{"id": "office_exit", "label": "باب الشركة", "pos": Vector3(0, 1.1, 4.7)},
		]
	else:
		targets = [
			{"id": "home_door", "label": "باب الشقة", "pos": Vector3(-4.2, 1.1, -3.9)},
			{"id": "tech_door", "label": "شركة TechNova", "pos": Vector3(3.5, 1.1, -3.9)},
			{"id": "shop_door", "label": "البقالة", "pos": Vector3(10.9, 1.1, -3.9)},
			{"id": "bus_stop", "label": "موقف الأتوبيس", "pos": Vector3(10.4, 1.0, -1.35)},
			{"id": "dealer", "label": "معرض العربيات", "pos": Vector3(14.0, 1.0, -2.6)},
			{"id": "traffic", "label": "المرور (رخصة وتأمين)", "pos": Vector3(17.6, 1.0, -2.6)},
			{"id": "pump", "label": "بنزين (٢٥ ج.م)", "pos": Vector3(20.6, 1.1, -1.75)},
			{"id": "cafe_door", "label": "قهوة الأسطى رجب", "pos": Vector3(24.5, 1.1, -3.9)},
			{"id": "garage_door", "label": "ورشة الأسطى سيد", "pos": Vector3(31.0, 1.1, -3.9)},
			{"id": "mosque_door", "label": "جامع الرحمة", "pos": Vector3(38.0, 1.1, -3.9)},
			{"id": "market", "label": "سوق الخضار", "pos": Vector3(47.4, 1.1, -4.2)},
			{"id": "civil_door", "label": "السجل المدني", "pos": Vector3(54.0, 1.1, -3.9)},
			{"id": "hospital_door", "label": "المستشفى", "pos": Vector3(132.0, 1.1, 8.1)},
			{"id": "university_door", "label": "الجامعة", "pos": Vector3(144.0, 1.1, 8.1)},
			{"id": "court_door", "label": "المحكمة", "pos": Vector3(156.0, 1.1, 8.1)},
			{"id": "nbr1", "label": "باب أم صابر", "pos": Vector3(-6.0, 1.1, 9.4)},
			{"id": "nbr2", "label": "باب عم فتحي", "pos": Vector3(18.0, 1.1, 9.4)},
			{"id": "nbr3", "label": "باب أم يوسف", "pos": Vector3(-26.0, 1.1, 9.4)},
		]
		for bs in BUS_STOPS:
			targets.append({"id": String(bs["id"]), "label": "محطة أتوبيس", "pos": bs["pos"]})
		if bool(stats.get("has_car", false)):
			targets.append({"id": "car", "label": "اركب العربية", "pos": Vector3(6.50, 1.0, 1.35)})
		if _is_night() and int(stats.get("night_day", 0)) != day:
			targets.append({"id": "deal", "label": "كريم", "pos": Vector3(9.6, 1.0, -1.9)})

# شكل الأيقونة السياقية وكلمة الفعل حسب اللي اللاعب واقف جنبه
func _ctx_for(id: String) -> Array:
	match id:
		"bed":
			return ["sleep", "نام"]
		"couch", "cafe_sit":
			return ["sit", "اقعد"]
		"buy_food":
			return ["eat", "كل"]
		"buy_drink", "cafe_tea":
			return ["drink", "اشرب"]
		"computer":
			return ["code", "اشتغل"]
		"notes":
			return ["book", "اقرا"]
		"mom", "cafe_talk":
			return ["talk", "اتكلم"]
		"bathroom":
			return ["door", "دخول"]
		"door", "shop_exit", "cafe_door", "garage_door", "mosque_door", "civil_door", "hospital_door", "university_door", "court_door":
			return ["door", "ادخل"]
		"car":
			return ["car", "اركب"]
		"pump":
			return ["fuel", "بنزين"]
		"dealer":
			return ["money", "المعرض"]
		"traffic":
			return ["car", "المرور"]
		"market":
			return ["bag", "اشتري"]
		"deal":
			return ["money", "كريم"]
	if id.begins_with("co_"):
		return ["door", "ادخل"]
	if id.begins_with("bus"):
		return ["bus", "استنى"]
	return ["hand", "تفاعل"]

# هل الهدف ظاهر فعلاً (مش ورا حيطة)؟
func _target_visible(pos: Vector3) -> bool:
	if cam == null:
		return true
	var space := get_world_3d().direct_space_state
	var from := cam.global_position
	var to := pos + Vector3(0, 0.35, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, [player.get_rid()])
	var hit := space.intersect_ray(q)
	return hit.is_empty()

func _find_target() -> void:
	near_target = {}
	if driving:
		return
	var best := 2.4
	var fwd := -player.transform.basis.z
	for t in targets:
		var to: Vector3 = t["pos"] - player.global_position
		var flat := Vector3(to.x, 0, to.z)
		var dist := flat.length()
		if dist < best and fwd.dot(flat.normalized()) > 0.55:
			best = dist
			if _target_visible(t["pos"]):
				near_target = t
	# أبواب الشركات: تظهر من ٣ متر حتى لو مش بصّ عليها (الميعاد بيبدأ من الباب)
	if near_target.is_empty():
		var near_co := 3.0
		for t in targets:
			if not String(t["id"]).begins_with("co_"):
				continue
			var to2: Vector3 = t["pos"] - player.global_position
			var d2 := Vector3(to2.x, 0, to2.z).length()
			if d2 < near_co and _target_visible(t["pos"]):
				near_co = d2
				near_target = t

var notes_layer: CanvasLayer

func _open_notes() -> void:
	if notes_layer != null:
		return
	var spec := String(stats.get("spec", "data"))
	var bank: Array = Array(QBANK.BANK.get(spec, QBANK.BANK["data"]))
	notes_layer = CanvasLayer.new()
	notes_layer.layer = 6
	add_child(notes_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	notes_layer.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.08, 0.97)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	_label(root, "ملاحظات " + String(stats.get("spec_name", "")), font_b, 26, Color("#ffc940"), Vector2(0, 18), Vector2(1280, 34), true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(root, "ذاكرت ملاحظاتك — أسئلة المقابلة هتبقى من اللي قرأته", font_r, 15, Color("#9fb4d8"), Vector2(0, 54), Vector2(1280, 22), true, HORIZONTAL_ALIGNMENT_CENTER)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(84, 96)
	scroll.size = Vector2(1112, 490)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(1070, 0)
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	for i in mini(10, bank.size()):
		var q: Array = bank[i]
		var opts: Array = q[1]
		var right := int(q[2])
		var row := Panel.new()
		row.custom_minimum_size = Vector2(1070, 74)
		row.add_theme_stylebox_override("panel", _panel_style(Color("#16233d"), 10, Color(1, 1, 1, 0.05)))
		list.add_child(row)
		_label(row, String(q[0]), font_b, 17, Color("#f6f0e4"), Vector2(14, 8), Vector2(1042, 26), true, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(row, "✓ " + String(opts[right]), font_r, 16, Color("#7fe0a0"), Vector2(14, 38), Vector2(1070, 26), true, HORIZONTAL_ALIGNMENT_RIGHT)
	stats["studied_notes"] = true
	stats["study_day"] = day
	clock_min += 40.0
	_show_toast("ذاكرت ٤٠ دقيقة — الأسئلة بقت من الملاحظات", 3.0)
	var close := Button.new()
	close.text = "قفل"
	close.add_theme_font_override("font", font_b)
	close.add_theme_font_size_override("font_size", 20)
	close.add_theme_color_override("font_color", Color("#12203a"))
	close.add_theme_stylebox_override("normal", _panel_style(Color("#ffc940"), 12))
	close.anchor_left = 0.5
	close.anchor_right = 0.5
	close.offset_left = -90
	close.offset_right = 90
	close.offset_top = 622
	close.offset_bottom = 670
	close.pressed.connect(func():
		controls_locked = false
		if notes_layer != null:
			notes_layer.queue_free()
			notes_layer = null)
	root.add_child(close)
	controls_locked = true
	await get_tree().create_timer(0.1).timeout

func _interact() -> void:
	if police_open or mug_open:
		return
	if driving:
		_exit_car()
		return
	if near_target.is_empty() or controls_locked:
		return
	_obj_note(String(near_target["id"]))
	match near_target["id"]:
		"bedroom_door":
			if home_door != null and home_door.has_method("toggle"):
				home_door.toggle()
				_show_toast("الباب " + ("اتفتح" if home_door.is_open else "اتقفل") + ".", 2.0)
		"bed":
			_do_sleep()
		"computer":
			_open_work()
		"door":
			_go_to("street")
		"home_door":
			_go_to("home")
		"tech_door":
			if _interview_state("technova") == "ontime" or _interview_state("technova") == "late" or _interview_state("technova") == "early":
				_arrive_company("technova")
			else:
				_go_to("office")
		"work_pc":
			_open_work()
		"couch":
			_sit_down()
		"bathroom":
			_enter_bathroom()
		"notes":
			_open_notes()
		"mom":
			_morning_story()
		"manager":
			if _flag("work_yes") and not _flag("raise_done"):
				_set_flag("raise_done")
				_open_story("boss_raise")
			elif not _flag("manager_talked"):
				_set_flag("manager_talked")
				_open_story("manager")
			else:
				_show_toast("المدير: كمّل شغل، وأنا ورايا حاجات.", 3.5)
		"office_exit":
			_go_to("street")
		"shop_door":
			_go_to("shop")
		"cafe_door":
			_go_to("cafe")
		"garage_door":
			_go_to("garage")
		"cafe_exit":
			_go_to("street")
		"garage_exit":
			_go_to("street")
		"mosque_door":
			_go_to("mosque")
		"market":
			_buy("خضار وفاكهة", 30, 20, 5)
		"civil_door":
			_go_to("civil")
		"hospital_door":
			_open_place("hospital")
		"university_door":
			_open_place("university")
		"court_door":
			_court_enter()
		"nbr1", "nbr2", "nbr3":
			_door_call(String(near_target["id"]), "bell")
		"civil_queue":
			_civil_renew()
		"civil_exit":
			_go_to("street")
		"civil_ask":
			_show_toast("الموظف: البطاقة المنتهية بتتجدد من شباك ٢. الورق: البطاقة القديمة وصورة ورقم قومي. والطابور واقف.", 5.0)
		"civil_skip":
			_civil_skip_queue()
		"mosque_exit":
			_go_to("street")
		"mosque_pray":
			stats["energy"] = minf(100.0, float(stats["energy"]) + 12.0)
			stats["mood"] = minf(100.0, float(stats.get("mood", 60.0)) + 10.0)
			clock_min += 20.0
			_show_toast("صليت ركعتين. الدنيا بقت أهدى شوية.", 3.8)
			_save()
		"mosque_sit":
			stats["mood"] = minf(100.0, float(stats.get("mood", 60.0)) + 6.0)
			clock_min += 12.0
			_show_toast("قعدت في الهدوء. دماغك صفيت.", 3.5)
		"cafe_tea":
			_buy("شاي", 5, 4, 2)
		"cafe_sit":
			if float(stats["energy"]) > 96.0:
				_show_toast("مش محتاج تقعد، الطاقة مليانة.", 3.0)
			else:
				stats["energy"] = minf(100.0, float(stats["energy"]) + 18.0)
				clock_min += 25.0
				_show_toast("قعدت تشرب شاي وتسمع دوشة القهوة. الطاقة زادت.", 3.5)
		"cafe_talk":
			_set_flag("cafe_talked")
			_show_toast("الأسطى رجب: الشغل في الورشة كتير اليومين دول، لو عايز يومية زيادة عدّي على سيد.", 4.5)
		"garage_work":
			_garage_day_work()
		"garage_fix":
			_garage_fix_car()
		"buy_food":
			_buy("أكل", 35, 22, 4)
		"buy_drink":
			_buy("مياه", 8, 4, 6)
		"cashier":
			if crime == null:
				crime = Crime.new()
			if not crime.shop_taken:
				_open_shop_panel()
			elif spent_today <= 0:
				_show_toast("الكاشير: لسه ما اشتريتش حاجة النهاردة.", 3.0)
			else:
				_show_toast("الكاشير: مشترياتك النهاردة " + ar_num(str(spent_today)) + " جنيه. شكرًا.", 3.5)
		"shop_exit":
			_go_to("street")
		"bus_stop":
			_bus_wait()
		"bus_home":
			_open_bus_stop(0)
		"bus_start":
			_open_bus_stop(1)
		"bus_maadi":
			_open_bus_stop(2)
		"bus_mokattam":
			_open_bus_stop(3)
		"deal":
			stats["night_day"] = day
			_night_story()
		"dealer":
			_open_dealer_panel()
		"traffic":
			_open_doc_panel()
		"car":
			_enter_car()
		"pump":
			_buy_fuel()
		_:
			if String(near_target["id"]).begins_with("co_"):
				_arrive_company(String(near_target["id"]).substr(3))

# الطابور: تجديد البطاقة القومية. الرسوم ٦٠ جنيه والساعة بتعدي وانت واقف.
func _civil_renew() -> void:
	var fee := 60
	if _id_valid() and _id_days_left() > 10:
		_show_toast("بطاقتك لسه سارية " + ar_num(str(_id_days_left())) + " يوم. مش محتاج تجديد دلوقتي.", 4.0)
		return
	if int(stats["money"]) < fee:
		_show_toast("معاكش ٦٠ جنيه رسوم التجديد. الموظف: «روح هات الفلوس وتعالى.»", 4.0)
		return
	stats["money"] = int(stats["money"]) - fee
	stats["id_start_day"] = day
	stats["id_expiry"] = day + ID_VALID_DAYS
	clock_min += 90.0
	_show_toast("استنيت في الطابور ساعة ونص. البطاقة اتجددت " + ar_num(str(ID_VALID_DAYS)) + " يوم. دفعت ٦٠ جنيه.", 5.0)
	_save()

func _civil_skip_queue() -> void:
	clock_min += 45.0
	stats["mood"] = maxf(0.0, float(stats["mood"]) - 8.0)
	if police != null:
		police.heat = maxf(0.0, police.heat + 0.8)
		police.level = police.level_for(police.heat)
	_show_toast("حاولت تعدّي حد. الراجل اللي قدامك زقّك وقال «استنى دورك»، والموظف شافك. رجعت آخر الطابور وضيّعت ٤٥ دقيقة.", 5.0)
	_save()

func _sit_down() -> void:
	sitting = true
	cam.position = Vector3(0, 1.05, 2.6)
	stats["energy"] = minf(100.0, float(stats["energy"]) + 10.0)
	stats["mood"] = minf(100.0, float(stats["mood"]) + 6.0)
	clock_min += 10.0
	_show_toast("قعدت على الكنبة. رجلك بترتاح، والدنيا بقت أهدى. اتحرك عشان تقوم.", 4.0)

func _enter_bathroom() -> void:
	player.position = Vector3(2.35, 0.86, -1.85)
	yaw = 0.0
	player.rotation.y = 0.0
	_show_toast("الحمام. حنفية ومراية وسيراميك.", 3.0)

# ============ السجن ============
func _sentence_years() -> float:
	if police != null and police.level >= 5:
		return 2.0
	if police != null and police.level >= 4:
		return 1.0
	return 0.25

func _bail_cost() -> int:
	return 3000 + 1000 * (police.level if police != null else 1)

func _start_prison() -> void:
	var years := _sentence_years()
	stats["sentence_years"] = years
	_open_story("court_sentence")
	if int(stats["money"]) >= _bail_cost():
		# معاك فلوس: المحامي بيقولك ينفع كفالة
		pass

func _serve_sentence() -> void:
	var years := float(stats.get("sentence_years", 2.0))
	controls_locked = true
	_fade(1.0, 0.8)
	if fade_timer != null:
		fade_timer.start(3.0)
	await get_tree().create_timer(1.1).timeout
	var days_jailed := int(years * 365.0)
	day += days_jailed
	clock_min = 8.0 * 60.0
	# الفلوس: غرامة تسيب الحساب صفر
	var fine := mini(int(stats["money"]), 2500)
	stats["money"] = maxi(0, int(stats["money"]) - fine)
	# الشغل بيروح
	stats["fired"] = true
	stats["job"] = false
	task_index = 0
	# الصحة والحالة
	stats["health"] = maxf(12.0, float(stats["health"]) - 34.0)
	stats["energy"] = maxf(10.0, float(stats["energy"]) - 40.0)
	stats["mood"] = maxf(6.0, float(stats["mood"]) - 28.0)
	# الإيجار
	var rent := 1800 * int(years * 12.0)
	stats["rent_owed"] = int(stats.get("rent_owed", 0)) + rent
	if int(stats["money"]) < rent:
		stats["homeless"] = true
	# الأهل والجيران
	_set_flag("mom_disappointed")
	_set_flag("neighbors_off")
	_set_flag("karim_gone")
	_save()
	_show_toast("مرت " + (ar_num(str(int(years))) + " سنة" if years >= 1 else ar_num("شهر")) + " جوه.", 6.0)
	await get_tree().create_timer(1.6).timeout
	_fade(0.0, 0.7)
	await get_tree().create_timer(0.9).timeout
	controls_locked = false
	if fade_timer != null:
		fade_timer.stop()
	_go_to("home")
	var losses := [
		"الشغل: اترفدت وانت جوه. خلاص، هتدور من الأول.",
		"الفلوس: غرامة " + ar_money(fine) + " جنيه، والحساب فضي.",
		"الإيجار: عليك " + ar_money(rent) + " جنيه متأخرات.",
		"أمك: عرفت. مبقتش تبصلك زي الأول.",
		"الجيران: سمعتك في الحي بقت وحشة، ومش هيسلفوك.",
		"كريم: مش موجود. ومش عايز يعرفك.",
	]
	for i in losses.size():
		await get_tree().create_timer(2.2).timeout
		_show_toast(str(losses[i]), 4.5)
	await get_tree().create_timer(2.0).timeout
	if bool(stats.get("homeless", false)):
		_show_toast("ومعاكش تتطلع إيجار. الشقة اتأجرت لحد تاني — مفيش بيت ترجع له.", 6.0)

# ============ المحضر والمحكمة والسابقة ============
# الدورة: جريمة → شهود → محضر في القسم → ميعاد جلسة → حكم (غرامة أو حبس) → سابقة بتفضل معاك.
# الحساب كله في data/case_file.gd — هنا الشاشة والربط بس.
var court_panel: Control = null
var court_title: Label = null
var court_buttons: Array = []
var court_case: Dictionary = {}
var court_open := false

# كام واحد شاف الجريمة. الكاميرا فوق باب البقالة، الكاشير في النهار، المارّة في الشارع،
# والشرطة كمان لو هي أصلاً باصة عليك.
func _theft_witnesses(crime_id: String) -> int:
	if case_file == null:
		return 0
	var night := _is_night()
	var camera := false
	var cashier := false
	var passers := 0
	var watching: bool = police != null and police.level >= 1
	match crime_id:
		"steal_shop":
			if night:
				# الشارع فاضي بالليل — نص الحالات محدش شاف حاجة
				passers = 0 if _mug_rng.randf() < 0.55 else 1
			else:
				camera = true
				cashier = true
				passers = 1 if _mug_rng.randf() < 0.5 else 0
		"mugging":
			passers = 1
			camera = not night
		"steal_car":
			camera = true
			passers = 1
	return case_file.count_witnesses(camera, cashier, passers, watching)

# بيفتح محضر لو فيه شهود. لو محدش شاف، بيرجع {} ومفيش قضية.
func _file_case(crime_id: String) -> Dictionary:
	if case_file == null:
		return {}
	var c: Dictionary = case_file.open(crime_id, _theft_witnesses(crime_id), day)
	if not c.is_empty():
		_show_toast("في محضر اتفتح عليك: " + String(c["name"]) + ". الجلسة يوم " + ar_num(str(int(c["court_day"]))) + " في المحكمة.", 5.0)
		_log("CASE open crime=%s witnesses=%d court_day=%d" % [crime_id, int(c["witnesses"]), int(c["court_day"])])
		_save()
	return c

func _court_enter() -> void:
	if case_file == null:
		_open_place("court")
		return
	var c: Dictionary = case_file.due(day)
	if c.is_empty():
		var nd: int = case_file.next_court_day()
		if nd > 0:
			_show_toast("المحكمة: معادك يوم " + ar_num(str(nd)) + ". استنى لحد ما ينادوا عليك.", 4.5)
		else:
			_show_toast("المحكمة: مفيش قضية عليك. القاعة فاضية.", 3.5)
		_open_place("court")
		return
	court_case = c
	_open_court_panel()

func _build_court_panel(parent: Control) -> void:
	court_panel = Control.new()
	court_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	court_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	court_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	court_panel.visible = false
	parent.add_child(court_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.04, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	court_panel.add_child(dim)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _panel_style(Color("#1f2318"), 22, Color(0.85, 0.72, 0.35, 0.55)))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = -330
	card.offset_right = 330
	card.offset_top = -430
	card.offset_bottom = -40
	court_panel.add_child(card)
	court_title = _label(card, "", font_b, 17, Color("#f3ecdd"), Vector2(20, 12), Vector2(620, 196))
	court_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	court_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	court_buttons = []
	var y := 216.0
	for id in ["guilty", "defend", "leave"]:
		var b := Button.new()
		if font_b:
			b.add_theme_font_override("font", font_b)
		b.add_theme_font_size_override("font_size", 19)
		b.add_theme_color_override("font_color", Color("#1c2118"))
		b.add_theme_stylebox_override("normal", _panel_style(Color(0.90, 0.86, 0.74, 0.95), 14, Color(1, 1, 1, 0.3)))
		b.add_theme_stylebox_override("pressed", _panel_style(Color(0.72, 0.88, 0.85, 0.98), 14))
		b.add_theme_stylebox_override("hover", _panel_style(Color(0.97, 0.94, 0.87, 0.98), 14))
		b.position = Vector2(20, y)
		b.size = Vector2(620, 50)
		b.pressed.connect(_court_choice.bind(id))
		card.add_child(b)
		court_buttons.append(b)
		y += 56.0

func _open_court_panel() -> void:
	if court_panel == null:
		return
	court_open = true
	controls_locked = true
	move_input = Vector2.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	court_panel.visible = true
	var w := int(court_case["witnesses"])
	var wtxt := "شاهد واحد بس — مش كفاية" if w <= 1 else ar_num(str(w)) + " شهود"
	court_title.text = "المحكمة\n\nقضية: " + String(court_case["name"]) + "\n" + wtxt + "\n" + case_file.record_text() + "\n\nالقاضي بيسألك: إنت واقف قدام المحكمة في " + String(court_case["name"]) + ". تعمل إيه؟"
	court_buttons[0].text = "أقر بالذنب — غرامة مخفّفة"
	court_buttons[1].text = "دافع عن نفسك"
	court_buttons[2].text = "اطلع بره القاعة"

func _court_choice(id: String) -> void:
	if id == "leave":
		court_open = false
		controls_locked = false
		if court_panel:
			court_panel.visible = false
		_show_toast("خرجت من القاعة. القضية لسه مفتوحة، والجلسة مستنياك.", 4.0)
		return
	var v: Dictionary = case_file.verdict(int(court_case["id"]), id, int(stats["money"]))
	if v.is_empty():
		return
	case_file.apply(v)
	court_open = false
	if court_panel:
		court_panel.visible = false
	controls_locked = false
	clock_min += 180.0
	_apply_verdict(v)

func _apply_verdict(v: Dictionary) -> void:
	var bits: Array = [String(v["text"])]
	if bool(v["acquit"]):
		_log("COURT acquit case=%d record=%d" % [int(v["id"]), case_file.record])
		_show_toast("براءة. " + String(v["text"]), 6.0)
		_save()
		return
	var fine := int(v["fine"])
	if fine > 0:
		stats["money"] = maxi(0, int(stats["money"]) - fine)
		bits.append("غرامة " + ar_money(fine) + " جنيه.")
	var days := int(v["days"])
	_log("COURT convict case=%d fine=%d days=%d record=%d" % [int(v["id"]), fine, days, case_file.record])
	_save()
	if days > 0:
		_serve_days(days, bits)
	else:
		stats["mood"] = clampf(float(stats["mood"]) - 8.0, 0.0, 100.0)
		_show_toast(" ".join(bits), 6.0)

# حكم بالحبس: أيام بتعدّي، والسابقة بتفضل. أقصر وأخف من _serve_sentence (سنين).
func _serve_days(n: int, bits: Array) -> void:
	controls_locked = true
	_fade(1.0, 0.8)
	await get_tree().create_timer(1.3).timeout
	day += n
	clock_min = 8.0 * 60.0
	stats["mood"] = clampf(float(stats["mood"]) - float(6 * n), 0.0, 100.0)
	stats["energy"] = clampf(float(stats["energy"]) - float(4 * n), 0.0, 100.0)
	stats["health"] = clampf(float(stats["health"]) - float(2 * n), 0.0, 100.0)
	if n >= 7:
		stats["fired"] = true
		stats["job"] = false
		task_index = 0
		bits.append("والشغل: اترفدت وانت جوه.")
	_save()
	await get_tree().create_timer(1.0).timeout
	_fade(0.0, 0.7)
	await get_tree().create_timer(0.9).timeout
	controls_locked = false
	_show_toast(" ".join(bits) + " حبس " + ar_num(str(n)) + " يوم، وخرجت بسابقة.", 7.0)

func _court_reminder() -> void:
	if case_file == null:
		return
	var c: Dictionary = case_file.due(day)
	if not c.is_empty():
		_show_toast("النهاردة جلسة محكمة — " + String(c["name"]) + ". المحكمة آخر الشارع من ناحية الشرق.", 6.0)
	elif case_file.next_court_day() > 0:
		_show_toast("جلسة المحكمة يوم " + ar_num(str(case_file.next_court_day())) + ".", 4.0)

# عتبة مدخل العمارة: سطح مستوي بين الرصيف وأرضية العمارة، عشان اللاعب يعدّي
# الباب من غير ما يتحشر في شفة الأرضية. مدخل، مش سلم — الشكل مش بيتغيّر.
func _apt_threshold() -> void:
	var body := StaticBody3D.new()
	body.name = "AptThreshold"
	body.position = Vector3(12.0, 0.075, 10.05)
	world.add_child(body)
	var shape := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.0, 0.15, 2.4)
	shape.shape = bx
	body.add_child(shape)
	# البرامب المخفية: الأرقام مأخوذة من قلبات كوليزر العمارة نفسه،
	# فالشكل اللي اللاعب شايفه هو المسار اللي بيمشي عليه.
	for leg in [
		{"x": 12.6, "z0": 13.1, "z1": 18.7, "y0": 0.15, "y1": 3.60, "w": 1.5},
		{"x": 11.4, "z0": 18.7, "z1": 13.1, "y0": 3.60, "y1": 6.60, "w": 1.5},
		{"x": 12.6, "z0": 13.1, "z1": 18.7, "y0": 6.60, "y1": 9.60, "w": 1.5},
		{"x": 11.4, "z0": 18.7, "z1": 13.1, "y0": 9.60, "y1": 12.60, "w": 1.5},
	]:
		var dz: float = float(leg["z1"]) - float(leg["z0"])
		var dy: float = float(leg["y1"]) - float(leg["y0"])
		var run: float = sqrt(dz * dz + dy * dy)
		var rb := StaticBody3D.new()
		rb.name = "AptRamp"
		rb.position = Vector3(float(leg["x"]), (float(leg["y0"]) + float(leg["y1"])) * 0.5 - 0.05, (float(leg["z0"]) + float(leg["z1"])) * 0.5)
		rb.rotation.x = -atan2(dy, dz)
		world.add_child(rb)
		var rs := CollisionShape3D.new()
		var rbox := BoxShape3D.new()
		rbox.size = Vector3(float(leg["w"]), 0.10, run)
		rs.shape = rbox
		rb.add_child(rs)
		# بسطة عند راس القلبة عشان اللاعب يقف وينقل على القلبة اللي بعدها
		# البسطة: القلبة الحقيقية في كوليزر العمارة بتوصل لأعلى نقطة قبل z1 بحوالي 1.7م،
		# فالبسطة لازم تبدأ من هناك بالظبط وإلا بتبقى فيه فتحة اللاعب بيقع فيها.
		var lb := StaticBody3D.new()
		lb.name = "AptLanding"
		lb.position = Vector3(float(leg["x"]), float(leg["y1"]) - 0.05, float(leg["z1"]))
		world.add_child(lb)
		var ls := CollisionShape3D.new()
		var lbox := BoxShape3D.new()
		lbox.size = Vector3(2.9, 0.10, 1.8)
		ls.shape = lbox
		lb.add_child(ls)

# ============ أبواب الجيران ============
# باب بيتفتح بالخبط أو الجرس، والرد على حسب حالة الجار.
func _build_neighbour_doors() -> void:
	if nreq_bank == null:
		nreq_bank = NeighbourBank.new()
		nreq_bank.load_all()
	nreq_rng.randomize()
	var specs := [
		{"id": "nbr1", "x": -6.0, "z": 10.35, "name": "أم صابر", "state": "open"},
		{"id": "nbr2", "x": 18.0, "z": 10.35, "name": "عم فتحي", "state": "busy"},
		{"id": "nbr3", "x": -26.0, "z": 10.35, "name": "أم يوسف", "state": "slow"},
	]
	for sp in specs:
		var d = DoorScript.new()
		d.setup("flat", Vector3(float(sp["x"]), 0.0, float(sp["z"])), PI)
		world.add_child(d)
		doors.append({"id": String(sp["id"]), "node": d, "state": String(sp["state"]),
			"name": String(sp["name"]), "asked": false})

func _door_by_id(id: String) -> Dictionary:
	for d in doors:
		if String(d["id"]) == id:
			return d
	return {}

# خبط أو رن. kind = "knock" | "bell"
func _door_call(id: String, kind: String) -> void:
	var d := _door_by_id(id)
	if d.is_empty():
		return
	var who := String(d["name"])
	var st := String(d["state"])
	_log("DOOR %s %s state=%s" % [id, kind, st])
	if kind == "bell":
		sfx.play_bell()
	else:
		sfx.play_knock()
	await get_tree().create_timer(1.1).timeout
	if st == "busy":
		_show_toast("من جوه: " + who + " مشغول دلوقتي، تعالى بعدين.", 4.0)
		return
	if st == "slow":
		_show_toast("رنيت الجرس... مفيش رد. بتخبط.", 2.0)
		sfx.play_knock()
		await get_tree().create_timer(1.6).timeout
	var node = d["node"]
	if node != null and node.has_method("open"):
		node.open()
	await get_tree().create_timer(0.6).timeout
	_open_nreq_panel(id, who)

func _open_nreq_panel(id: String, who: String) -> void:
	if nreq_panel == null:
		return
	nreq_offer = nreq_bank.pick_five(nreq_rng) if nreq_bank != null else []
	if nreq_offer.is_empty():
		return
	for i in nreq_buttons.size():
		var b: Button = nreq_buttons[i]
		if i < nreq_offer.size():
			b.visible = true
			b.text = String(nreq_offer[i]["text"])
		else:
			b.visible = false
	nreq_title.text = who + " فتحلك الباب. عايز إيه؟"
	nreq_panel.visible = true
	controls_locked = true
	move_input = Vector2.ZERO
	_log("NREQ offer=%d" % nreq_offer.size())

func _nreq_take(i: int) -> void:
	if i < 0 or i >= nreq_offer.size():
		return
	var r: Dictionary = nreq_offer[i]
	my_tasks.append({
		"text": String(r["text"]),
		"reward": int(r["reward"]),
		"minutes": int(r["minutes"]),
		"kind": int(r["kind"]),
		"place": int(r["place"]),
	})
	_show_toast("قبلت الطلب: " + String(r["text"]) + " — مكافأة " + ar_money(int(r["reward"])) + " جنيه.", 5.0)
	_log("NREQ accept idx=%d reward=%d" % [int(r["idx"]), int(r["reward"])])
	_nreq_close()

func _nreq_close() -> void:
	if nreq_panel != null:
		nreq_panel.visible = false
	controls_locked = false
	nreq_offer = []

func _build_nreq_panel(parent: Control) -> void:
	nreq_panel = Control.new()
	nreq_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nreq_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	nreq_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	nreq_panel.visible = false
	parent.add_child(nreq_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.07, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nreq_panel.add_child(dim)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _panel_style(Color("#1b2436"), 22, Color(1, 0.79, 0.25, 0.45)))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = -330
	card.offset_right = 330
	card.offset_top = -470
	card.offset_bottom = -40
	nreq_panel.add_child(card)
	nreq_title = _label(card, "", font_b, 17, Color("#ffc940"), Vector2(20, 12), Vector2(620, 30))
	nreq_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nreq_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	nreq_buttons = []
	var y := 52.0
	for i in 5:
		var b := Button.new()
		if font_b:
			b.add_theme_font_override("font", font_b)
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_color", Color("#12222c"))
		b.add_theme_stylebox_override("normal", _panel_style(Color(0.93, 0.89, 0.81, 0.95), 12, Color(1, 1, 1, 0.3)))
		b.add_theme_stylebox_override("pressed", _panel_style(Color(0.72, 0.88, 0.85, 0.98), 12))
		b.add_theme_stylebox_override("hover", _panel_style(Color(0.97, 0.94, 0.87, 0.98), 12))
		b.position = Vector2(20, y)
		b.size = Vector2(620, 62)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(_nreq_take.bind(i))
		card.add_child(b)
		nreq_buttons.append(b)
		y += 68.0
	var close_b := Button.new()
	close_b.text = "مش دلوقتي"
	if font_b:
		close_b.add_theme_font_override("font", font_b)
	close_b.add_theme_font_size_override("font_size", 16)
	close_b.add_theme_color_override("font_color", Color("#e8eef8"))
	close_b.add_theme_stylebox_override("normal", _panel_style(Color(0.20, 0.24, 0.32, 0.95), 12, Color(1, 1, 1, 0.2)))
	close_b.position = Vector2(20, y + 6)
	close_b.size = Vector2(620, 46)
	close_b.pressed.connect(_nreq_close)
	card.add_child(close_b)

var nreq_title: Label = null

func _garage_day_work() -> void:
	if int(stats.get("garage_work_day", -1)) == day:
		_show_toast("الأسطى سيد: خلاص النهاردة، تعالى بكرة.", 3.5)
		return
	stats["garage_work_day"] = day
	var pay := 120
	stats["money"] = int(stats["money"]) + pay
	stats["energy"] = maxf(0.0, float(stats["energy"]) - 18.0)
	clock_min += 120.0
	_show_toast("اشتغلت مع الأسطى سيد ساعتين. خدت " + ar_money(pay) + " جنيه.", 4.0)
	_save()

func _garage_fix_car() -> void:
	if not bool(stats.get("has_car", false)):
		_show_toast("الأسطى سيد: هات العربية الأول يا معلم.", 3.5)
		return
	var price := 150
	if int(stats["money"]) < price:
		_show_toast("معاكش ١٥٠ جنيه.", 3.2)
		return
	stats["money"] = int(stats["money"]) - price
	if vehicle:
		vehicle.fuel = 1.0
	_show_toast("الأسطى سيد ظبط العربية وغير الزيت. دفعت " + ar_money(price) + " جنيه.", 4.0)
	_save()

func _buy_fuel() -> void:
	var price := 25
	if int(stats["money"]) < price:
		_show_toast("معاكش ٢٥ جنيه للبنزين.", 3.2)
		return
	if vehicle and vehicle.fuel >= 0.98:
		_show_toast("التانك مليان أصلاً.", 3.0)
		return
	stats["money"] = int(stats["money"]) - price
	spent_today += price
	if vehicle:
		vehicle.refuel(1.0)
		car_fuel = 1.0
	_save()
	_show_toast("فوّلت العربية. التانك مليان.", 3.2)

func _buy(item: String, price: int, energy_up: int, mood_up: int) -> void:
	if int(stats["money"]) < price:
		_show_toast("معاكش فلوس كفاية لـ" + item + ". محتاج " + ar_num(str(price)) + " جنيه.", 3.5)
		return
	stats["money"] = int(stats["money"]) - price
	stats["energy"] = min(100.0, float(stats["energy"]) + energy_up)
	stats["mood"] = min(100.0, float(stats["mood"]) + mood_up)
	spent_today += price
	_save()
	_show_toast("اشتريت " + item + " بـ" + ar_num(str(price)) + " جنيه. اتفضل.", 3.5)

func _do_sleep() -> void:
	controls_locked = true
	_fade(1.0, 0.45)
	if fade_timer != null:
		fade_timer.start(3.0)
	await get_tree().create_timer(0.6).timeout
	var slept := 8.0 * 60.0
	clock_min += slept
	while clock_min >= 24.0 * 60.0:
		clock_min -= 24.0 * 60.0
		day += 1
		spent_today = 0
		_id_daily_warning()
		_check_interview_no_show()
		if int(stats.get("installment_left", 0)) > 0:
			var inst := int(stats["installment"])
			stats["money"] = maxi(0, int(stats["money"]) - inst)
			stats["installment_left"] = int(stats["installment_left"]) - 1
			_show_toast("قسط العربية اتخصم: " + ar_money(inst) + " جنيه. فاضل " + ar_num(str(int(stats["installment_left"]))) + " قسط.", 4.5)
			_save()
	stats["energy"] = min(100.0, float(stats["energy"]) + 46.0)
	stats["health"] = min(100.0, float(stats["health"]) + 6.0)
	stats["mood"] = min(100.0, float(stats["mood"]) + 8.0)
	await get_tree().create_timer(0.9).timeout
	await get_tree().create_timer(0.35).timeout
	_fade(0.0, 0.5)
	controls_locked = false
	if fade_timer != null:
		fade_timer.stop()
	_save()
	_show_toast("نمت ٨ ساعات. الطاقة زادت والوقت عدّى.", 3.5)

# ============ شاشة الدرس (المرحلة ١) ============
# المرجع: «الدرس الأول: المتغيرات» — ٣ تابات جوه نفس البانل + شريط مخرجات دايم تحت الكود.
var _hud_hidden: Array = []

func _hud_hide_for_lesson() -> void:
	_hud_hidden = []
	for n in [mission_panel, goal_panel, journey_panel, id_panel, btn_menu_tasks, btn_menu_ach, btn_menu_store]:
		if n != null and is_instance_valid(n):
			_hud_hidden.append([n, n.visible])
			n.visible = false

func _hud_show_after_lesson() -> void:
	for e in _hud_hidden:
		if is_instance_valid(e[0]):
			e[0].visible = bool(e[1])
	_hud_hidden = []

# ============ أماكن المدينة (بيانات مستوردة من مشروع أومر المرجعي) ============
var place_layer: CanvasLayer = null
var place_scr: Control = null
var place_id := ""

func _open_place(id: String) -> void:
	if place_layer != null or controls_locked:
		return
	var pd: Dictionary = PlacesData.get_place(id)
	if pd.is_empty():
		return
	place_id = id
	controls_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	place_layer = CanvasLayer.new()
	place_layer.layer = 6
	add_child(place_layer)
	place_scr = PlacePanel.new()
	place_layer.add_child(place_scr)
	place_scr.build(pd, font_r, font_b, font_m, int(stats.get("money", 0)), float(stats.get("energy", 100.0)), float(stats.get("food", 100.0)))
	place_scr.act.connect(_on_place_act)
	place_scr.closed.connect(_close_place)
	_hud_hide_for_lesson()

func _on_place_act(idx: int) -> void:
	var pd: Dictionary = PlacesData.get_place(place_id)
	var actions: Array = pd.get("actions", [])
	if idx < 0 or idx >= actions.size():
		return
	var a: Dictionary = actions[idx]
	var p: Dictionary = Economy.plan(stats, a)
	if not bool(p["ok"]):
		place_scr.set_status(String(p["reason"]), false)
		return
	Economy.apply_stats(stats, p)
	clock_min += float(p["hours"]) * 60.0
	var xp_res := {}
	if int(p["xp"]) > 0:
		xp_res = Economy.grant_xp(stats, int(p["xp"]))
	# الأفعال الخاصة اللي محتاجة منطق اللعبة
	var extra := ""
	match String(a.get("special", "")):
		"refuel":
			stats["car_fuel"] = 1.0
			extra = " — العربية اتملت بنزين"
		"give_id":
			stats["id_expiry"] = 365
			extra = " — البطاقة اتجددت سنة"
		"course":
			stats["courses"] = int(stats.get("courses", 0)) + 1
			extra = " — كورس جديد (" + ar_num(str(int(stats.get("courses", 1)))) + ")"
	_save()
	_apply_time_of_day(true)
	place_scr.refresh_stats(int(stats.get("money", 0)), float(stats.get("energy", 100.0)), float(stats.get("food", 100.0)))
	var msg := "تم: " + String(a.get("label", "")) + extra
	if int(p["xp"]) > 0:
		msg += " · +" + ar_num(str(int(xp_res.get("gained", 0)))) + " خبرة"
		if int(xp_res.get("levels", 0)) > 0:
			msg += " · ترقية للمستوى " + ar_num(str(int(xp_res.get("level", 1))))
	place_scr.set_status(msg, true)
	_show_toast(msg, 3.5)

func _close_place() -> void:
	if place_layer != null:
		place_layer.queue_free()
		place_layer = null
	place_scr = null
	place_id = ""
	_hud_show_after_lesson()
	controls_locked = false

func _build_civic_places() -> void:
	# ٣ مباني خدمية في الصف الجنوبي بعد آخر شركة (١٢٠) — أماكن جديدة من المرجع
	var plaster := _street_surface(load("res://assets/street/plaster.png"), 0.50, 0.9)
	var glass := _texmat(load("res://assets/street/glass.png"), Color.WHITE, 1.0, 0.09, 0.35)
	var shop_glass := StandardMaterial3D.new()
	shop_glass.albedo_color = Color(0.80, 0.88, 0.94)
	shop_glass.roughness = 0.10
	shop_glass.metallic = 0.22
	shop_glass.metallic_specular = 0.7
	for c in [
		{"name": "المستشفى", "en": "HOSPITAL", "col": "#2f9d6a", "x": 132.0},
		{"name": "الجامعة", "en": "UNIVERSITY", "col": "#8a5ad0", "x": 144.0},
		{"name": "المحكمة", "en": "COURT", "col": "#b0873a", "x": 156.0},
	]:
		_build_company_facade(c, Vector3(float(c["x"]), 1.1, 10.60), PI, plaster, glass, shop_glass)

# ============ شاشة الراتب (كشف الراتب) ============
var salary_layer: CanvasLayer = null
var salary_scr: Control = null

func _payday_day() -> int:
	# يوم القبض: كل ٢٨ يوم لعب، وأول قبض يوم ٢٨
	var base := maxi(salary_day, 1)
	var p := int(ceil(float(base) / 28.0)) * 28
	if p < base:
		p += 28
	return p

func _salary_breakdown() -> Array:
	# كل سطر بيجمع على اللي بعده بالجنيه: أساسي + بدلات = إجمالي، إجمالي − خصم = الصافي
	var net := int(stats.get("salary", 0))
	var travel := int(round(net * 0.10))
	var house := int(round(net * 0.15))
	var ded := int(round(net * 0.10))
	var base := net + ded - travel - house
	var gross := base + travel + house
	return [
		{"label": "الراتب الأساسي", "value": ar_money(base) + " ج", "col": Color("#e8f1ff")},
		{"label": "بدل مواصلات", "value": ar_money(travel) + " ج", "col": Color("#a9ffcb")},
		{"label": "بدل سكن", "value": ar_money(house) + " ج", "col": Color("#a9ffcb")},
		{"label": "الإجمالي", "value": ar_money(gross) + " ج", "col": Color("#e8f1ff")},
		{"label": "خصم تأمين وضرائب", "value": "-" + ar_money(ded) + " ج", "col": Color("#ff8a8a")},
		{"label": "الصافي", "value": ar_money(net) + " ج", "col": Color("#ffc940")},
	]

const SPEC_TITLES := {
	"data": "Data Analyst", "front": "Frontend Developer", "back": "Backend Developer",
	"mobile": "Mobile Developer", "ai": "AI Engineer", "sec": "Security Engineer",
	"games": "Game Developer", "ux": "UI/UX Designer", "auto": "Automation Engineer",
	"db": "Database Engineer",
}

func _spec_title() -> String:
	return String(SPEC_TITLES.get(String(stats.get("spec", "data")), "Developer"))

func _salary_data() -> Dictionary:
	var sal := int(stats.get("salary", 0))
	var pd := _payday_day()
	var can := day >= pd
	var left := maxi(pd - day, 0)
	var status := "القبض الجاي يوم " + ar_num(str(pd)) + " — باقي " + ar_num(str(left)) + " يوم"
	if can:
		status = "راتبك جاهز — اقبضه دلوقتي"
	return {
		"company": String(stats.get("job_company_name", "TechNova")),
		"title": _spec_title(),
		"salary": ar_money(sal) + " ج.م",
		"month": "الشهر " + ar_num(str(int(ceil(float(day) / 28.0)))),
		"rows": _salary_breakdown(),
		"status": status,
		"can_claim": can,
		"claim_label": ("استلم " + ar_money(sal) + " ج") if can else ("باقي " + ar_num(str(left)) + " يوم"),
	}

func _open_salary() -> void:
	if salary_layer != null or controls_locked:
		return
	if int(stats.get("salary", 0)) <= 0:
		_show_toast("لسه مفيش شغل — قدّم على شركة الأول وبعدها كشف الراتب يفتح.", 3.5)
		return
	controls_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	salary_layer = CanvasLayer.new()
	salary_layer.layer = 6
	add_child(salary_layer)
	salary_scr = SalaryScreen.new()
	salary_layer.add_child(salary_scr)
	salary_scr.build(_salary_data(), font_r, font_b, font_m)
	salary_scr.closed.connect(_close_salary)
	salary_scr.claimed.connect(_on_salary_claim)
	_hud_hide_for_lesson()

func _on_salary_claim() -> void:
	var pd := _payday_day()
	if day < pd:
		return
	var sal := int(stats.get("salary", 0))
	stats["money"] = int(stats["money"]) + sal
	salary_day = day + 1
	_save()
	_play_sfx("success")
	_show_toast("قبضت " + ar_money(sal) + " جنيه. مبروك.", 3.0)
	if salary_scr != null:
		var d := _salary_data()
		salary_scr.set_status(String(d["status"]), false)

func _close_salary() -> void:
	if salary_layer != null:
		salary_layer.queue_free()
		salary_layer = null
	salary_scr = null
	_hud_show_after_lesson()
	controls_locked = false

func _open_work() -> void:
	if work_layer:
		return
	controls_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	run_ok = false
	work_layer = CanvasLayer.new()
	work_layer.layer = 5
	add_child(work_layer)
	lesson_scr = LessonScreen.new()
	work_layer.add_child(lesson_scr)
	var bdl := Lessons.bundle(lesson_idx)
	lesson_open_id = String(bdl["lesson"].get("id", "vars"))
	lesson_scr.build(bdl["lesson"], Lessons.course(), lesson_done, font_r, font_b, font_m, bdl["quiz"], bdl["project"])
	lesson_scr.quiz_passed.connect(_on_quiz_passed)
	lesson_scr.project_submitted.connect(_on_project_submitted)
	lesson_scr.closed.connect(_close_work)
	lesson_scr.submitted.connect(_on_lesson_submitted)
	editor = lesson_scr.editor
	_hud_hide_for_lesson()
	_work_refresh()

func _on_quiz_passed(score: int) -> void:
	stats["quiz_" + lesson_open_id] = score
	stats["money"] = int(stats["money"]) + 100
	xp += 60
	_save()
	_show_toast("الاختبار عدّى — " + ar_num(str(score)) + " من ٥ · +١٠٠ جنيه و +٦٠ خبرة", 4.0)

func _on_project_submitted(ok: bool, reward: int, gain: int) -> void:
	if not ok:
		return
	var arr: Array = stats.get("projects", [])
	for p in arr:
		if String((p as Dictionary).get("id", "")) == "card":
			return
	var code_txt := ""
	if lesson_scr != null and lesson_scr.editor != null:
		code_txt = lesson_scr.editor.text.substr(0, 300)
	arr.append({
		"id": "card",
		"title": "بطاقة تعريف",
		"day": day,
		"date": "اليوم " + ar_num(str(day)),
		"result": "مطابق ١٠٠٪",
		"code": code_txt,
	})
	stats["projects"] = arr
	stats["money"] = int(stats["money"]) + reward
	xp += gain
	_save()
	_show_toast("المشروع اتسجل في الـCV — +" + ar_money(reward) + " جنيه و +" + ar_num(str(gain)) + " خبرة", 4.0)

func _on_lesson_submitted(ok: bool, reward: int, gain: int) -> void:
	if not ok:
		return
	lesson_done[mini(lesson_idx + 1, 5)] = true
	stats["today_lessons"] = int(stats.get("today_lessons", 0)) + 1
	stats["money"] = int(stats["money"]) + reward
	xp += gain
	var nxt := lesson_idx < Lessons.count() - 1
	if nxt and BuildFlags.trial():
		nxt = false
		_show_toast("ده آخر درس في النسخة التجريبية — باقي الدروس في النسخة الكاملة.", 5.0)
	elif nxt:
		lesson_idx += 1
	_save()
	var tail := ""
	if nxt:
		tail = " الدرس اللي بعده فتح: " + String(Lessons.bundle(lesson_idx)["lesson"].get("title", ""))
	_show_toast("الدرس اتحفظ في الـCV — +" + ar_money(reward) + " جنيه و +" + ar_num(str(gain)) + " خبرة." + tail, 4.5)

# لف النص بعرض البكسل الحقيقي للخط — سطور طبيعية من غير كسر جملة في نصها
func _wrap_by_width(txt: String, max_px: float, f: Font, size: int) -> Array:
	var out: Array = []
	if f == null:
		return [txt]
	var cur := ""
	for wd in txt.split(" "):
		var attempt := wd if cur == "" else cur + " " + wd
		if cur != "" and f.get_string_size(attempt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_px:
			out.append(cur)
			cur = wd
		else:
			cur = attempt
	if cur != "":
		out.append(cur)
	return out

func _work_refresh() -> void:
	if lesson_scr != null:
		lesson_scr.refresh()

func _run_code() -> void:
	if lesson_scr != null:
		lesson_scr.do_run()

func _submit() -> void:
	if lesson_scr != null:
		lesson_scr.do_submit()

func _save() -> void:
	if case_file != null:
		stats["record"] = case_file.record
		stats["cases"] = case_file.cases
	SaveSystem.save_state({
		"money": int(stats["money"]),
		"xp": xp,
		"day": day,
		"clock": clock_min,
		"energy": int(stats["energy"]),
		"health": int(stats["health"]),
		"mood": int(stats["mood"]),
		"task_index": task_index,
		"spent_today": spent_today,
		"graphics": graphics_quality,
		"has_car": bool(stats.get("has_car", false)),
		"license": bool(stats.get("license", false)),
		"car_license": bool(stats.get("car_license", false)),
		"insurance": bool(stats.get("insurance", false)),
		"car_name": str(stats.get("car_name", "")),
		"car_kind": str(stats.get("car_kind", "corolla")),
		"flags": stats.get("flags", {}),
		"night_day": int(stats.get("night_day", 0)),
		"installment": int(stats.get("installment", 0)),
		"installment_left": int(stats.get("installment_left", 0)),
		"salary_day": salary_day,
		"car_fuel": car_fuel,
		"id_expiry": int(stats.get("id_expiry", 0)),
		"id_no": str(stats.get("id_no", "")),
		"car_x": car_pos.x,
		"car_z": car_pos.z,
		"sub_until_day": int(stats.get("sub_until_day", 0)),
		"sub_claim_day": int(stats.get("sub_claim_day", -1)),
		"perf_points": int(stats.get("perf_points", 0)),
		"award_day": int(stats.get("award_day", 0)),
		"awards": int(stats.get("awards", 0)),
		"home_tier": int(stats.get("home_tier", 0)),
		"lesson_idx": lesson_idx,
		"record": int(stats.get("record", 0)),
		"cases": stats.get("cases", []),
	})

func _load() -> void:
	var s: Dictionary = SaveSystem.load_state()
	if s.is_empty():
		return
	stats["money"] = int(s.get("money", 2500))
	xp = int(s.get("xp", 0))
	day = int(s.get("day", 1))
	clock_min = float(s.get("clock", 480.0))
	stats["energy"] = int(s.get("energy", 62))
	stats["health"] = int(s.get("health", 84))
	stats["mood"] = int(s.get("mood", 70))
	task_index = int(s.get("task_index", 0))
	lesson_idx = clampi(int(s.get("lesson_idx", 0)), 0, 2)
	spent_today = int(s.get("spent_today", 0))
	graphics_quality = clampi(int(s.get("graphics", 1)), 0, 2)
	stats["has_car"] = bool(s.get("has_car", false))
	stats["license"] = bool(s.get("license", false))
	stats["car_license"] = bool(s.get("car_license", false))
	stats["insurance"] = bool(s.get("insurance", false))
	stats["car_name"] = str(s.get("car_name", ""))
	stats["car_kind"] = str(s.get("car_kind", "corolla"))
	stats["flags"] = s.get("flags", {})
	stats["night_day"] = int(s.get("night_day", 0))
	stats["installment"] = int(s.get("installment", 0))
	stats["installment_left"] = int(s.get("installment_left", 0))
	salary_day = int(s.get("salary_day", 0))
	car_fuel = clampf(float(s.get("car_fuel", 1.0)), 0.0, 1.0)
	car_pos = Vector3(float(s.get("car_x", 6.50)), 0.34, float(s.get("car_z", 1.35)))
	stats["id_expiry"] = int(s.get("id_expiry", 0))
	stats["id_no"] = str(s.get("id_no", ""))
	# كانت بتتحفظ في _save() ومش بتترجّع هنا → الاشتراك والجوايز كانوا بيضيعوا بعد إعادة التشغيل
	stats["sub_until_day"] = int(s.get("sub_until_day", 0))
	stats["sub_claim_day"] = int(s.get("sub_claim_day", -1))
	stats["perf_points"] = int(s.get("perf_points", 0))
	stats["award_day"] = int(s.get("award_day", 0))
	stats["awards"] = int(s.get("awards", 0))
	stats["home_tier"] = int(s.get("home_tier", 0))
	stats["record"] = int(s.get("record", 0))
	stats["cases"] = s.get("cases", [])
	if case_file != null:
		case_file.record = int(stats["record"])
		case_file.cases = Array(stats["cases"])

# بعد التسليم: التاسك اللي بعده بيفتح لوحده على طول
func _next_task() -> void:
	if work_popup != null:
		work_popup.visible = false
	_close_work()
	if task_index < Tasks.count():
		_open_work()
	else:
		_show_toast("خلّصت كل المهام المتاحة دلوقتي.", 3.5)

func _close_work() -> void:
	if work_popup != null:
		work_popup.visible = false
	if work_layer:
		work_layer.queue_free()
		work_layer = null
	lesson_scr = null
	editor = null
	_hud_show_after_lesson()
	controls_locked = false

# ============ autopilot للتصوير ============
func _setup_autopilot() -> void:
	DirAccess.make_dir_recursive_absolute("/downloads/shots")
	ap_steps = [
		{"t": 0.6, "do": "look", "yaw": 0.72, "pitch": -0.05},
		{"t": 0.8, "do": "walkto", "p": Vector3(1.15, 0, 1.15), "stop": 0.4},
		{"t": 2.0, "do": "look", "yaw": 0.45, "pitch": -0.04},
		{"t": 3.0, "do": "look", "yaw": 1.05, "pitch": -0.05},
		{"t": 4.0, "do": "shot", "p": "/downloads/shots/01-room.png"},
		{"t": 4.3, "do": "look", "yaw": 1.62, "pitch": -0.12},
		{"t": 4.5, "do": "walkto", "p": Vector3(-0.2, 0, 0.85), "stop": 0.5},
		{"t": 6.2, "do": "shot", "p": "/downloads/shots/02-bed.png"},
		{"t": 2.6, "do": "tp", "p": Vector3(0.0, 0.86, 0.3)},
		{"t": 3.6, "do": "shot", "p": "/downloads/shots/00-skip.png"},
		{"t": 4.2, "do": "tpoff"},
		{"t": 4.5, "do": "look", "yaw": 0.0, "pitch": -0.02},
		{"t": 6.5, "do": "act", "a": "bed"},
		{"t": 8.4, "do": "shot", "p": "/downloads/shots/03-slept.png"},
		{"t": 8.7, "do": "look", "yaw": -1.55, "pitch": -0.06},
		{"t": 8.9, "do": "walkto", "p": Vector3(0.9, 0, 0.55), "stop": 0.5},
		{"t": 10.6, "do": "shot", "p": "/downloads/shots/04-desk.png"},
		{"t": 10.9, "do": "act", "a": "computer"},
		{"t": 12.0, "do": "shot", "p": "/downloads/shots/05-work.png"},
		{"t": 12.3, "do": "setcode"},
		{"t": 12.6, "do": "run"},
		{"t": 13.8, "do": "shot", "p": "/downloads/shots/06-run.png"},
		{"t": 14.1, "do": "submit"},
		{"t": 15.4, "do": "shot", "p": "/downloads/shots/07-reward.png"},
		{"t": 15.6, "do": "close"},
		{"t": 15.7, "do": "look", "yaw": 3.05, "pitch": -0.04},
		{"t": 15.9, "do": "walkto", "p": Vector3(1.6, 0, 1.55), "stop": 0.5},
		{"t": 17.3, "do": "act", "a": "door"},
		{"t": 19.2, "do": "shot", "p": "/downloads/shots/08-street.png"},
		{"t": 19.5, "do": "look", "yaw": -1.23, "pitch": -0.02},
		{"t": 20.4, "do": "shot", "p": "/downloads/shots/09-street-look.png"},
		{"t": 20.7, "do": "walkto", "p": Vector3(3.5, 0, -1.4), "stop": 0.6},
		{"t": 22.6, "do": "look", "yaw": 0.0, "pitch": -0.05},
		{"t": 23.2, "do": "act", "a": "tech_door"},
		{"t": 24.6, "do": "shot", "p": "/downloads/shots/10-office.png"},
		{"t": 25.0, "do": "look", "yaw": 0.58, "pitch": -0.03},
		{"t": 25.3, "do": "walkto", "p": Vector3(-2.6, 0, 0.6), "stop": 0.55},
		{"t": 25.6, "do": "look", "yaw": -0.59, "pitch": 0.06},
		{"t": 25.9, "do": "walkto", "p": Vector3(0.2, 0, 2.6), "stop": 0.5},
		{"t": 27.0, "do": "shot", "p": "/downloads/shots/11-sign-a.png"},
		{"t": 27.2, "do": "look", "yaw": 0.26, "pitch": 0.22},
		{"t": 27.4, "do": "walkto", "p": Vector3(5.6, 0, -3.4), "stop": 0.5},
		{"t": 28.2, "do": "shot", "p": "/downloads/shots/11-sign-b.png"},
		{"t": 27.4, "do": "shot", "p": "/downloads/shots/11-desk.png"},
		{"t": 29.6, "do": "act", "a": "work_pc"},
		{"t": 30.6, "do": "shot", "p": "/downloads/shots/12-work.png"},
		{"t": 31.4, "do": "close"},
		{"t": 31.6, "do": "act", "a": "office_exit"},
		{"t": 33.0, "do": "look", "yaw": -1.5, "pitch": -0.02},
		{"t": 33.2, "do": "walkto", "p": Vector3(10.9, 0, -1.4), "stop": 0.6},
		{"t": 38.4, "do": "look", "yaw": 0.0, "pitch": -0.05},
		{"t": 38.8, "do": "act", "a": "shop_door"},
		{"t": 40.2, "do": "shot", "p": "/downloads/shots/13-shop.png"},
		{"t": 40.5, "do": "look", "yaw": 0.49, "pitch": -0.05},
		{"t": 40.8, "do": "walkto", "p": Vector3(-2.25, 0, -0.4), "stop": 0.7},
		{"t": 42.6, "do": "shot", "p": "/downloads/shots/14-shelf.png"},
		{"t": 42.9, "do": "act", "a": "buy_food"},
		{"t": 43.4, "do": "shot", "p": "/downloads/shots/15-buy.png"},
		{"t": 45.0, "do": "quit"},
	]

func _run_autopilot(delta: float) -> void:
	ap_t += delta
	if ap_walk_to != null:
		var to: Vector3 = ap_walk_to - player.global_position
		to.y = 0.0
		if to.length() < ap_stop:
			move_input = Vector2.ZERO
			ap_walk_to = null
		else:
			var d := to.normalized()
			var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
			var right := Vector3(cos(yaw), 0.0, -sin(yaw))
			move_input = Vector2(d.dot(right), -d.dot(fwd))
	while ap_i < ap_steps.size() and ap_t >= float(ap_steps[ap_i]["t"]):
		var s: Dictionary = ap_steps[ap_i]
		ap_i += 1
		match s["do"]:
			"look":
				ap_yaw_target = s["yaw"]
				ap_pitch_target = s["pitch"]
			"walkto":
				ap_walk_to = s["p"]
				ap_stop = float(s["stop"])
			"mapcam":
				if ceil_mi:
					ceil_mi.visible = false
				map_cam = Camera3D.new()
				map_cam.position = Vector3(0.0, 8.6, 0.25)
				map_cam.rotation_degrees = Vector3(-90, 0, 0)
				map_cam.fov = 62
				add_child(map_cam)
				map_cam.current = true
			"mapcamoff":
				if map_cam:
					map_cam.queue_free()
					map_cam = null
				if ceil_mi:
					ceil_mi.visible = true
				cam.current = true
			"tp":
				map_view = true
				if ceil_mi:
					ceil_mi.visible = false
				player.position = s["p"]
			"tpoff":
				map_view = false
				if ceil_mi:
					ceil_mi.visible = true
			"act":
				near_target = {"id": s["a"], "label": ""}
				_interact()
			"shot":
				_take_shot(s["p"])
			"close":
				_close_work()
			"setcode":
				if editor:
					editor.text = "for i in range(1, 6):\n    print(i)\n"
			"run":
				_run_code()
			"submit":
				_submit()
			"quit":
				get_tree().quit()

func _take_shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("shot: ", path)

# ===== واجهة المرجع (ديسمبر ٢٠٢٦): كارت لاعب، صف العملة فوق يمين، عمود شمال، جويستيك، زرار جري =====
var hud_v2_card: Panel
var hud_v2_pbar: Control
var lbl_gems: Label
var lbl_money_v2: Label
var hud_v2_food_lbl: Label
var hud_v2_food_bar: Control
var hud_v2_energy_lbl: Label
var hud_v2_energy_bar: Control
var btn_menu_tasks: Button
var btn_menu_ach: Button
var btn_menu_store: Button
var btn_run: Button

func _hud_v2() -> void:
	var root: Control = hud_root
	if root == null:
		return
	# ١) شيل البانلات القديمة اللي على اليمين والشمال (المرجع مفيهاش)
	# بانل المهمة الحالية: تحت كارت اللاعب على الشمال زي المرجع
	if mission_panel != null:
		mission_panel.anchor_left = 0.0
		mission_panel.anchor_right = 0.0
		mission_panel.offset_left = 20
		mission_panel.offset_right = 336
		mission_panel.offset_top = 116
		mission_panel.offset_bottom = 148
		mission_panel.visible = true
		var ms := _panel_style(Color(0.10, 0.14, 0.24, 0.55), 14, Color(1, 1, 1, 0.10))
		mission_panel.add_theme_stylebox_override("panel", ms)
		mission_expanded = false
		_apply_mission_layout()
	for n in [goal_panel, id_panel, journey_panel, gfx_panel, fps_panel, btn_gfx, perf_big, btn_store]:
		if n != null and is_instance_valid(n):
			n.visible = false
	_apply_fps_visible()
	for n in [lbl_date, lbl_clock, lbl_wanted, lbl_journey]:
		if n != null and is_instance_valid(n):
			n.visible = false
	for ch in root.get_children():
		if ch is Panel and ch.get_anchor(SIDE_LEFT) > 0.5 and ch.get_anchor(SIDE_TOP) < 0.5 and ch.size.x > 200.0:
			ch.visible = false
		if ch is VBoxContainer:
			ch.visible = false
		elif ch is Button and ch.get_anchor(SIDE_LEFT) > 0.5 and ch.get_anchor(SIDE_TOP) > 0.5 and ch != btn_run:
			ch.visible = false
		elif ch is Panel and ch.get_anchor(SIDE_LEFT) > 0.5 and ch.get_anchor(SIDE_TOP) > 0.5 and ch.size.x < 220.0:
			ch.visible = false
	if btn_store != null:
		btn_store.visible = false

	# ٢) كارت اللاعب: أفاتار مربع مدوّر + الاسم + المستوى + شريط ٠/١٠٠
	var card: Panel = hud_root.get_child(0)
	if card != null:
		for ch in card.get_children():
			ch.visible = false
		card.offset_left = 20
		card.offset_top = 18
		card.offset_right = 420
		card.offset_bottom = 108
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cs2 := _panel_style(Color(0.10, 0.14, 0.24, 0.92), 26, Color(1, 1, 1, 0.10))
		cs2.shadow_color = Color(0, 0, 0, 0.35)
		cs2.shadow_size = 16
		cs2.shadow_offset = Vector2(0, 5)
		card.add_theme_stylebox_override("panel", cs2)
		# الأفاتار
		var av_box := Panel.new()
		var avs := _panel_style(Color(0.16, 0.20, 0.30, 1.0), 20, Color("#5b7cfa"))
		avs.border_width_left = 3
		avs.border_width_top = 3
		avs.border_width_right = 3
		avs.border_width_bottom = 3
		av_box.add_theme_stylebox_override("panel", avs)
		av_box.position = Vector2(10, 12)
		av_box.size = Vector2(84, 84)
		av_box.clip_contents = true
		av_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(av_box)
		var av := TextureRect.new()
		av.texture = load("res://assets/ui/player_avatar.png")
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		av.position = Vector2(3, 3)
		av.size = Vector2(78, 78)
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av_box.add_child(av)
		# الاسم
		var nm := _label(card, "Omar Hani", font_b, 26, Color("#ffffff"), Vector2(106, 6), Vector2(320, 32))
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nm.text_direction = Control.TEXT_DIRECTION_LTR
		nm.name = "v2_name"
		# المستوى
		var lv := _label(card, "Level 1", font_m, 18, Color("#c8d4ea"), Vector2(106, 40), Vector2(320, 22))
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lv.text_direction = Control.TEXT_DIRECTION_LTR
		lv.name = "v2_level"
		var st := _label(card, "★", font_b, 20, Color("#f0c674"), Vector2(80, 38), Vector2(26, 24))
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# شريط التقدم + النص
		hud_v2_pbar = Control.new()
		hud_v2_pbar.set_script(load("res://scripts/hud_bar.gd"))
		hud_v2_pbar.position = Vector2(108, 66)
		hud_v2_pbar.size = Vector2(296, 16)
		hud_v2_pbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(hud_v2_pbar)
		hud_v2_pbar.setup(Color("#57c15a"), Color("#8de08f"))
		hud_v2_pbar.set_ratio(0.02)
		var ptxt := _label(card, "0 / 100", font_b, 13, Color("#ffffff"), Vector2(108, 64), Vector2(296, 18), true, HORIZONTAL_ALIGNMENT_CENTER)
		ptxt.text_direction = Control.TEXT_DIRECTION_LTR
		ptxt.name = "v2_ptxt"

	# ٣) فوق يمين: مال + جواهر + كأس + ترس + إيقاف
	var row := Control.new()
	row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.offset_left = -884
	row.offset_right = -18
	row.offset_top = 18
	row.offset_bottom = 104
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.add_child(row)

	var money_pill := Panel.new()
	var mps := _panel_style(Color(0.10, 0.14, 0.24, 0.92), 24, Color(1, 1, 1, 0.10))
	money_pill.add_theme_stylebox_override("panel", mps)
	money_pill.position = Vector2(0, 8)
	money_pill.size = Vector2(150, 62)
	money_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(money_pill)
	var cash_ic := Control.new()
	cash_ic.set_script(load("res://scripts/hud_icon.gd"))
	cash_ic.position = Vector2(10, 16)
	cash_ic.size = Vector2(32, 32)
	cash_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	money_pill.add_child(cash_ic)
	cash_ic.setup("money", Color("#7ddc6a"))
	if lbl_money != null:
		lbl_money.get_parent().remove_child(lbl_money)
		lbl_money.reparent(money_pill)
		lbl_money.position = Vector2(46, 12)
		lbl_money.size = Vector2(124, 38)
		lbl_money.add_theme_font_size_override("font_size", 22)
		lbl_money.add_theme_color_override("font_color", Color("#ffffff"))
		lbl_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_money.text_direction = Control.TEXT_DIRECTION_LTR
		lbl_money.visible = true

	lbl_money_v2 = _label(money_pill, "0", font_b, 17, Color("#ffffff"), Vector2(40, 12), Vector2(64, 38), true, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_money_v2.text_direction = Control.TEXT_DIRECTION_LTR
	lbl_money_v2.text = ar_money(int(stats["money"])) if stats.has("money") else "0"

	var gems_pill := Panel.new()
	gems_pill.add_theme_stylebox_override("panel", mps)
	gems_pill.position = Vector2(158, 8)
	gems_pill.size = Vector2(104, 62)
	gems_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gems_pill)
	var gem_ic := Control.new()
	gem_ic.set_script(load("res://scripts/hud_icon.gd"))
	gem_ic.position = Vector2(10, 16)
	gem_ic.size = Vector2(32, 32)
	gem_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gems_pill.add_child(gem_ic)
	gem_ic.setup("money", Color("#c07be8"))
	lbl_gems = _label(gems_pill, "0", font_b, 20, Color("#ffffff"), Vector2(42, 12), Vector2(56, 38), true, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_gems.text_direction = Control.TEXT_DIRECTION_LTR

	# طعام + طاقة في النص (زي المرجع السادس)
	var food_pill := Panel.new()
	food_pill.add_theme_stylebox_override("panel", mps)
	food_pill.position = Vector2(270, 8)
	food_pill.size = Vector2(140, 62)
	food_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(food_pill)
	var fi := Control.new()
	fi.set_script(load("res://scripts/hud_icon.gd"))
	fi.position = Vector2(8, 14)
	fi.size = Vector2(34, 34)
	fi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	food_pill.add_child(fi)
	fi.setup("eat", Color("#f0a03c"))
	var ft := _label(food_pill, "أكل وشرب", font_b, 12, Color("#dfe6f2"), Vector2(38, 5), Vector2(62, 18))
	ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud_v2_food_lbl = _label(food_pill, "0 / 100", font_b, 12, Color("#ffffff"), Vector2(104, 5), Vector2(46, 18), true, HORIZONTAL_ALIGNMENT_RIGHT)
	hud_v2_food_bar = Control.new()
	hud_v2_food_bar.set_script(load("res://scripts/hud_bar.gd"))
	hud_v2_food_bar.position = Vector2(38, 32)
	hud_v2_food_bar.size = Vector2(98, 11)
	hud_v2_food_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	food_pill.add_child(hud_v2_food_bar)
	hud_v2_food_bar.setup(Color("#e8912f"), Color("#f6c27a"))
	hud_v2_food_lbl.text_direction = Control.TEXT_DIRECTION_LTR

	var en_pill := Panel.new()
	en_pill.add_theme_stylebox_override("panel", mps)
	en_pill.position = Vector2(458, 8)
	en_pill.size = Vector2(140, 62)
	en_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(en_pill)
	var ei := Control.new()
	ei.set_script(load("res://scripts/hud_icon.gd"))
	ei.position = Vector2(8, 14)
	ei.size = Vector2(34, 34)
	ei.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en_pill.add_child(ei)
	ei.setup("energy", Color("#4aa8ff"))
	var et := _label(en_pill, "طاقة", font_b, 12, Color("#dfe6f2"), Vector2(38, 5), Vector2(46, 18))
	et.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud_v2_energy_lbl = _label(en_pill, "0 / 100", font_b, 12, Color("#ffffff"), Vector2(84, 5), Vector2(52, 18), true, HORIZONTAL_ALIGNMENT_RIGHT)
	hud_v2_energy_bar = Control.new()
	hud_v2_energy_bar.set_script(load("res://scripts/hud_bar.gd"))
	hud_v2_energy_bar.position = Vector2(38, 32)
	hud_v2_energy_bar.size = Vector2(98, 11)
	hud_v2_energy_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en_pill.add_child(hud_v2_energy_bar)
	hud_v2_energy_bar.setup(Color("#3f8ee0"), Color("#7fc0ff"))
	hud_v2_energy_lbl.text_direction = Control.TEXT_DIRECTION_LTR

	# زراير ➕
	var plus_x := [110.0, 222.0, 414.0, 602.0]
	for px in plus_x:
		var pb2 := Button.new()
		var pbs2 := _panel_style(Color(0.16, 0.52, 0.24, 0.95), 17, Color(0.4, 0.9, 0.5, 0.45))
		pb2.add_theme_stylebox_override("normal", pbs2)
		pb2.add_theme_stylebox_override("hover", pbs2)
		pb2.add_theme_stylebox_override("pressed", pbs2)
		pb2.position = Vector2(float(px), 18)
		pb2.size = Vector2(34, 34)
		row.add_child(pb2)
		var ph := ColorRect.new()
		ph.color = Color(1, 1, 1, 0.95)
		ph.position = Vector2(9, 16)
		ph.size = Vector2(18, 4)
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pb2.add_child(ph)
		var pv := ColorRect.new()
		pv.color = Color(1, 1, 1, 0.95)
		pv.position = Vector2(16, 9)
		pv.size = Vector2(4, 18)
		pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pb2.add_child(pv)

	var rbtn_x := 668.0
	for spec in [["trophy", 0], ["gear", 1], ["pause", 2]]:
		var b := Button.new()
		var bs := _panel_style(Color(0.10, 0.14, 0.24, 0.92), 26, Color(1, 1, 1, 0.10))
		b.add_theme_stylebox_override("normal", bs)
		b.add_theme_stylebox_override("hover", bs)
		b.add_theme_stylebox_override("pressed", bs)
		b.position = Vector2(rbtn_x, 8)
		b.size = Vector2(58, 58)
		row.add_child(b)
		if String(spec[0]) == "gear":
			var gr := Control.new()
			gr.set_script(load("res://scripts/hud_gear.gd"))
			gr.position = Vector2(11, 11)
			gr.size = Vector2(36, 36)
			gr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(gr)
		elif String(spec[0]) == "pause":
			for pi in 2:
				var pb := ColorRect.new()
				pb.color = Color(1, 1, 1, 0.92)
				pb.position = Vector2(19 + pi * 16, 17)
				pb.size = Vector2(8, 28)
				pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(pb)
		else:
			var ti := Control.new()
			ti.set_script(load("res://scripts/hud_icon.gd"))
			ti.position = Vector2(15, 13)
			ti.size = Vector2(32, 32)
			ti.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(ti)
			ti.setup("trophy", Color("#f0c674"))
		rbtn_x += 66.0
		match int(spec[1]):
			1:
				b.pressed.connect(_hud_v2_settings)
			2:
				b.pressed.connect(_hud_v2_pause)
			0:
				b.pressed.connect(_hud_v2_ach)

	# ٤) عمود شمال: المهام / الإنجازات / المتجر
	var col := Control.new()
	col.position = Vector2(20, 392)
	col.size = Vector2(112, 340)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.add_child(col)
	btn_menu_tasks = _hud_v2_side_btn(col, 0, "quest", Color("#e8a13c"), "المهام", _hud_v2_tasks)
	btn_menu_ach = _hud_v2_side_btn(col, 1, "trophy", Color("#e8c34c"), "الإنجازات", _hud_v2_ach)
	btn_menu_store = _hud_v2_side_btn(col, 2, "bag", Color("#6fb4e8"), "المتجر", _hud_v2_store)

	# ٥) زرار الجري تحت يمين
	btn_run = Button.new()
	var rs := _panel_style(Color(0.10, 0.14, 0.24, 0.55), 60, Color(1, 1, 1, 0.22))
	btn_run.add_theme_stylebox_override("normal", rs)
	btn_run.add_theme_stylebox_override("hover", rs)
	btn_run.add_theme_stylebox_override("pressed", rs)
	btn_run.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_run.anchor_left = 1.0
	btn_run.anchor_right = 1.0
	btn_run.anchor_top = 1.0
	btn_run.anchor_bottom = 1.0
	btn_run.offset_left = -150
	btn_run.offset_right = -26
	btn_run.offset_top = -150
	btn_run.offset_bottom = -26
	var ric := Control.new()
	ric.set_script(load("res://scripts/hud_icon.gd"))
	ric.position = Vector2(34, 34)
	ric.size = Vector2(56, 56)
	ric.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_run.add_child(ric)
	ric.setup("runner", Color("#eef4ff"))
	root.add_child(btn_run)

	# شنطة فوق زرار الجري
	var bag := Button.new()
	var bs2 := _panel_style(Color(0.10, 0.14, 0.24, 0.62), 46, Color(1, 1, 1, 0.22))
	bag.add_theme_stylebox_override("normal", bs2)
	bag.add_theme_stylebox_override("hover", bs2)
	bag.add_theme_stylebox_override("pressed", bs2)
	bag.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bag.anchor_left = 1.0
	bag.anchor_right = 1.0
	bag.anchor_top = 1.0
	bag.anchor_bottom = 1.0
	bag.offset_left = -138
	bag.offset_right = -38
	bag.offset_top = -258
	bag.offset_bottom = -158
	root.add_child(bag)
	var bic := Control.new()
	bic.set_script(load("res://scripts/hud_icon.gd"))
	bic.position = Vector2(22, 22)
	bic.size = Vector2(56, 56)
	bic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bag.add_child(bic)
	bic.setup("bag", Color("#eef4ff"))
	bag.pressed.connect(_hud_v2_store)

	# ٦) الجويستيك: دايرة كبيرة شفافة تحت شمال بأربع أسهم
	if joy_area != null:
		joy_area.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		joy_area.anchor_left = 0.0
		joy_area.anchor_right = 0.0
		joy_area.anchor_top = 1.0
		joy_area.anchor_bottom = 1.0
		joy_area.offset_left = 14
		joy_area.offset_right = 262
		joy_area.offset_top = -258
		joy_area.offset_bottom = -10
	if joy_base != null:
		joy_base.position = Vector2(10, 10)
		joy_base.size = Vector2(232, 232)
		var jbs := _panel_style(Color(1, 1, 1, 0.10), 116, Color(1, 1, 1, 0.28))
		jbs.border_width_left = 2
		jbs.border_width_top = 2
		jbs.border_width_right = 2
		jbs.border_width_bottom = 2
		joy_base.add_theme_stylebox_override("panel", jbs)
		for d in [["▲", Vector2(80, 6)], ["▼", Vector2(80, 158)], ["◀", Vector2(6, 80)], ["▶", Vector2(158, 80)]]:
			_label(joy_base, String(d[0]), font_b, 26, Color(1, 1, 1, 0.55), d[1], Vector2(36, 36), true, HORIZONTAL_ALIGNMENT_CENTER)

func _hud_v2_side_btn(parent: Control, idx: int, icon: String, col: Color, txt: String, cb: Callable) -> Button:
	var b := Button.new()
	var bs := _panel_style(Color(0.10, 0.14, 0.24, 0.90), 24, Color(1, 1, 1, 0.10))
	bs.shadow_color = Color(0, 0, 0, 0.30)
	bs.shadow_size = 12
	b.add_theme_stylebox_override("normal", bs)
	b.add_theme_stylebox_override("hover", bs)
	b.add_theme_stylebox_override("pressed", bs)
	b.position = Vector2(0, float(idx) * 110.0)
	b.size = Vector2(104, 104)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(b)
	var ic := Control.new()
	ic.set_script(load("res://scripts/hud_icon.gd"))
	ic.position = Vector2(28, 14)
	ic.size = Vector2(48, 48)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	ic.setup(icon, col)
	_label(b, txt, font_b, 15, Color("#e8eef8"), Vector2(0, 66), Vector2(104, 22), true, HORIZONTAL_ALIGNMENT_CENTER)
	b.pressed.connect(cb)
	return b

func _hud_v2_tasks() -> void:
	if mission_panel != null:
		mission_panel.visible = not mission_panel.visible
func _hud_v2_ach() -> void:
	if journey_panel != null:
		journey_panel.visible = not journey_panel.visible
func _hud_v2_store() -> void:
	if btn_store != null:
		btn_store.pressed.emit()
var fps_btn: Button = null
var show_fps: bool = true

# عدّاد الأداء: موجود من قبل بس اتخبّى في ترحيل واجهة v2. رجّعناه وبقى ليه زرار.
func _apply_fps_visible() -> void:
	if fps_panel != null and is_instance_valid(fps_panel):
		fps_panel.visible = show_fps
	if perf_big != null and is_instance_valid(perf_big):
		perf_big.visible = false

func _toggle_fps() -> void:
	show_fps = not show_fps
	_apply_fps_visible()
	if fps_btn != null:
		fps_btn.text = "عدّاد الأداء: شغال" if show_fps else "عدّاد الأداء: مقفول"

func _hud_v2_settings() -> void:
	if gfx_panel != null:
		gfx_panel.visible = not gfx_panel.visible
		if gfx_panel.visible and fps_btn == null:
			gfx_panel.offset_bottom = gfx_panel.offset_top + 244
			var fb := Button.new()
			fb.text = "عدّاد الأداء: شغال" if show_fps else "عدّاد الأداء: مقفول"
			if font_b:
				fb.add_theme_font_override("font", font_b)
			fb.add_theme_font_size_override("font_size", 20)
			fb.position = Vector2(10, 178)
			fb.size = Vector2(274, 48)
			fb.pressed.connect(_toggle_fps)
			gfx_panel.add_child(fb)
			fps_btn = fb
		if fps_btn != null:
			fps_btn.text = "عدّاد الأداء: شغال" if show_fps else "عدّاد الأداء: مقفول"
func _hud_v2_pause() -> void:
	get_tree().paused = not get_tree().paused

# فاصلة الآلاف للأرقام اللاتينية في الواجهة (المرجع بيكتب 3,750)
func _thousands(n: int) -> String:
	var t := str(absi(n))
	var out := ""
	var c := 0
	for i in range(t.length() - 1, -1, -1):
		out = t[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out
