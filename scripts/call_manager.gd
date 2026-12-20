class_name CallManager
extends Node
## مكالمات صوتية بين شخصين. التشوير عبر جدول calls، والصوت يمر عبر Supabase Realtime (Broadcast)
## بصيغة μ-law عند 8kHz (جودة هاتف). لا يوجد إلغاء صدى: يُفضّل استخدام سماعة الرأس.

const RATE := 24000        # أعلى جودة عملية عبر Realtime
const CHUNK := 2400        # 100 ملّي ثانية (تأخير أقل)
const RING_SECONDS := 45.0

var state := "idle"        # idle | out | in | active
var call_id := ""
var peer := {}
var layer: Control
var status_label: Label
var mute_btn: Button
var muted := false
var started_ms := 0
var ring_started := 0.0

var poll_t := 0.0
var check_t := 0.0
var busy := false

var ws: WebSocketPeer
var joined := false
var hb_t := 0.0
var ref_n := 1
var topic := ""

var capture: AudioEffectCapture
var mic_player: AudioStreamPlayer
var out_player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var acc := PackedFloat32Array()
var sum := 0.0
var cnt := 0
var step := 3.0
var hp_x := 0.0
var hp_y := 0.0
var gain := 1.5
var hang := 0
var last_rx := 0
var ds := 0.0

func _ready() -> void:
	name = "CallManager"
	add_to_group("call_manager")

# ---------------------------------------------------------------- الدخول والخروج

## يبدأ مكالمة صادرة في محادثة مباشرة
func start(conv: Dictionary) -> void:
	if state != "idle" or busy:
		return
	busy = true
	if not await _ensure_mic():
		busy = false
		UI.toast("يلزم السماح بالميكروفون للمكالمات")
		return
	var r: Dictionary = await Api.start_call(str(conv.id))
	busy = false
	if r.has("err"):
		UI.toast(str(r.err))
		return
	call_id = str(r.id)
	peer = conv
	state = "out"
	ring_started = Time.get_unix_time_from_system()
	_show("جارٍ الاتصال…", false)

func _ensure_mic() -> bool:
	if OS.get_name() != "Android":
		return true
	if "android.permission.RECORD_AUDIO" in OS.get_granted_permissions():
		return true
	OS.request_permissions()
	var res: Array = await get_tree().on_request_permissions_result
	return bool(res[1]) if res.size() > 1 else false

func _process(delta: float) -> void:
	if Api.access == "":
		return
	poll_t += delta
	check_t += delta
	if state == "idle" and poll_t >= 2.5 and not busy:
		poll_t = 0.0
		_check_incoming()
	elif state != "idle" and check_t >= 1.5 and not busy:
		check_t = 0.0
		_check_status()
	if state == "out" and Time.get_unix_time_from_system() - ring_started > RING_SECONDS:
		_hangup("لم يُجب")
	if ws != null:
		_pump_ws(delta)
	if state == "active":
		_pump_mic()
		if status_label != null:
			var s := int((Time.get_ticks_msec() - started_ms) / 1000)
			status_label.text = "%02d:%02d" % [s / 60, s % 60]

func _check_incoming() -> void:
	busy = true
	var c: Dictionary = await Api.incoming_call()
	busy = false
	if c.is_empty() or state != "idle":
		return
	call_id = str(c.id)
	peer = c.caller
	peer["title"] = str(c.caller.get("display_name", ""))
	state = "in"
	ring_started = Time.get_unix_time_from_system()
	_show("مكالمة واردة…", true)

func _check_status() -> void:
	busy = true
	var st: String = await Api.call_status(call_id)
	busy = false
	if st == "" or state == "idle":
		return
	if state == "out" and st == "active":
		_begin_audio()
	elif st in ["ended", "declined", "missed"]:
		var why := "انتهت المكالمة"
		if state == "out" and st == "declined":
			why = "تم رفض المكالمة"
		elif state == "in" and st == "missed":
			why = "فاتتك المكالمة"
		_close(why)

func _accept() -> void:
	if busy:
		return
	busy = true
	if not await _ensure_mic():
		busy = false
		UI.toast("يلزم السماح بالميكروفون للمكالمات")
		return
	var ok: bool = await Api.answer_call(call_id)
	busy = false
	if not ok:
		_close("انتهت المكالمة")
		return
	_begin_audio()

func _hangup(why := "انتهت المكالمة") -> void:
	var id := call_id
	_close(why)
	Api.end_call(id)

func _close(why: String) -> void:
	_stop_audio()
	state = "idle"
	call_id = ""
	if is_instance_valid(layer):
		layer.queue_free()
	layer = null
	status_label = null
	UI.toast(why)

# ---------------------------------------------------------------- الواجهة

