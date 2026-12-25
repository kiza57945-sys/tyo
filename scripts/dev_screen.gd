extends Control
## لوحة المطوّر: إحصاءات التطبيق، والتحكم بالحسابات (توثيق / حظر)
const KScroll := preload("res://scripts/kscroll.gd")

signal closed

var stats_box: GridContainer
var list: VBoxContainer
var search: LineEdit
var timer: Timer
var seq := 0
var reports_btn: Button
var appeals_btn: Button
var users_cache: Array = []
var devs_only := false
var devs_btn: Button

const LABELS := [["users", "المستخدمون"], ["bots", "البوتات"], ["groups", "المجموعات"], ["channels", "القنوات"],
	["messages_24h", "رسائل اليوم"], ["ai_24h", "طلبات Zeno اليوم"], ["verified", "الموثّقون"], ["banned", "المحظورون"]]

func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	var head_bg := UI.header_bar()
	col.add_child(head_bg)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head_bg.add_child(head)
	head.add_child(UI.icon_button("arrow-left", back))
	head.add_child(UI.icon_rect("shield-check", 40, UI.DEV))
	var t := UI.label("لوحة المطوّر", 30, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)

	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 28)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 24)
	scroll.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	pad.add_child(v)
	stats_box = GridContainer.new()
	stats_box.columns = 2
	stats_box.add_theme_constant_override("h_separation", 14)
	stats_box.add_theme_constant_override("v_separation", 14)
	v.add_child(stats_box)
	reports_btn = UI.button("بلاغات تنتظر قرارك", _open_reports, "soft", "ban")
	v.add_child(reports_btn)
	_load_reports_count()
	if str(Api.me.get("username", "")) == "miroir":
		v.add_child(UI.button("سجل نشاط المطورين", _open_audit, "soft", "shield"))
		v.add_child(UI.button("تحكم Zeno AI 👁️", func():
			var z := preload("res://scripts/zune_admin_screen.gd").new()
			z.set_anchors_preset(Control.PRESET_FULL_RECT)
			add_child(z), "gold", "sparkles"))
		v.add_child(UI.button("بلاغات المشاكل 🐞", _bug_list, "soft", "shield-check"))
		v.add_child(UI.button("معاينة شاشة التقييد (تجريبي)", func():
			var r := preload("res://scripts/restrict_screen.gd").new()
			r.demo = 3600
			r.set_anchors_preset(Control.PRESET_FULL_RECT)
			r.proceed.connect(r.queue_free)
			add_child(r), "soft", "eye"))
		v.add_child(UI.button("معاينة شاشة الحظر (تجريبي)", func():
			var b := BanScreen.new()
			b.demo = 1
			b.set_anchors_preset(Control.PRESET_FULL_RECT)
			b.logout.connect(b.queue_free)
			add_child(b), "soft", "ban"))
	v.add_child(UI.button("طلبات استعادة الحسابات", _open_recovery, "soft", "shield-check"))
	appeals_btn = UI.button("طلبات مراجعة الحظر", _open_appeals, "soft", "shield")
	v.add_child(appeals_btn)
	_load_appeals_count()
	if str(Api.me.get("username", "")) == "miroir":
		v.add_child(UI.button("🧪 تجربة إشعار منبثق", func():
			var b = BgNotify.bridge()
			if b == null:
				UI.toast("متاح في نسخة APK على أندرويد فقط")
			else:
				b.testNotification(), "soft", "bell"))
		v.add_child(UI.button("🔊 تجربة أصوات التطبيق", func():
			Sfx.send()
			await get_tree().create_timer(0.35).timeout
			Sfx.recv()
			await get_tree().create_timer(0.4).timeout
			Sfx.ok(), "soft", "bell"))
		v.add_child(UI.button("⚙️ إعدادات إشعارات النظام", func():
			var b = BgNotify.bridge()
			if b != null:
				b.openAppSettings(), "soft", "settings"))
	v.add_child(UI.button("نشر إشعار تحديث", _publish_update, "soft", "arrow-down"))
	devs_btn = UI.button("عرض حسابات المطورين فقط", _toggle_devs, "soft", "shield-check")
	v.add_child(devs_btn)
	var h := UI.label("الحسابات", 28, UI.TEXT)
	h.add_theme_font_override("font", UI.font_black)
	v.add_child(h)
	search = UI.field("ابحث بالاسم أو اسم المستخدم")
	search.text_changed.connect(func(_t): timer.start())
	v.add_child(search)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	v.add_child(list)
	timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.4
	timer.timeout.connect(_load_users)
	add_child(timer)
	_load_stats()
	_load_users()

