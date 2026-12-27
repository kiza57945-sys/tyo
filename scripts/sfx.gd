class_name Sfx
extends RefCounted
## أصوات واجهة قصيرة تُولَّد برمجياً (بلا ملفات): نقرة، إرسال، استقبال، نجاح، خطأ

static var _cache := {}
static var _players: Array = []
static var _next := 0

static func enabled() -> bool:
	return bool(UI.pref("ui_sound", true))

## نغمات ناعمة شبيهة بالماريمبا/الجرس: هجوم قصير، تلاشٍ أسّي، توافقيات خفيفة، صدى بسيط
## notes: [[hz, start_ms, len_ms], ...]
static func _tone(notes: Array, vol := 0.5) -> AudioStreamWAV:
	var rate := 32000
	var total := 0
	for n in notes:
		total = maxi(total, int((float(n[1]) + float(n[2])) * rate / 1000.0))
	var tail := int(rate * 0.16)
	var buf := PackedFloat32Array()
	buf.resize(total + tail)
	for n in notes:
		var hz: float = n[0]
		var st := int(float(n[1]) * rate / 1000.0)
		var cnt := int(float(n[2]) * rate / 1000.0)
		var k := 5.5 / (float(n[2]) / 1000.0)  # سرعة التلاشي
		var kind: int = int(n[3]) if n.size() > 3 else 0
		var ph := 0.0
		for i in cnt:
			var t := float(i) / rate
			var atk := minf(t / 0.004, 1.0)
			var v := 0.0
			if kind == 1:
				# انزلاق صوتي صاعد (ويش) بدل نغمة ثابتة
				var u := float(i) / float(cnt)
				ph += TAU * lerpf(hz * 0.55, hz, u * u) / rate
				v = sin(ph) * sin(PI * u) * 1.1
				buf[st + i] += v * atk
				continue
			if kind == 2:
				# نقرة ناعمة (بوب): نغمة تهبط بسرعة
				ph += TAU * (hz * (1.0 + 1.6 * exp(-t * 90.0))) / rate
				buf[st + i] += sin(ph) * exp(-t * 70.0) * atk * 1.3
				continue
			# جرس زجاجي FM: مُعدِّل بنسبة 3.5 ودليل يتلاشى فيعطي لمعاناً ثم نعومة
			var env := atk * exp(-k * t * 0.5)
			var idx := 2.2 * exp(-k * t * 1.3)
			v = sin(TAU * hz * t + idx * sin(TAU * hz * 3.5 * t)) + 0.3 * sin(TAU * hz * 2.0 * t) * exp(-k * t)
			buf[st + i] += v * env
	# صدى خفيف
	for ec in [[0.06, 0.24], [0.13, 0.14]]:
		var d := int(rate * float(ec[0]))
		for i in range(buf.size() - 1, d - 1, -1):
			buf[i] += buf[i - d] * float(ec[1])
	# مرشّح تمرير منخفض ليكون الصوت مريحاً
	var prev := 0.0
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		prev += (buf[i] - prev) * 0.7
		var fade := minf(float(buf.size() - i) / 400.0, 1.0)
		var sv := int(clampf(prev * vol * 0.6 * fade, -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, sv)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w

static func _stream(name: String) -> AudioStreamWAV:
	if _cache.has(name):
		return _cache[name]
	var s: AudioStreamWAV
	match name:
		"tap": s = _tone([[620.0, 0, 45, 2]], 0.4)
		"send": s = _tone([[1100.0, 0, 130, 1], [1568.0, 95, 260]], 0.42)
		"recv": s = _tone([[1174.7, 0, 160], [1568.0, 120, 340], [2349.3, 130, 200]], 0.4)
		"ok": s = _tone([[1046.5, 0, 150], [1318.5, 85, 150], [1568.0, 170, 170], [2093.0, 255, 380]], 0.4)
		"err": s = _tone([[330.0, 0, 190, 1], [220.0, 120, 300]], 0.45)
		_: s = _tone([[1000, 0, 50]], 0.3)
	_cache[name] = s
	return s

static func play(name: String) -> void:
	if not enabled() or UI == null:
		return
	if _players.is_empty():
		for i in 4:
			var p := AudioStreamPlayer.new()
			p.volume_db = -6.0
			UI.add_child(p)
			_players.append(p)
	var p: AudioStreamPlayer = _players[_next % _players.size()]
	_next += 1
	p.stream = _stream(name)
	p.play()

## يجهّز الأصوات مسبقاً كي لا تتأخر أول ضغطة
static func prewarm() -> void:
	for n in ["tap", "send", "recv", "ok", "err"]:
		_stream(n)

static func tap() -> void: play("tap")
static func send() -> void: play("send")
static func recv() -> void: play("recv")
static func ok() -> void: play("ok")
static func err() -> void: play("err")
