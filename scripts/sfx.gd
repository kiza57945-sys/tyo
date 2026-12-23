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
		for i in cnt:
			var t := float(i) / rate
			var atk := minf(t / 0.006, 1.0)
			var env := atk * exp(-k * t * 0.55)
			var v := sin(TAU * hz * t) + 0.22 * sin(TAU * hz * 2.0 * t) * exp(-k * t) + 0.07 * sin(TAU * hz * 3.01 * t) * exp(-2.0 * k * t)
			buf[st + i] += v * env
	# صدى خفيف
	var d := int(rate * 0.075)
	for i in range(d, buf.size()):
		buf[i] += buf[i - d] * 0.22
	# مرشّح تمرير منخفض ليكون الصوت مريحاً
	var prev := 0.0
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		prev += (buf[i] - prev) * 0.55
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
		"tap": s = _tone([[1318.5, 0, 55]], 0.32)
		"send": s = _tone([[659.3, 0, 90], [987.8, 70, 150]], 0.5)
		"recv": s = _tone([[783.99, 0, 110], [1046.5, 95, 220]], 0.55)
		"ok": s = _tone([[523.25, 0, 120], [659.25, 90, 120], [783.99, 180, 260]], 0.5)
		"err": s = _tone([[392.0, 0, 130], [293.66, 110, 260]], 0.5)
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

static func tap() -> void: play("tap")
static func send() -> void: play("send")
static func recv() -> void: play("recv")
static func ok() -> void: play("ok")
static func err() -> void: play("err")