func back() -> void:
	closed.emit()

func _load_stats() -> void:
	var d: Dictionary = await Api.dev_stats()
	if is_inside_tree():
		show_stats(d)

func show_stats(d: Dictionary) -> void:
	for c in stats_box.get_children():
		c.queue_free()
	for pair in LABELS:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UI.box(UI.CARD, 22, UI.LINE, 1))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		card.add_child(v)
		var n := UI.label(str(d.get(pair[0], "-")), 44, UI.CYAN)
		n.add_theme_font_override("font", UI.font_black)
		v.add_child(n)
		v.add_child(UI.label(pair[1], 22, UI.MUTED))
		stats_box.add_child(card)

func _load_users() -> void:
	seq += 1
	var mine := seq
	var users: Array = await Api.dev_users(search.text)
	if mine != seq or not is_inside_tree():
		return
	show_users(users)

func _toggle_devs() -> void:
	devs_only = not devs_only
	devs_btn.text = "عرض كل الحسابات" if devs_only else "عرض حسابات المطورين فقط"
	_load_users()

func show_users(users: Array) -> void:
	if devs_only:
		users = users.filter(func(u): return str(u.get("role", "")) == "developer")
	users_cache = users
	for c in list.get_children():
		c.queue_free()
	for u in users:
		list.add_child(_row(u))

func _row(u: Dictionary) -> Control:
	var b := Button.new()
	b.custom_minimum_size.y = 104
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(0, 0, 0, 0)
	var press := StyleBoxFlat.new()
	press.bg_color = UI.CARD
	for s in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(s, flat)
	b.add_theme_stylebox_override("pressed", press)
	b.pressed.connect(func(): _open_pager(u))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var av := UI.avatar(u, 72)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(av)
	var tx := VBoxContainer.new()
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tx.add_child(UI.name_row(str(u.display_name), 26, bool(u.get("verified", false)), str(u.get("role", "")) == "developer"))
	var sub := "@" + str(u.username) + ("  ·  بوت" if u.get("is_bot", false) else "")
	var ul := UI.label(sub, 20, UI.MUTED)
	ul.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tx.add_child(ul)
	row.add_child(tx)
	if bool(u.get("banned", false)):
		var bl := UI.label("محظور", 21, UI.DANGER)
		bl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bl)
	return b

func _menu(u: Dictionary) -> void:
	var verified := bool(u.get("verified", false))
	var banned := bool(u.get("banned", false))
	var uid := str(u.id)
	var items := [{"text": "إلغاء التوثيق" if verified else "توثيق الحساب", "icon": "badge-check", "cb": func(): _do(await Api.dev_set_verified(uid, not verified))}]
	if str(u.get("role", "")) != "developer":
		items.append({"text": "رفع الحظر" if banned else "حظر المستخدم", "icon": "ban", "danger": not banned, "cb": func(): _do(await Api.dev_set_banned(uid, not banned))})
		items.append_array(await Api.dev_extra_items(uid, verified, _do))
	UI.sheet("@" + str(u.username), items)

func _do(ok: bool) -> void:
	UI.toast("تم" if ok else "تعذر تنفيذ الإجراء")
	if ok:
		_load_users()
		_load_stats()

