extends Node3D
# باب حقيقي من موديلات وكيل الجرافيك.
# المقاسات من الملفات نفسها: العرض على X · الارتفاع على Y · العمق على Z.
# أصل الدفة على المفصلة، واللف حوالين Y. الشيش أصله عند الحرف العلوي وبيتحرك لفوق.
#
# door_room 0.9x2.1 · door_flat 1.0x2.2 · door_shop 1.6x2.4 (دفتين) · shutter_metal 1.6x2.4

const MODELS := {
	"room": "res://assets/doors/door_room.glb",
	"flat": "res://assets/doors/door_flat.glb",
	"shop": "res://assets/doors/door_shop.glb",
	"shutter": "res://assets/doors/shutter_metal.glb",
}

var kind := "flat"
var width := 1.0
var height := 2.2
var is_open := false
var locked := false
var leaves: Array = []          # [{node, dir, base}]
var shutter: Node3D = null
var shutter_base := 0.0
var body: StaticBody3D = null
var swing := 0.0
var target := 0.0
var speed := 3.4                # راديان/ثانية
var shutter_t := 0.0

func setup(p_kind: String, p_pos: Vector3, p_yaw: float) -> void:
	kind = p_kind
	position = p_pos
	rotation.y = p_yaw
	var path: String = String(MODELS.get(kind, MODELS["flat"]))
	var ps: PackedScene = load(path)
	if ps != null:
		var model: Node3D = ps.instantiate()
		add_child(model)
		var stack: Array = [model]
		while stack.size() > 0:
			var nd: Node = stack.pop_back()
			for ch in nd.get_children():
				stack.append(ch)
			var nm := String(nd.name)
			if nm.ends_with("_leaf_l") and nd is Node3D:
				leaves.append({"node": nd, "dir": -1.0, "base": (nd as Node3D).rotation.y})
			elif nm.ends_with("_leaf_r") and nd is Node3D:
				leaves.append({"node": nd, "dir": 1.0, "base": (nd as Node3D).rotation.y})
			elif nm.ends_with("_shutter") and nd is Node3D:
				shutter = nd as Node3D
				shutter_base = shutter.position.y
			elif nm.ends_with("_frame") and nd is MeshInstance3D:
				var mi := nd as MeshInstance3D
				if mi.mesh != null:
					var ab: AABB = mi.get_aabb()
					width = ab.size.x
					height = ab.size.y
	if width <= 0.0:
		width = 1.0
	if height <= 0.0:
		height = 2.2
	# كوليزر الفتحة: بيتقفل لما الباب يتفتح
	body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, height, 0.10)
	cs.shape = bs
	body.add_child(cs)
	body.position = Vector3(0.0, height * 0.5, 0.0)
	add_child(body)

func open() -> void:
	if locked:
		return
	is_open = true
	target = deg_to_rad(88.0)
	if shutter != null:
		shutter_t = 1.0
	if body != null:
		for c in body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = true

func close() -> void:
	is_open = false
	target = 0.0
	if shutter != null:
		shutter_t = 0.0
	if body != null:
		for c in body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = false

func toggle() -> void:
	if is_open:
		close()
	else:
		open()

func _process(delta: float) -> void:
	if absf(swing - target) > 0.01:
		swing = move_toward(swing, target, speed * delta)
		for l in leaves:
			var raw = l["node"]
			if raw == null or not is_instance_valid(raw):
				continue
			var nd: Node3D = raw
			nd.rotation.y = float(l["base"]) + swing * float(l["dir"])
	var sh = shutter
	if sh != null and is_instance_valid(sh):
		var want: float = shutter_base + 2.4 * shutter_t
		sh.position.y = move_toward(sh.position.y, want, 4.0 * delta)
