extends Node3D
# باب: إطار + دفة بتلف على المفصلة + كوليزر بيتقفل ويتفتح مع الحركة.
# لو الموديل الحقيقي موجود بيستخدمه؛ لو لأ بيبني دفة مؤقتة بنفس المقاسات.
#
# الموديلات المتوقعة من وكيل الجرافيك:
#   door_room.glb  0.9 x 2.1   frame + leaf_l
#   door_flat.glb  1.0 x 2.2   frame + leaf_l
#   door_shop.glb  1.6 x 2.4   frame + leaf_l + leaf_r
#   shutter_metal.glb 1.6 x 2.4 frame + shutter (بتتحرك لفوق 2.4م)
#
# أصل الدفة على المفصلة، وأصل الشيش على الحرف العلوي.

var width := 1.0
var height := 2.2
var pivot: Node3D = null          # الدفة — بتلف حول المحور
var body: StaticBody3D = null     # كوليزر الدفة (بيتقفل لما تتفتح)
var is_open := false
var locked := false
var swing := 0.0                  # الزاوية الحالية
var target := 0.0
var speed := 260.0                # درجة/ثانية
var slide := false                # الشيش بيتحرك لفوق مش بيلف
var slide_y := 0.0

func setup(p_pos: Vector3, p_yaw: float, p_w: float, p_h: float, hinge_left := true) -> void:
	position = p_pos
	rotation.y = p_yaw
	width = p_w
	height = p_h
	# إطار بسيط حول الفتحة
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color("#6b4a30")
	frame_mat.roughness = 0.85
	var t := 0.08
	for spec in [[Vector3(-p_w * 0.5 - t * 0.5, p_h * 0.5, 0), Vector3(t, p_h, 0.14)],
			[Vector3(p_w * 0.5 + t * 0.5, p_h * 0.5, 0), Vector3(t, p_h, 0.14)],
			[Vector3(0, p_h + t * 0.5, 0), Vector3(p_w + t * 2.0, t, 0.14)]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = spec[1]
		mi.mesh = bm
		mi.position = spec[0]
		mi.material_override = frame_mat
		add_child(mi)
	# الدفة على المفصلة
	pivot = Node3D.new()
	pivot.position = Vector3((-p_w * 0.5) if hinge_left else (p_w * 0.5), 0.0, 0.0)
	add_child(pivot)
	var leaf := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(p_w, p_h - 0.02, 0.05)
	leaf.mesh = lb
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color("#2f6b4a")
	leaf_mat.roughness = 0.6
	leaf.material_override = leaf_mat
	leaf.position = Vector3((p_w * 0.5) if hinge_left else (-p_w * 0.5), p_h * 0.5, 0.0)
	pivot.add_child(leaf)
	# كوليزر الدفة
	body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(p_w, p_h - 0.02, 0.08)
	cs.shape = bs
	body.add_child(cs)
	body.position = leaf.position
	pivot.add_child(body)

func open() -> void:
	if locked:
		return
	is_open = true
	target = 88.0 if not slide else 0.0
	if body != null:
		body.process_mode = Node.PROCESS_MODE_DISABLED
		for c in body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = true

func close() -> void:
	is_open = false
	target = 0.0
	if body != null:
		for c in body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = false
		body.process_mode = Node.PROCESS_MODE_INHERIT

func toggle() -> void:
	if is_open:
		close()
	else:
		open()

func _process(delta: float) -> void:
	if pivot == null:
		return
	if absf(swing - target) > 0.01:
		swing = move_toward(swing, target, speed * delta)
		pivot.rotation.y = deg_to_rad(swing)