# ---------------------------------------------------------------- تصفح الحسابات بالسحب

var pager: Control
var pager_i := 0
var drag_x := 0.0
var dragging := false

func _open_pager(u: Dictionary) -> void:
	pager_i = maxi(0, users_cache.find(u))
	if pager == null or not is_instance_valid(pager):
		pager = Control.new()
		pager.set_anchors_preset(Control.PRESET_FULL_RECT)
		pager.mouse_filter = Control.MOUSE_FILTER_STOP
		pager.gui_input.connect(_pager_input)
		add_child(pager)
	_pager_render(0)

func _pager_render(dir: int) -> void:
	for c in pager.get_children():
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(UI.BG, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pager.add_child(bg)
	var u: Dictionary = users_cache[pager_i]
	var card := VBoxContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.offset_left = 40
	card.offset_right = -40
	card.offset_top = 160
	card.add_theme_constant_override("separation", 18)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pager.add_child(card)
	var ac := CenterContainer.new()
	ac.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ac.add_child(UI.avatar(u, 200))
	card.add_child(ac)
	card.add_child(UI.name_row(str(u.display_name), 38, bool(u.get("verified", false)), str(u.get("role", "")) == "developer", UI.TEXT, true))
	var sub := UI.label("@%s   ·   %d / %d" % [u.username, pager_i + 1, users_cache.size()], 24, UI.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(sub)
	var hint := UI.label("اسحب يميناً أو يساراً للتنقل بين الحسابات", 21, UI.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hint)
	var verified := bool(u.get("verified", false))
	var banned := bool(u.get("banned", false))
	var uid := str(u.id)
	card.add_child(UI.button("إلغاء التوثيق" if verified else "توثيق الحساب", func():
		_pager_do(await Api.dev_set_verified(uid, not verified), "verified", not verified), "gold", "badge-check"))
	if str(u.get("role", "")) != "developer":
		card.add_child(UI.button("رفع الحظر" if banned else "حظر المستخدم", func():
			_pager_do(await Api.dev_set_banned(uid, not banned), "banned", not banned), "soft", "ban"))
	card.add_child(UI.button("إغلاق", func(): pager.queue_free(), "ghost"))
	if dir != 0:
		card.position.x = 500 * dir
		card.modulate.a = 0.0
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(card, "position:x", 0.0, 0.25)
		tw.tween_property(card, "modulate:a", 1.0, 0.25)

func _pager_do(ok: bool, key: String, val: bool) -> void:
	UI.toast("تم" if ok else "تعذر تنفيذ الإجراء")
	if ok:
		users_cache[pager_i][key] = val
		_pager_render(0)
		_load_users()
		_load_stats()

func _pager_input(e: InputEvent) -> void:
	if e is InputEventScreenDrag or e is InputEventMouseMotion:
		if dragging:
			drag_x += e.relative.x
	elif e is InputEventScreenTouch or e is InputEventMouseButton:
		if e.pressed:
			dragging = true
			drag_x = 0.0
		elif dragging:
			dragging = false
			if absf(drag_x) > 110.0 and not users_cache.is_empty():
				var d := -1 if drag_x > 0 else 1
				pager_i = (pager_i + d + users_cache.size()) % users_cache.size()
				_pager_render(-d)

# ---------------------------------------------------------------- بلاغات وطلبات الحظر

func _load_reports_count() -> void:
	var reqs: Array = await Api.dev_ban_requests()
	if is_instance_valid(reports_btn):
		reports_btn.text = "طلبات الحظر (%d)" % reqs.size()

func _open_reports() -> void:
	var reqs: Array = await Api.dev_ban_requests()
	if reqs.is_empty():
		UI.toast("لا توجد طلبات حظر الآن")
		return
	var items := []
	for r in reqs:
		var rid := int(r.id)
		var t: Dictionary = r.target
		var why := ", ".join(PackedStringArray(r.reasons.slice(0, 2)))
		items.append({"text": "@%s  ·  %d بلاغات  ·  %s" % [t.username, int(r.count), why], "icon": "ban", "cb": func(): _decide(rid, t)})
	UI.sheet("اختر حساباً للمراجعة", items)

func _decide(rid: int, t: Dictionary) -> void:
	UI.sheet("@%s: ما قرارك؟" % t.username, [
		{"text": "حظر الحساب", "icon": "ban", "danger": true, "cb": func():
			_do(await Api.dev_resolve_ban(rid, true))
			_load_reports_count()},
		{"text": "تجاهل البلاغات", "icon": "check", "cb": func():
			_do(await Api.dev_resolve_ban(rid, false))
			_load_reports_count()}])

# ---------------------------------------------------------------- نشر تحديث

func _publish_update() -> void:
	var layer := Control.new()
	layer.theme = UI.theme
	layer.z_index = 220
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 28, UI.LINE, 1))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size.x = 700
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(UI.label("نشر إشعار تحديث لكل المستخدمين", 28, UI.TEXT))
	v.add_child(UI.label("يظهر لمن رقم بنائه أقل من %d (بناؤك الحالي)" % Api.app_code(), 21, UI.MUTED))
	var name_f := UI.field("اسم الإصدار مثل 1.2")
	var notes_f := UI.field("ما الجديد؟")
	var url_f := UI.field("رابط التحميل")
	url_f.text = "https://github.com/kiza57945-sys/tyo/releases/latest/download/ZenoChat.apk"
	for f in [name_f, notes_f, url_f]:
		v.add_child(f)
	v.add_child(UI.button("نشر", func():
		var ok: bool = await Api.dev_publish_release(Api.app_code(), name_f.text.strip_edges(), notes_f.text.strip_edges(), url_f.text.strip_edges(), false)
		UI.toast("تم نشر التحديث" if ok else "تعذر النشر")
		if ok:
			layer.queue_free(), "gold", "check"))
	v.add_child(UI.button("إلغاء", func(): layer.queue_free(), "ghost"))
	layer.add_child(panel)
	get_tree().root.add_child(layer)