func _show(text: String, incoming: bool) -> void:
	if is_instance_valid(layer):
		layer.queue_free()
	layer = Control.new()
	layer.theme = UI.theme
	layer.z_index = 200
	layer.layout_direction = Control.LAYOUT_DIRECTION_LTR
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 200
	v.offset_bottom = -160
	v.add_theme_constant_override("separation", 22)
	layer.add_child(v)
	var ac := CenterContainer.new()
	ac.add_child(UI.avatar(peer, 240))
	v.add_child(ac)
	v.add_child(UI.name_row(str(peer.get("title", peer.get("display_name", ""))), 44, bool(peer.get("verified", false)), str(peer.get("role", "")) == "developer", UI.TEXT, true))
	status_label = UI.label(text, 30, UI.CYAN)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(status_label)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 60)
	v.add_child(row)
	mute_btn = _circle("mic", UI.CARD2, func(): _toggle_mute())
	mute_btn.visible = false
	row.add_child(mute_btn)
	row.add_child(_circle("phone", UI.DANGER, func(): _hangup("انتهت المكالمة" if state == "active" else "تم الإلغاء")))
	if incoming:
		row.add_child(_circle("phone", Color("2ecc71"), func(): _accept()))
	get_tree().root.add_child(layer)

func _circle(icon_name: String, col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.icon = UI.icon(icon_name)
	b.expand_icon = true
	b.custom_minimum_size = Vector2(130, 130)
	b.add_theme_constant_override("icon_max_width", 60)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for s in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(s, UI.box(col, 65))
	b.pressed.connect(cb)
	return b

func _toggle_mute() -> void:
	muted = not muted
	mute_btn.icon = UI.icon("mic-off" if muted else "mic")

# ---------------------------------------------------------------- الصوت

func _begin_audio() -> void:
	state = "active"
	started_ms = Time.get_ticks_msec()
	muted = false
	if is_instance_valid(layer):
		_show("00:00", false)
		mute_btn.visible = true
	# مخرج الصوت
	out_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.8
	out_player.stream = gen
	add_child(out_player)
	out_player.play()
	playback = out_player.get_stream_playback()
	hp_x = 0.0
	hp_y = 0.0
	gain = 1.5
	hang = 0
	for i in 3200:
		playback.push_frame(Vector2.ZERO)  # مخزن صغير يمتص التذبذب
	# الميكروفون عبر ناقل صوت صامت
	var idx := AudioServer.get_bus_index("CallMic")
	if idx < 0:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "CallMic")
		capture = AudioEffectCapture.new()
		capture.buffer_length = 0.5
		AudioServer.add_bus_effect(idx, capture)
		var amp := AudioEffectAmplify.new()
		amp.volume_db = -80.0
		AudioServer.add_bus_effect(idx, amp)
	else:
		capture = AudioServer.get_bus_effect(idx, 0)
	mic_player = AudioStreamPlayer.new()
	mic_player.stream = AudioStreamMicrophone.new()
	mic_player.bus = "CallMic"
	add_child(mic_player)
	mic_player.play()
	step = AudioServer.get_mix_rate() / float(RATE)
	acc.clear()
	sum = 0.0
	cnt = 0
	ds = 0.0
	_ws_open()

func _stop_audio() -> void:
	if ws != null:
		ws.close()
		ws = null
	joined = false
	if is_instance_valid(mic_player):
		mic_player.queue_free()
	if is_instance_valid(out_player):
		out_player.queue_free()
	mic_player = null
	out_player = null
	playback = null
	if capture != null:
		capture.clear_buffer()

func _pump_mic() -> void:
	if capture == null or not joined:
		return
	var n := capture.get_frames_available()
	if n <= 0:
		return
	var buf := capture.get_buffer(n)
	for f in buf:
		sum += (f.x + f.y) * 0.5
		cnt += 1
		ds += 1.0
		if ds >= step:
			ds -= step
			acc.append(sum / float(cnt))
			sum = 0.0
			cnt = 0
	while acc.size() >= CHUNK:
		var chunk := acc.slice(0, CHUNK)
		acc = acc.slice(CHUNK)
		if muted:
			continue
		# مرشح تمرير عالٍ (يزيل الدمدمة والتيار المستمر) ثم قياس مستوى الصوت
		var e := 0.0
		for i in CHUNK:
			var x: float = chunk[i]
			hp_y = x - hp_x + 0.995 * hp_y
			hp_x = x
			chunk[i] = hp_y
			e += hp_y * hp_y
		var rms := sqrt(e / CHUNK)
		# بوابة ضجيج: لا نرسل الصمت (يوفر الإنترنت) مع فترة إبقاء لتجنب القطع
		if rms < 0.006:
			hang -= 1
			if hang < 0:
				continue
		else:
			hang = 4
		# تحكم تلقائي بالكسب ليصل صوت خافت وواضح، دون تضخيم الضجيج
		if rms > 0.006:
			gain = lerpf(gain, clampf(0.14 / rms, 0.6, 6.0), 0.2)
		# تقليل الصدى: أثناء استقبال صوت الطرف الآخر نخفض الميكروفون (إلا إن تكلمت بصوت عالٍ)
		var duck := 1.0
		if Time.get_ticks_msec() - last_rx < 250 and rms * gain < 0.2:
			duck = 0.25
		var bytes := PackedByteArray()
		bytes.resize(CHUNK)
		for i in CHUNK:
			bytes[i] = _mulaw(clampf(chunk[i] * gain * duck, -1.0, 1.0))
		_ws_send_audio(Marshalls.raw_to_base64(bytes))

