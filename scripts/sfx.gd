class_name Sfx
extends RefCounted
## أصوات واجهة قصيرة تُولَّد برمجياً (بلا ملفات): نقرة، إرسال، استقبال، نجاح، خطأ

static var _cache := {}
static var _players: Array = []
static var _next := 0

static func enabled() -> bool:
	return bool(UI.pref("ui_sound", true))

static func _tone(notes: Array, vol := 0.5) -> AudioStreamWAV:
	# notes: [[hz, ms], ...] نغمة جيبية بغلاف ناعم
	var rate := 22050
	var data := PackedByteArray()
	for n in notes:
		var hz: float = n[0]
		var cnt := int(rate * float(n[1]) / 1000.0)
		for i in cnt:
			var t := float(i) / rate
			var env := minf(float(i) / 120.0, 1.0) * pow(1.0 - float(i) / cnt, 1.6)
			var v := sin(TAU * hz * t) * 0.8 + sin(TAU * hz * 2.0 * t) * 0.15
			var s := int(clampf(v * env * vol, -1.0, 1.0) * 32000)
			data.append(s & 0xff)
			data.append((s >> 8) & 0xff)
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
		"tap": s = _tone([[1500, 28]], 0.28)
		"send": s = _tone([[660, 45], [990, 70]], 0.4)
		"recv": s = _tone([[880, 70], [1175, 110]], 0.4)
		"ok": s = _tone([[784, 70], [988, 70], [1318, 130]], 0.4)
		"err": s = _tone([[330, 90], [247, 150]], 0.4)
		_: s = _tone([[1000, 30]], 0.3)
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