# ---------------------------------------------------------------- طلبات مراجعة الحظر

func _load_appeals_count() -> void:
	var a: Array = await Api.dev_appeals()
	if is_instance_valid(appeals_btn):
		appeals_btn.text = "طلبات مراجعة الحظر (%d)" % a.size()

func _open_appeals() -> void:
	var a: Array = await Api.dev_appeals()
	if a.is_empty():
		UI.toast("لا توجد طلبات مراجعة الآن")
		return
	var items := []
	for x in a:
		var aid := int(x.id)
		var u: Dictionary = x.user
		items.append({"text": "@%s  ·  %d بلاغات  ·  %s" % [u.username, int(x.reports), str(x.message).substr(0, 60)], "icon": "shield", "cb": func(): _decide_appeal(aid, u, str(x.message))})
	UI.sheet("طلبات المراجعة", items)

func _decide_appeal(aid: int, u: Dictionary, msg: String) -> void:
	UI.sheet("@%s: «%s»" % [u.username, msg.substr(0, 80)], [
		{"text": "قبول: رفع الحظر", "icon": "check", "cb": func():
			UI.toast("تم رفع الحظر" if await Api.dev_resolve_appeal(aid, true) else "تعذر التنفيذ")
			_load_appeals_count()},
		{"text": "رفض نهائي", "icon": "ban", "danger": true, "cb": func():
			UI.toast("تم الرفض النهائي" if await Api.dev_resolve_appeal(aid, false) else "تعذر التنفيذ")
			_load_appeals_count()}])

# ---------------------------------------------------------------- سجل نشاط المطورين (لحساب miroir فقط)

