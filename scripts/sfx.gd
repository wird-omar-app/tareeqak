extends Node
# كل الأصوات والموسيقى بتتولد في الكود — مفيش ملفات صوت مدفوعة ولا خارجية.

const RATE := 22050

var music: AudioStreamPlayer
var amb: AudioStreamPlayer
var step: AudioStreamPlayer
var ui: AudioStreamPlayer
var fx: AudioStreamPlayer
var engine: AudioStreamPlayer
var siren: AudioStreamPlayer
var bell_p: AudioStreamPlayer
var knock_p: AudioStreamPlayer
var horn_t := 12.0
var _step_t := 0.0
var _horn_t := 0.0
var _ready_done := false

func setup() -> void:
	if _ready_done:
		return
	_ready_done = true
	music = _player(-26.0)
	amb = _player(-26.0)
	step = _player(-11.0)
	ui = _player(-13.0)
	fx = _player(-9.0)
	engine = _player(-20.0)
	siren = _player(-18.0)
	bell_p = _player(-8.0)
	knock_p = _player(-7.0)
	call_deferred("_build_all")

func _player(db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = db
	add_child(p)
	return p

func _wav(data: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = data.size()
	return s

func _fade_tail(d: PackedFloat32Array, secs: float) -> PackedFloat32Array:
	var k := mini(d.size(), int(RATE * secs))
	for i in k:
		d[d.size() - k + i] *= 1.0 - float(i) / float(k)
	return d

func _seam(data: PackedFloat32Array, secs: float) -> PackedFloat32Array:
	var xfn := int(RATE * secs)
	var n := data.size() - xfn
	for i in xfn:
		var w := float(i) / float(xfn)
		data[i] = data[i] * w + data[n + i] * (1.0 - w)
	data.resize(n)
	return data

func _build_all() -> void:
	step.stream = _wav(_fade_tail(_footstep(), 0.012))
	ui.stream = _wav(_fade_tail(_click(), 0.012))
	fx.stream = _wav(_fade_tail(_door(), 0.02))
	amb.stream = _wav(_seam(_street_loop(), 0.25), true)
	engine.stream = _wav(_engine_loop(), true)
	siren.stream = _wav(_siren_loop(), true)
	bell_p.stream = _wav(_fade_tail(_bell(), 0.05))
	knock_p.stream = _wav(_fade_tail(_knock(), 0.03))
	amb.play()
	amb.volume_db = -60.0
	_build_music()

# ================= مولّدات =================

func _footstep() -> PackedFloat32Array:
	var n := int(RATE * 0.10)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env: float = exp(-t * 42.0)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lerp(lp, white, 0.22)
		out[i] = lp * env * 0.55 + sin(TAU * 95.0 * t) * env * 0.18
	return out

func _click() -> PackedFloat32Array:
	var n := int(RATE * 0.09)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env: float = exp(-t * 30.0)
		out[i] = (sin(TAU * 780.0 * t) * 0.5 + sin(TAU * 1180.0 * t) * 0.25) * env * 0.35
	return out

func _door() -> PackedFloat32Array:
	var n := int(RATE * 0.30)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env: float = exp(-t * 12.0)
		var f := 150.0 - t * 220.0
		var thud: float = sin(TAU * maxf(60.0, f) * t)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lerp(lp, white, 0.06)
		out[i] = thud * env * 0.42 + lp * env * 0.30
	return out

# جرس شقة مصري: دينج-دونج، نغمتين ورا بعض بمطاريف النحاس.
func _bell() -> PackedFloat32Array:
	var n := int(RATE * 1.45)
	var out := PackedFloat32Array()
	out.resize(n)
	var notes := [[0.0, 988.0], [0.46, 740.0]]
	for i in n:
		var t := float(i) / RATE
		var acc := 0.0
		for nt in notes:
			var dt: float = t - float(nt[0])
			if dt >= 0.0:
				var f: float = float(nt[1])
				var env: float = exp(-dt * 4.2)
				acc += (sin(TAU * f * dt) * 0.62 + sin(TAU * f * 2.01 * dt) * 0.24 + sin(TAU * f * 3.03 * dt) * 0.11) * env
		out[i] = acc * 0.30
	return out

# طق على باب خشب: تلات خبطات، كل واحدة ضربة جواب + رنة خشب قصيرة.
func _knock() -> PackedFloat32Array:
	var n := int(RATE * 0.80)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var nz := PackedFloat32Array()
	nz.resize(n)
	var lp := 0.0
	for i in n:
		lp = lerp(lp, rng.randf_range(-1.0, 1.0), 0.35)
		nz[i] = lp
	var hits := [0.0, 0.25, 0.50]
	for i in n:
		var t := float(i) / RATE
		var acc := 0.0
		for h in hits:
			var dt: float = t - float(h)
			if dt >= 0.0 and dt < 0.18:
				var env: float = exp(-dt * 34.0)
				acc += (sin(TAU * 165.0 * dt) * 0.50 + sin(TAU * 320.0 * dt) * 0.20 + nz[i] * 0.34) * env
		out[i] = acc * 0.55
	return out

func _street_loop() -> PackedFloat32Array:
	# جو الشارع المصري: هدير عربيات بعيد + دوشة ناس + صفير موتوسيكل بعيد
	var secs := 8.0
	var n := int(RATE * (secs + 0.3))
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var rum := 0.0      # هدير واطي
	var murmur := 0.0   # دوشة ناس (نويز مقطوع النص)
	var mprev := 0.0
	var buzz := 0.0
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		rum = lerp(rum, white, 0.012)
		# دوشة: نويز بيتغير ببطء + اهتزاز سريع بيدي إحساس كلام بعيد
		murmur = lerp(murmur, white, 0.09)
		var band: float = murmur - mprev
		mprev = murmur
		var talk: float = band * (0.55 + 0.45 * sin(TAU * 3.7 * t) * sin(TAU * 1.3 * t))
		var swell: float = 0.70 + 0.30 * sin(TAU * t / 8.0)
		var v: float = rum * 1.0 * swell + talk * 0.55
		# صفير/كلاكس بعيد كل ~٤ ثواني
		var ph: float = fmod(t, 4.0)
		if ph < 0.25 and int(t / 4.0) % 2 == 1:
			var env: float = sin(PI * ph / 0.25)
			v += sin(TAU * 520.0 * t) * env * 0.05
		buzz = lerp(buzz, v, 1.0)
		out[i] = buzz
	out = _seam(out, 0.3)
	return out

func _siren_loop() -> PackedFloat32Array:
	var n := int(RATE * 2.0)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f: float = 640.0 + 380.0 * (0.5 - 0.5 * cos(TAU * t / 2.0))
		phase += TAU * f / RATE
		var v: float = sin(phase) * 0.5 + sin(phase * 2.0) * 0.12
		out[i] = v * 0.4
	return out

func _horn_shot() -> PackedFloat32Array:
	var n := int(RATE * 0.34)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env: float = minf(1.0, t / 0.02) * minf(1.0, (0.34 - t) / 0.06)
		out[i] = (sin(TAU * 392.0 * t) * 0.5 + sin(TAU * 494.0 * t) * 0.4) * env * 0.5
	return out

func _engine_loop() -> PackedFloat32Array:
	var n := int(RATE * 1.0)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v: float = sin(TAU * 78.0 * t) * 0.5 + sin(TAU * 156.0 * t) * 0.22 + sin(TAU * 39.0 * t) * 0.3
		out[i] = v * 0.35
	return out

func _build_music() -> void:
	# ١٦ ثانية: Am - F - C - G — بتتبني على أجزاء عبر الكادرات عشان مفيش تقطيع عند البداية
	var secs := 16.0
	var xf := 0.35
	var n := int(RATE * secs)
	var xfn := int(RATE * xf)
	var total := n + xfn
	var out := PackedFloat32Array()
	out.resize(total)
	var roots := [110.0, 87.31, 130.81, 98.0]
	var chords := [[220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [261.63, 329.63, 392.0], [196.0, 246.94, 293.66]]
	var bar := secs / 4.0
	var chunk := int(RATE * 2.0)
	var i := 0
	while i < total:
		var stop := mini(i + chunk, total)
		for j in range(i, stop):
			var t := float(j) / RATE
			var b := int(t / bar) % 4
			var bt: float = t - float(int(t / bar)) * bar
			var v := 0.0
			v += sin(TAU * roots[b] * t) * 0.16 * (0.55 + 0.45 * exp(-bt * 1.4))
			for f in chords[b]:
				v += sin(TAU * float(f) * t) * 0.045
				v += sin(TAU * float(f) * 2.0 * t) * 0.012
			var half := bar * 0.5
			var ht: float = fmod(bt, half)
			var note: float = chords[b][int(bt / half) % 3] * 2.0
			v += sin(TAU * note * t) * 0.07 * exp(-ht * 3.2)
			out[j] = v * 0.9
		i = stop
		if not is_inside_tree():
			return
		await get_tree().process_frame
	if not is_inside_tree():
		return
	out = _seam(out, xf)
	music.stream = _wav(out, true)
	music.play()

# ================= تشغيل =================

func play_step() -> void:
	if step and step.stream:
		step.pitch_scale = randf_range(0.92, 1.08)
		step.play()

func play_click() -> void:
	if ui and ui.stream:
		ui.play()

func play_door() -> void:
	if fx and fx.stream:
		fx.pitch_scale = randf_range(0.95, 1.05)
		fx.play()

func play_bell() -> void:
	if bell_p and bell_p.stream:
		bell_p.play()

func play_knock() -> void:
	if knock_p and knock_p.stream:
		knock_p.pitch_scale = randf_range(0.96, 1.05)
		knock_p.play()

func set_street(on: bool) -> void:
	if amb == null:
		return
	var want := -24.0 if on else -60.0
	var tw := create_tween()
	tw.tween_property(amb, "volume_db", want, 0.8)

func set_siren(on: bool) -> void:
	if siren == null:
		return
	if on and not siren.playing:
		siren.play()
	elif not on and siren.playing:
		siren.stop()

func horn() -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _wav(_fade_tail(_horn_shot(), 0.01))
	p.volume_db = -16.0
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func set_engine(on: bool) -> void:
	if engine == null:
		return
	if on and not engine.playing:
		engine.play()
	elif not on and engine.playing:
		engine.stop()

func tick_ambient(delta: float, street: bool) -> void:
	if not street:
		return
	horn_t -= delta
	if horn_t <= 0.0:
		horn_t = randf_range(14.0, 34.0)
		horn()

func tick(delta: float, moving: bool) -> void:
	if moving:
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.42
			play_step()
	else:
		_step_t = 0.0
