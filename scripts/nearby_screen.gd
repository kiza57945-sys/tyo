extends Control
## مراسلة قريبة بلا إنترنت: بلوتوث/Wi-Fi مباشر بين الأجهزة القريبة (Nearby Connections)، مع إعادة بثّ عبر الأجهزة (شبكة متعددة القفزات)
const KScroll := preload("res://scripts/kscroll.gd")
const FILE := "user://nearby.json"
const PERMS := ["android.permission.ACCESS_FINE_LOCATION", "android.permission.BLUETOOTH_SCAN", "android.permission.BLUETOOTH_ADVERTISE", "android.permission.BLUETOOTH_CONNECT", "android.permission.NEARBY_WIFI_DEVICES"]

var cls = null
var running := false
var peers := {}          # endpointId -> name
var log: Array = []      # {i, n, t, ts, h}
var seen := {}
var status: Label
var list: VBoxContainer
var scroll: ScrollContainer
var input: LineEdit
var timer: Timer
var start_btn: Button

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	var head_bg := UI.header_bar()
	col.add_child(head_bg)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head_bg.add_child(head)
	head.add_child(UI.icon_button("arrow-left", func(): _close()))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label("مراسلة قريبة 📡", 30, UI.TEXT))
	status = UI.label("بلا إنترنت · بلوتوث و Wi-Fi مباشر", 20, UI.MUTED)
	tv.add_child(status)
	head.add_child(tv)
	start_btn = UI.button("تشغيل", _toggle, "gold")
	head.add_child(start_btn)
	scroll = KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sd in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + sd, 14)
	scroll.add_child(pad)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	pad.add_child(list)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	var bm := MarginContainer.new()
	for sd in ["left", "right", "top", "bottom"]:
		bm.add_theme_constant_override("margin_" + sd, 10)
	bm.add_child(bar)
	col.add_child(bm)
	input = LineEdit.new()
	input.placeholder_text = "اكتب رسالة للأجهزة القريبة…"
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.custom_minimum_size = Vector2(0, 76)
	input.max_length = 600
	input.text_submitted.connect(func(_t): _send())
	bar.add_child(input)
	bar.add_child(UI.icon_button("send", _send))
	timer = Timer.new()
	timer.wait_time = 0.5
	timer.timeout.connect(_poll)
	add_child(timer)
	_load()
	_intro()
	for m in log:
		_add_bubble(m)

