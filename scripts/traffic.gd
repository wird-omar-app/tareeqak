extends Node3D
# عربيات الشارع: ميكروباص، أتوبيس، توك توك، وعربيات ماشية في الحارتين.
# كلها مجسمات برمجية — مفيش كريديت ولا أصول خارجية.

const LANE_WEST := 1.15    # ناحية -X
const LANE_EAST := 5.15    # ناحية +X
const EDGE := 116.0

var movers: Array = []

func _ready() -> void:
	pass

func add_mover(node: Node3D, dir: int, speed: float, lane: float) -> void:
	node.set_meta("dir", dir)
	node.set_meta("speed", speed)
	node.set_meta("lane", lane)
	movers.append(node)
	add_child(node)

func _physics_process(delta: float) -> void:
	for m in movers:
		if not is_instance_valid(m):
			continue
		var dir: int = m.get_meta("dir")
		var sp: float = m.get_meta("speed")
		var p: Vector3 = m.global_position
		p.x += float(dir) * sp * delta
		if dir > 0 and p.x > EDGE:
			p.x = -EDGE
		elif dir < 0 and p.x < -EDGE:
			p.x = EDGE
		m.global_position = p