static func _mulaw(s: float) -> int:
	var x := clampi(int(s * 32767.0), -32767, 32767)
	var sg := 0
	if x < 0:
		sg = 0x80
		x = -x
	x = mini(x + 132, 32635)
	var ex := 7
	var mask := 0x4000
	while ex > 0 and (x & mask) == 0:
		ex -= 1
		mask >>= 1
	var mant := (x >> (ex + 3)) & 0x0F
	return (~(sg | (ex << 4) | mant)) & 0xFF

static func _unmulaw(u: int) -> float:
	u = (~u) & 0xFF
	var ex := (u >> 4) & 7
	var mant := u & 0x0F
	var s := (((mant << 3) + 132) << ex) - 132
	return (-s if (u & 0x80) != 0 else s) / 32768.0

func _play(b64: String, rate := 8000) -> void:
	if playback == null:
		return
	last_rx = Time.get_ticks_msec()
	var bytes := Marshalls.base64_to_raw(b64)
	var capacity := int(0.8 * RATE)
	if capacity - playback.get_frames_available() > int(0.5 * RATE):
		return  # تأخر كبير: نتجاوز القطعة لنبقى قريبين من الزمن الحقيقي
	var frames := PackedVector2Array()
	if rate == RATE:
		frames.resize(bytes.size())
		for i in bytes.size():
			var f := _unmulaw(bytes[i])
			frames[i] = Vector2(f, f)
	else:
		# طرف بمعدل مختلف: إعادة أخذ عينات خطية إلى معدلنا
		var src := PackedFloat32Array()
		src.resize(bytes.size())
		for i in bytes.size():
			src[i] = _unmulaw(bytes[i])
		var n := int(float(src.size()) * RATE / float(maxi(rate, 4000)))
		frames.resize(n)
		for i in n:
			var pos := float(i) * (src.size() - 1) / float(maxi(n - 1, 1))
			var i0 := int(pos)
			var i1 := mini(i0 + 1, src.size() - 1)
			var f: float = lerpf(src[i0], src[i1], pos - i0)
			frames[i] = Vector2(f, f)
	if playback.can_push_buffer(frames.size()):
		playback.push_buffer(frames)

# ---------------------------------------------------------------- Realtime

func _ws_open() -> void:
	topic = "realtime:call-" + call_id
	ws = WebSocketPeer.new()
	joined = false
	hb_t = 0.0
	var err := ws.connect_to_url("wss://%s/realtime/v1/websocket?apikey=%s&vsn=1.0.0" % [Api.URL.trim_prefix("https://"), Api.KEY])
	if err != OK:
		ws = null
		_hangup("تعذر الاتصال بالصوت")

func _ws_msg(event: String, payload: Dictionary, t := "") -> void:
	ref_n += 1
	ws.send_text(JSON.stringify({"topic": t if t != "" else topic, "event": event, "payload": payload, "ref": str(ref_n)}))

func _ws_send_audio(b64: String) -> void:
	if ws != null and joined and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws_msg("broadcast", {"type": "broadcast", "event": "a", "payload": {"d": b64, "r": RATE}})

func _pump_ws(delta: float) -> void:
	ws.poll()
	match ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not joined and ref_n == 1:
				_ws_msg("phx_join", {"config": {"broadcast": {"self": false, "ack": false}, "presence": {"key": ""}, "private": false}, "access_token": Api.access})
			hb_t += delta
			if hb_t > 20.0:
				hb_t = 0.0
				_ws_msg("heartbeat", {}, "phoenix")
			while ws.get_available_packet_count() > 0:
				var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
				if typeof(d) != TYPE_DICTIONARY:
					continue
				var ev := str(d.get("event", ""))
				if ev == "phx_reply" and str(d.get("topic", "")) == topic:
					joined = str(d.get("payload", {}).get("status", "")) == "ok"
					if not joined:
						_hangup("تعذر الاتصال بالصوت")
						return
				elif ev == "broadcast":
					var p = d.get("payload", {})
					if typeof(p) == TYPE_DICTIONARY and typeof(p.get("payload")) == TYPE_DICTIONARY:
						_play(str(p.payload.get("d", "")), int(p.payload.get("r", 8000)))
		WebSocketPeer.STATE_CLOSED:
			if state == "active":
				ws = null
				joined = false
				ref_n = 1
				_ws_open()  # انقطاع الشبكة: نعيد الاتصال