func _intro() -> void:
	var l := UI.label("اضغط «تشغيل» على هاتفك وعلى هاتف صديقك (على بُعد حتى ~100 م). تتصل الهواتف ببعضها مباشرة بدون إنترنت أو شبكة جوال، وتُمرَّر الرسائل عبر الأجهزة الوسيطة لتوسيع المدى. تحتاج خدمات Google Play وتفعيل البلوتوث والموقع.", 20, UI.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(l)

func _close() -> void:
	_stop()
	queue_free()

func _exit_tree() -> void:
	_stop()

func _bridge():
	if cls == null and OS.has_feature("android"):
		cls = JavaClassWrapper.wrap("com.zenochat.app.NearbyBridge")
	return cls

func _toggle() -> void:
	if running:
		_stop()
		return
	if not OS.has_feature("android") or _bridge() == null:
		UI.toast("متاحة في تطبيق أندرويد فقط")
		return
	status.text = "طلب الأذونات…"
	for p in PERMS:
		if p in OS.get_granted_permissions():
			continue
		OS.request_permission(p)
		var r: Array = await get_tree().on_request_permissions_result
		# قد تصل نتيجة إذن آخر؛ نكمل على أي حال
	var name := str(Api.me.get("display_name", Api.me.get("username", "ZenoChat")))
	if not bool(_bridge().start(name)):
		UI.toast("تعذر التشغيل — تأكد من خدمات Google Play")
		status.text = "تعذر التشغيل"
		return
	running = true
	start_btn.text = "إيقاف"
	timer.start()
	_update_status()

func _stop() -> void:
	if not running:
		return
	running = false
	timer.stop()
	if _bridge() != null:
		_bridge().stop()
	peers.clear()
	if is_instance_valid(start_btn):
		start_btn.text = "تشغيل"
		status.text = "متوقف"

func _update_status() -> void:
	status.text = "🟢 متصل بـ %d جهاز: %s" % [peers.size(), ", ".join(peers.values())] if peers.size() > 0 else "🔍 جارٍ البحث عن أجهزة قريبة…"

func _poll() -> void:
	var b = _bridge()
	if b == null:
		return
	for _i in 20:
		var e: String = str(b.poll())
		if e == "":
			break
		var p := e.split("\u001f")
		match p[0]:
			"up":
				peers[p[1]] = p[2]
				_system("🔗 اتصل: " + p[2])
				_update_status()
			"down":
				if peers.has(p[1]):
					_system("⛓️‍💥 انقطع: " + str(peers[p[1]]))
				peers.erase(p[1])
				_update_status()
			"msg":
				_receive(p[1], e.substr(e.find("\u001f", e.find("\u001f") + 1) + 1))
			"err":
				if p.size() > 1 and not p[1].contains("ALREADY"):
					status.text = "خطأ: " + p[1].left(60)

func _send() -> void:
	var t := input.text.strip_edges()
	if t == "":
		return
	input.text = ""
	var m := {"i": Crypto.new().generate_random_bytes(6).hex_encode(), "n": str(Api.me.get("display_name", Api.me.get("username", "أنا"))), "t": t, "ts": int(Time.get_unix_time_from_system()), "h": 4, "u": str(Api.me.get("id", ""))}
	seen[m.i] = true
	_store(m)
	_add_bubble(m)
	if running and _bridge() != null:
		var n: int = int(_bridge().sendAll(JSON.stringify(m), ""))
		if n == 0:
			_system("لا يوجد جهاز متصل حالياً — لم تُرسل")

func _receive(from: String, raw: String) -> void:
	var m = JSON.parse_string(raw)
	if typeof(m) != TYPE_DICTIONARY or not m.has("i") or not m.has("t") or seen.has(str(m.i)):
		return
	seen[str(m.i)] = true
	m["t"] = str(m.t).left(600)
	_store(m)
	_add_bubble(m)
	var h := int(m.get("h", 0)) - 1
	if h > 0 and running and _bridge() != null:
		m["h"] = h
		_bridge().sendAll(JSON.stringify(m), from)
	if Input.is_anything_pressed() == false:
		Input.vibrate_handheld(30)

func _system(text: String) -> void:
	var l := UI.label(text, 19, UI.MUTED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(l)
	_scroll_bottom()

func _add_bubble(m: Dictionary) -> void:
	var mine := str(m.get("u", "")) == str(Api.me.get("id", "")) and str(m.get("u", "")) != ""
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(UI.CYAN if mine else UI.CARD, 18, UI.LINE, 1))
	p.size_flags_horizontal = Control.SIZE_SHRINK_END if mine else Control.SIZE_SHRINK_BEGIN
	var mm := MarginContainer.new()
	for sd in ["left", "right"]:
		mm.add_theme_constant_override("margin_" + sd, 16)
	for sd in ["top", "bottom"]:
		mm.add_theme_constant_override("margin_" + sd, 10)
	p.add_child(mm)
	var v := VBoxContainer.new()
	mm.add_child(v)
	if not mine:
		v.add_child(UI.label(str(m.get("n", "؟")), 18, UI.GOLD))
	var t := UI.label(str(m.t), 25, UI.BG if mine else UI.TEXT)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(0, 0)
	v.add_child(t)
	list.add_child(p)
	_scroll_bottom()

func _scroll_bottom() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)

func _store(m: Dictionary) -> void:
	log.append(m)
	if log.size() > 300:
		log = log.slice(log.size() - 300)
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(log))
		f.close()

func _load() -> void:
	if FileAccess.file_exists(FILE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if typeof(d) == TYPE_ARRAY:
			log = d
			for m in log:
				seen[str(m.get("i", ""))] = true