func _open_audit() -> void:
	var a: Array = await Api.dev_audit_log(100)
	if a.is_empty():
		UI.toast("لا يوجد نشاط مسجّل بعد")
		return
	var items := []
	for x in a:
		var t := str(x.at).replace("T", " ").substr(5, 11)
		items.append({"text": "%s · %s: %s %s" % [t, x.actor_name, x.action, x.target if x.target != null else ""], "icon": "shield", "cb": func(): pass})
	UI.sheet("سجل نشاط المطورين", items)

# ---------------------------------------------------------------- طلبات استعادة الحسابات

func _open_recovery() -> void:
	var a: Array = await Api.dev_recovery_requests()
	if a.is_empty():
		UI.toast("لا توجد طلبات استعادة")
		return
	var items := []
	for x in a:
		var rid := int(x.id)
		var u: Dictionary = x.user
		var msg := str(x.message)
		items.append({"text": "@%s: %s" % [u.username, msg.substr(0, 60)], "icon": "shield", "cb": func(): _decide_recovery(rid, str(u.username), msg)})
	UI.sheet("طلبات استعادة الحسابات", items)

func _decide_recovery(rid: int, uname: String, msg: String) -> void:
	UI.sheet("@%s: «%s»" % [uname, msg.substr(0, 90)], [
		{"text": "موافقة: كلمة مرور مؤقتة", "icon": "check", "cb": func():
			var r: Dictionary = await Api.recovery_call({"action": "dev_reset", "request_id": rid}, true)
			if r.has("ok"):
				DisplayServer.clipboard_set(str(r.temp_password))
				await AccountFlow.ask(self, "كلمة المرور المؤقتة", "أعطها لـ @%s وانسخها الآن، لن تظهر ثانية (نُسخت للحافظة):\n\n%s" % [r.username, r.temp_password], [], "تم")
			else:
				UI.toast("تعذر التنفيذ")},
		{"text": "رفض", "icon": "ban", "danger": true, "cb": func():
			UI.toast("تم الرفض" if await Api.dev_reject_recovery(rid) else "تعذر التنفيذ")}])


func _bug_list() -> void:
	var r: Dictionary = await Api.call_api(HTTPClient.METHOD_GET, "/rest/v1/bug_reports?select=id,body,info,ai_category,ai_summary,ai_cause,status,created_at&order=id.desc&limit=30")
	if not r.ok or typeof(r.data) != TYPE_ARRAY or r.data.is_empty():
		UI.toast("لا توجد بلاغات")
		return
	var items := []
	for b in r.data:
		var bb: Dictionary = b
		var mark := "✅ " if str(bb.status) == "fixed" else ("⏳ " if str(bb.status) == "open" else "")
		var t := str(bb.get("ai_summary", ""))
		if t == "" or t == "null":
			t = str(bb.body).left(50)
		items.append({"text": "%s#%s %s" % [mark, str(bb.id), t], "icon": "shield-check", "cb": func(): _bug_detail(bb)})
	UI.sheet("بلاغات المشاكل", items)

func _bug_detail(b: Dictionary) -> void:
	var cause := str(b.get("ai_cause", ""))
	var id := int(b.id)
	UI.sheet("بلاغ #%d — %s" % [id, str(b.get("ai_category", ""))], [
		{"text": str(b.body), "icon": "message-square", "cb": func(): pass},
		{"text": ("السبب المرجّح: " + cause) if cause != "" and cause != "null" else "لا يوجد تحليل", "icon": "sparkles", "cb": func(): pass},
		{"text": "تم الحل", "icon": "check", "cb": func(): UI.toast("تم" if await Api.rpc_ok("dev_bug_status", {"p_id": id, "p_status": "fixed"}) else "تعذر")},
		{"text": "إغلاق دون حل", "icon": "x", "cb": func(): UI.toast("تم" if await Api.rpc_ok("dev_bug_status", {"p_id": id, "p_status": "closed"}) else "تعذر")}])
