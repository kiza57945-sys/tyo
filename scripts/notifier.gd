class_name Notifier
extends Node
## إشعارات داخل التطبيق: شريط علوي + صوت + اهتزاز عند وصول رسائل جديدة، ومراقبة حالة الحظر وبلاغات المطوّر.
## (إشعارات النظام والتطبيق مغلق تتطلب Firebase)

var main: Node
var known := {}     # conv_id -> unread
var seeded := false
var t := 0.0
var t_slow := 0.0
var busy := false
var dev_known := -1
var appeals_known := -1
var beep: AudioStreamWAV
var player: AudioStreamPlayer
var open_conv_id := ""

func _ready() -> void:
	name = "Notifier"
	add_to_group("notifier")
	beep = _make_beep()
	player = AudioStreamPlayer.new()
	player.stream = beep
	add_child(player)

func _make_beep() -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	var d := PackedByteArray()
	var n := int(22050 * 0.28)
	d.resize(n * 2)
	for i in n:
		var tt := float(i) / 22050.0
		var f := 880.0 if tt < 0.12 else 1175.0
		var env := clampf(1.0 - tt / 0.28, 0.0, 1.0)
		d.encode_s16(i * 2, int(sin(TAU * f * tt) * 9000.0 * env))
	w.data = d
	return w

func ding() -> void:
	if bool(UI.pref("sound", true)):
		player.play()
	if bool(UI.pref("vibrate", true)):
		Input.vibrate_handheld(90)

func _process(delta: float) -> void:
	if Api.access == "" or busy:
		return
	t += delta
	t_slow += delta
	if t >= 5.0:
		t = 0.0
		_check_messages()
	if t_slow >= 30.0:
		t_slow = 0.0
		_check_account()

func _check_messages() -> void:
	busy = true
	var items: Array = await Api.my_conversations()
	busy = false
	if items.is_empty() and not seeded:
		return
	for c in items:
		var id := str(c.id)
		var u := int(c.unread)
		if seeded and u > int(known.get(id, 0)) and id != open_conv_id and c.last != "":
			_banner(c)
			ding()
		known[id] = u
	seeded = true

func _check_account() -> void:
	busy = true
	var ok: bool = await Api.load_me()
	if ok and bool(Api.me.get("banned", false)) and main != null:
		busy = false
		main.go_banned()
		return
	if Api.is_dev():
		var reqs: Array = await Api.dev_ban_requests()
		if dev_known >= 0 and reqs.size() > dev_known:
			_banner({"title": "طلب حظر جديد", "last": "افتح لوحة المطوّر ← البلاغات", "dev": true})
			ding()
		var ap: Array = await Api.dev_appeals()
		if appeals_known >= 0 and ap.size() > appeals_known:
			_banner({"title": "طلب مراجعة حظر", "last": "افتح لوحة المطوّر ← طلبات مراجعة الحظر", "dev": true})
			ding()
		appeals_known = ap.size()
		dev_known = reqs.size()
	busy = false

func _banner(c: Dictionary) -> void:
	var p := PanelContainer.new()
	p.theme = UI.theme
	p.z_index = 190
	p.add_theme_stylebox_override("panel", UI.box(UI.CARD2, 24, UI.GOLD, 1))
	var vp := get_viewport().get_visible_rect().size
	p.custom_minimum_size.x = vp.x - 60
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	v.add_child(UI.label(str(c.get("title", "")), 26, UI.TEXT))
	var l := UI.label(str(c.get("last", "")).replace("\n", " "), 22, UI.MUTED)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size.x = 10
	v.add_child(l)
	get_tree().root.add_child(p)
	p.size = Vector2(vp.x - 60, 0)
	p.position = Vector2(30, -160)
	p.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and not c.get("dev", false) and main != null:
			p.queue_free()
			main.go_chat(c))
	var tw := p.create_tween()
	tw.tween_property(p, "position:y", 70.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.5)
	tw.tween_property(p, "modulate:a", 0.0, 0.35)
	tw.tween_callback(p.queue_free)
