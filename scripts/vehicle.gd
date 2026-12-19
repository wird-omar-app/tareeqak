extends VehicleBody3D
# عربية بتتسوق: محرّك، ستيّرينج، بنزين، وصوت موتور.

const MAX_ENGINE_FORCE := 3400.0
const TOP_SPEED_KMH := 85.0
const MAX_BRAKE := 22.0
const MAX_STEER := 0.52
const WHEEL_RADIUS := 0.34

var fuel := 1.0            # ٠..١
var fuel_burn := 1.0       # العربية المتهانة بتشرب بنزين أكتر
var top_scale := 1.0       # سقف السرعة نسبةً للعربية العادية
var rough := false         # بتعطل كل شوية
var _stall_t := 0.0
var engine_on := true
var throttle := 0.0
var steer_input := 0.0
var brake_input := 0.0
var wheels: Array = []
var audio: AudioStreamPlayer3D
var playback: AudioStreamGeneratorPlayback
var _phase := 0.0
var _rpm := 0.0

func _ready() -> void:
	mass = 950.0
	# الهيكل: صندوق مقاس العربية، وطالع شوية عن الأرض
	var body := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.82, 0.78, 4.10)
	body.shape = box
	body.position = Vector3(0, 0.52, 0)
	add_child(body)

	# الأربع عجلات
	var spots := [
		Vector3(-0.82, 0.02, -1.32), Vector3(0.82, 0.02, -1.32),
		Vector3(-0.82, 0.02, 1.32), Vector3(0.82, 0.02, 1.32),
	]
	for i in spots.size():
		var w := VehicleWheel3D.new()
		w.position = spots[i]
		w.wheel_radius = WHEEL_RADIUS
		w.wheel_rest_length = 0.22
		w.wheel_friction_slip = 2.6
		w.suspension_travel = 0.22
		w.suspension_stiffness = 42.0
		w.suspension_max_force = 9000.0
		w.damping_compression = 1.1
		w.damping_relaxation = 1.6
		w.use_as_steering = i < 2
		w.use_as_traction = i >= 2
		add_child(w)
		wheels.append(w)

	# صوت الموتور: نغمة Sawtooth بتتولّد في الكود، مفيش ملفات صوت
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.12
	audio = AudioStreamPlayer3D.new()
	audio.stream = gen
	audio.unit_size = 8.0
	audio.max_distance = 28.0
	audio.volume_db = -9.0
	audio.position = Vector3(0, 0.6, -1.6)
	add_child(audio)
	audio.play()
	playback = audio.get_stream_playback() as AudioStreamGeneratorPlayback

func _physics_process(delta: float) -> void:
	var speed: float = linear_velocity.length()
	var can_drive: bool = engine_on and fuel > 0.0

	if can_drive:
		# engine_force الموجب بيزق العربية ناحية +Z، والقدّام عندنا -Z
		engine_force = -throttle * MAX_ENGINE_FORCE
		if speed * 3.6 > TOP_SPEED_KMH * top_scale and throttle > 0.0:
			engine_force = 0.0
	else:
		engine_force = 0.0

	# الستيّرينج بيقل كل ما السرعة تزيد (زي العربية الحقيقية)
	var speed_kmh := speed * 3.6
	var steer_limit := MAX_STEER * clampf(1.0 - speed_kmh / 140.0, 0.28, 1.0)
	steering = lerp(steering, steer_input * steer_limit, clampf(delta * 7.0, 0.0, 1.0))

	brake = brake_input * MAX_BRAKE
	if brake_input <= 0.01 and absf(throttle) < 0.05:
		brake = 2.2   # فرملة خفيفة طبيعية

	# البنزين بيخلص بالسرعة والدوس
	if can_drive and absf(throttle) > 0.02:
		fuel = maxf(0.0, fuel - delta * (0.00028 + 0.000010 * speed_kmh) * fuel_burn)
	elif can_drive:
		fuel = maxf(0.0, fuel - delta * 0.00006 * fuel_burn)

	# العربية المتهانة بتعطل: الموتور بيقطع شوية كل ما تمشي
	if rough and can_drive:
		_stall_t -= delta
		if _stall_t <= -18.0:
			_stall_t = 6.0 + float(randi() % 8)
		if _stall_t > 0.0:
			engine_force = 0.0

	_rpm = lerp(_rpm, clampf(absf(throttle) * 0.65 + speed_kmh / 120.0, 0.0, 1.0), clampf(delta * 4.0, 0.0, 1.0))

func _process(delta: float) -> void:
	_fill_engine_sound()

func _fill_engine_sound() -> void:
	if playback == null:
		return
	var frames: int = playback.get_frames_available()
	if frames <= 0:
		return
	var freq := 38.0 + _rpm * 92.0
	var amp := (0.05 + _rpm * 0.11) if engine_on and fuel > 0.0 else 0.0
	var step := freq / 22050.0
	for i in frames:
		_phase += step
		if _phase > 1.0:
			_phase -= 1.0
		var v := (_phase * 2.0 - 1.0) * amp
		# نبضة ربع سنوية عشان تحس إن فيه احتراق
		if _phase < 0.08:
			v += amp * 0.6
		playback.push_frame(Vector2(v, v))

func speed_kmh() -> float:
	return linear_velocity.length() * 3.6

func set_inputs(th: float, st: float, br: float) -> void:
	throttle = clampf(th, -1.0, 1.0)
	steer_input = clampf(st, -1.0, 1.0)
	brake_input = clampf(br, 0.0, 1.0)

func refuel(amount: float) -> void:
	fuel = clampf(fuel + amount, 0.0, 1.0)
