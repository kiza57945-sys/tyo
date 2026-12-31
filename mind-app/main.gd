extends Control
## Mind AI — دردشة بمسار تفكير + توليد صور + تدريب بمعرفتك. الخادم: دالة Supabase "mind".

const API := "https://wewfvzshhbtyudngjjda.supabase.co/functions/v1/mind"
const BG := Color("0b0d1a")
const PANEL := Color("151932")
const CARD := Color("1d2245")
const GOLD := Color("ffc531")
const TEXT := Color("eef0ff")
const MUTED := Color("8d93b8")
const ACCENT := Color("7c5cff")

var font: FontFile
var owner_id := ""
var history: Array = []   # [{role, content, thinking, used}]
var pages: Array = []
var tab_btns: Array = []
var chat_list: VBoxContainer
var chat_scroll: ScrollContainer
var chat_in: LineEdit
var send_btn: Button
var busy := false
var web_on := false
var web_btn: Button
var auto_chk: CheckButton
var img_in: LineEdit
var img_box: VBoxContainer
var img_btn: Button
var ins_edit: TextEdit
var kb_list: VBoxContainer
var import_lbl: Label
var importing := false
var toast_lbl: Label

func _ready() -> void:
	font = load("res://fonts/main.ttf")
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 28
	theme = th
	_load_state()
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	root.add_child(_header())
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(stack)
	pages = [_chat_page(), _image_page(), _train_page()]
	for p in pages:
		(p as Control).set_anchors_preset(Control.PRESET_FULL_RECT)
		stack.add_child(p)
	root.add_child(_tabbar())
	toast_lbl = Label.new()
	toast_lbl.visible = false
	toast_lbl.add_theme_stylebox_override("normal", _box(Color("000000cc"), 20, 18))
	toast_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_lbl.position.y = -200
	add_child(toast_lbl)
	_tab(0)
	_render_history()

func _process(_d: float) -> void:
	# ارفع الصفحة فوق لوحة المفاتيح
	var kb := DisplayServer.virtual_keyboard_get_height()
	offset_bottom = -float(kb) * size.y / maxf(1.0, float(DisplayServer.window_get_size().y))

# ---------- أدوات واجهة ----------
func _box(c: Color, r: int, pad := 0, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_content_margin_all(pad)
	if border.a > 0:
		s.set_border_width_all(1)
		s.border_color = border
	return s

func _btn(text: String, cb: Callable, gold := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 72
	b.add_theme_font_size_override("font_size", 26)
	var bgc := GOLD if gold else CARD
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, _box(bgc if st != "pressed" else bgc.lightened(0.15), 22, 12))
	b.add_theme_color_override("font_color", Color.BLACK if gold else TEXT)
	b.add_theme_color_override("font_pressed_color", Color.BLACK if gold else TEXT)
	b.pressed.connect(cb)
	return b

func _field(ph: String) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = ph
	e.custom_minimum_size.y = 76
	e.add_theme_font_size_override("font_size", 27)
	e.add_theme_stylebox_override("normal", _box(CARD, 24, 18))
	e.add_theme_stylebox_override("focus", _box(CARD, 24, 18, ACCENT))
	e.add_theme_color_override("font_color", TEXT)
	e.add_theme_color_override("font_placeholder_color", MUTED)
	return e

func _label(t: String, size := 26, col := TEXT) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _toast(t: String) -> void:
	toast_lbl.text = "  " + t + "  "
	toast_lbl.visible = true
	await get_tree().create_timer(2.4).timeout
	toast_lbl.visible = false

func _header() -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(PANEL, 0, 20))
	var h := HBoxContainer.new()
	pc.add_child(h)
	var t := _label("🧠 Mind", 36, GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var clr := _btn("🗑 مسح", func(): history.clear(); _save_state(); _render_history())
	clr.custom_minimum_size = Vector2(150, 60)
	h.add_child(clr)
	return pc

func _tabbar() -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(PANEL, 0, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	pc.add_child(h)
	var names := ["💬 دردشة", "🎨 صور", "📚 تدريب"]
	for i in 3:
		var idx := i
		var b := _btn(names[i], func(): _tab(idx))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
		tab_btns.append(b)
	return pc

func _tab(i: int) -> void:
	for k in pages.size():
		(pages[k] as Control).visible = (k == i)
		var b: Button = tab_btns[k]
		var on := k == i
		for st in ["normal", "hover", "focus"]:
			b.add_theme_stylebox_override(st, _box(GOLD if on else CARD, 22, 12))
		b.add_theme_color_override("font_color", Color.BLACK if on else TEXT)
	if i == 2:
		_refresh_kb()

# ---------- الحالة ----------
func _load_state() -> void:
	if FileAccess.file_exists("user://mind.json"):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://mind.json"))
		if d is Dictionary:
			owner_id = str(d.get("owner", ""))
			var h: Variant = d.get("history", [])
			if h is Array:
				history = h
	if owner_id.length() < 16:
		owner_id = str(randi()) + "-" + str(Time.get_unix_time_from_system()).replace(".", "") + "-" + str(randi())
		while owner_id.length() < 16:
			owner_id += "0"
		_save_state()

func _save_state() -> void:
	var f := FileAccess.open("user://mind.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"owner": owner_id, "history": history.slice(maxi(0, history.size() - 40))}))

func _post(body: Dictionary, timeout := 120.0) -> Dictionary:
	body["owner"] = owner_id
	var req := HTTPRequest.new()
	req.timeout = timeout
	add_child(req)
	var err := req.request(API, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		req.queue_free()
		return {"error": "net", "message": "تعذّر الاتصال بالإنترنت"}
	var res: Array = await req.request_completed
	req.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"error": "net", "message": "تعذّر الاتصال، تحقق من الإنترنت"}
	var j: Variant = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if j is Dictionary:
		return j
	return {"error": "bad", "message": "رد غير مفهوم من الخادم"}

# ---------- الدردشة ----------
func _chat_page() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	chat_scroll = ScrollContainer.new()
	chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(chat_scroll)
	chat_list = VBoxContainer.new()
	chat_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_list.add_theme_constant_override("separation", 14)
	chat_scroll.add_child(chat_list)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_bottom", 8)
	m.add_child(row)
	v.add_child(m)
	chat_in = _field("اسألني أي شيء…")
	chat_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_in.text_submitted.connect(func(_t): _send_chat())
	row.add_child(chat_in)
	web_btn = _btn("🌐", func():
		web_on = not web_on
		_web_style()
		_toast("بحث الإنترنت: دائماً" if web_on else "بحث الإنترنت: تلقائي عند الحاجة"))
	web_btn.custom_minimum_size = Vector2(84, 76)
	row.add_child(web_btn)
	_web_style()
	send_btn = _btn("إرسال", _send_chat, true)
	send_btn.custom_minimum_size = Vector2(150, 76)
	row.add_child(send_btn)
	return v

func _web_style() -> void:
	for st in ["normal", "hover", "focus"]:
		web_btn.add_theme_stylebox_override(st, _box(ACCENT if web_on else CARD, 22, 12))

func _bubble(role: String, text: String, thinking := "", used: Array = [], sources: Array = [], files: Array = []) -> Control:
	var mine := role == "user"
	var wrap := HBoxContainer.new()
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	m.add_child(wrap)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(ACCENT if mine else CARD, 24, 18))
	pc.custom_minimum_size.x = 120
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	pc.add_child(col)
	if thinking != "":
		var th := _label(thinking, 23, MUTED)
		th.visible = false
		var tg := _btn("🧠 مسار التفكير ▾", func(): pass)
		tg.custom_minimum_size.y = 56
		tg.add_theme_font_size_override("font_size", 22)
		tg.pressed.connect(func():
			th.visible = not th.visible
			tg.text = "🧠 مسار التفكير ▴" if th.visible else "🧠 مسار التفكير ▾")
		col.add_child(tg)
		col.add_child(th)
	var a := _label(text, 27)
	a.custom_minimum_size.x = 380
	col.add_child(a)
	if used.size() > 0:
		var names: Array = []
		for u in used:
			names.append(str((u as Dictionary).get("title", "")))
		col.add_child(_label("📎 استند إلى: " + "، ".join(names), 20, GOLD))
	for fr in files:
		var fd: Dictionary = fr
		var furl := str(fd.get("url", ""))
		var fname := str(fd.get("name", "file"))
		var fb := _btn("⬇️ %s  (%d KB)" % [fname, maxi(1, int(fd.get("size", 0)) / 1024)], func(): _download_file(furl, fname), true)
		fb.custom_minimum_size.y = 64
		col.add_child(fb)
	for sr in sources:
		var sd: Dictionary = sr
		var u := str(sd.get("url", ""))
		var sb := _btn("🔗 " + str(sd.get("title", u)).left(46), func(): OS.shell_open(u))
		sb.custom_minimum_size.y = 52
		sb.add_theme_font_size_override("font_size", 20)
		col.add_child(sb)
	if mine:
		wrap.alignment = BoxContainer.ALIGNMENT_BEGIN
	else:
		wrap.alignment = BoxContainer.ALIGNMENT_END
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	wrap.add_child(pc)
	return m

func _render_history() -> void:
	for c in chat_list.get_children():
		c.queue_free()
	if history.is_empty():
		var w := _label("مرحباً 👋 أنا Mind.\nأجيب عن أسئلتك وأريك كيف فكّرت، وأرسم الصور، وأتعلّم من ملاحظاتك وملفاتك (تبويب «تدريب»).", 27, MUTED)
		var mm := MarginContainer.new()
		mm.add_theme_constant_override("margin_left", 24)
		mm.add_theme_constant_override("margin_right", 24)
		mm.add_theme_constant_override("margin_top", 40)
		mm.add_child(w)
		chat_list.add_child(mm)
	for h in history:
		var d: Dictionary = h
		chat_list.add_child(_bubble(str(d.get("role", "user")), str(d.get("content", "")), str(d.get("thinking", "")), d.get("used", []) if d.get("used", []) is Array else [], d.get("sources", []) if d.get("sources", []) is Array else [], d.get("files", []) if d.get("files", []) is Array else []))
	_scroll_end()

func _scroll_end() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	chat_scroll.scroll_vertical = int(chat_scroll.get_v_scroll_bar().max_value)

func _send_chat() -> void:
	var q := chat_in.text.strip_edges()
	if q == "" or busy:
		return
	busy = true
	chat_in.text = ""
	send_btn.disabled = true
	history.append({"role": "user", "content": q})
	_render_history()
	var wait := _label("🧠 يفكر…", 26, MUTED)
	chat_list.add_child(wait)
	_scroll_end()
	var msgs: Array = []
	for h in history.slice(maxi(0, history.size() - 12)):
		msgs.append({"role": (h as Dictionary).get("role", "user"), "content": (h as Dictionary).get("content", "")})
	var r := await _post({"action": "chat", "messages": msgs, "web": true if web_on else null}, 150.0)
	wait.queue_free()
	if r.has("answer"):
		history.append({"role": "assistant", "content": str(r["answer"]), "thinking": str(r.get("thinking", "")), "used": r.get("used", []), "sources": r.get("sources", []), "files": r.get("files", [])})
	else:
		history.append({"role": "assistant", "content": "⚠️ " + str(r.get("message", "حدث خطأ، أعد المحاولة"))})
	_save_state()
	_render_history()
	busy = false
	send_btn.disabled = false

# ---------- الصور ----------
func _image_page() -> Control:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 16)
	sc.add_child(m)
	img_box = VBoxContainer.new()
	img_box.add_theme_constant_override("separation", 12)
	m.add_child(img_box)
	img_box.add_child(_label("صف الصورة التي تريدها بأي لغة:", 26, MUTED))
	img_in = _field("مثال: قطة برتقالية بنظارة شمسية على الشاطئ")
	img_box.add_child(img_in)
	img_btn = _btn("🎨 ولّد الصورة", _gen_image, true)
	img_box.add_child(img_btn)
	return sc

func _gen_image() -> void:
	var p := img_in.text.strip_edges()
	if p.length() < 2 or img_btn.disabled:
		return
	img_btn.disabled = true
	img_btn.text = "⏳ جارٍ الرسم… (حتى دقيقة)"
	var r := await _post({"action": "image", "prompt": p}, 150.0)
	img_btn.disabled = false
	img_btn.text = "🎨 ولّد الصورة"
	if not r.has("url"):
		_toast(str(r.get("message", "تعذّر توليد الصورة")))
		return
	var req := HTTPRequest.new()
	req.timeout = 60.0
	add_child(req)
	req.request(str(r["url"]))
	var res: Array = await req.request_completed
	req.queue_free()
	var bytes: PackedByteArray = res[3]
	var img := Image.new()
	var e := ERR_FILE_UNRECOGNIZED
	if bytes.size() > 4:
		if bytes[0] == 0x89:
			e = img.load_png_from_buffer(bytes)
		elif bytes[0] == 0x52:
			e = img.load_webp_from_buffer(bytes)
		else:
			e = img.load_jpg_from_buffer(bytes)
	if e != OK:
		_toast("تعذّر عرض الصورة")
		return
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(640, 640)
	img_box.add_child(tr)
	img_box.move_child(tr, 3)
	var link := str(r["url"])
	var ext := "png" if bytes[0] == 0x89 else ("webp" if bytes[0] == 0x52 else "jpg")
	var sv := _btn("💾 حفظ في المعرض", func(): _save_image(bytes, ext), true)
	img_box.add_child(sv)
	img_box.move_child(sv, 4)
	var cp := _btn("📋 نسخ رابط الصورة", func(): DisplayServer.clipboard_set(link); _toast("تم النسخ"))
	img_box.add_child(cp)
	img_box.move_child(cp, 4)

func _save_image(bytes: PackedByteArray, ext: String) -> void:
	_save_bytes(bytes, "mind_%d.%s" % [int(Time.get_unix_time_from_system()), ext], ext)

func _download_file(url: String, fname: String) -> void:
	_toast("جارٍ التنزيل…")
	var req := HTTPRequest.new()
	req.timeout = 120.0
	add_child(req)
	req.request(url)
	var res: Array = await req.request_completed
	req.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS or int(res[1]) != 200:
		_toast("تعذّر تنزيل الملف")
		return
	_save_bytes(res[3], fname, fname.get_extension())

func _save_bytes(bytes: PackedByteArray, fname: String, ext: String) -> void:
	# نافذة حفظ النظام (تعمل مع أندرويد الحديث بلا صلاحيات): اختر مجلد Pictures ليظهر في المعرض
	var e := DisplayServer.file_dialog_show("احفظ الصورة", OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), fname, false,
		DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, PackedStringArray(["*.%s;ملف" % ext]),
		func(ok: bool, paths: PackedStringArray, _f: int):
			if not ok or paths.is_empty():
				return
			var f := FileAccess.open(paths[0], FileAccess.WRITE)
			if f == null:
				_toast("تعذّر الحفظ في هذا المكان")
				return
			f.store_buffer(bytes)
			f.close()
			_toast("تم الحفظ ✅"))
	if e != OK:
		var p := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join(fname)
		var f2 := FileAccess.open(p, FileAccess.WRITE)
		if f2:
			f2.store_buffer(bytes)
			f2.close()
			_toast("تم الحفظ في Pictures")
		else:
			_toast("الحفظ غير متاح، استخدم نسخ الرابط")

# ---------- التدريب ----------
func _train_page() -> Control:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 16)
	sc.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	v.add_child(_label("علّمني: كل ما تضيفه هنا أعتمد عليه في أجوبتي (ويخصّك وحدك).", 24, MUTED))
	auto_chk = CheckButton.new()
	auto_chk.text = "🤖 تدريب تلقائي: يتعلّم من محادثاتي (اسمي، تفضيلاتي، تصحيحاتي)"
	auto_chk.button_pressed = true
	auto_chk.add_theme_font_size_override("font_size", 24)
	auto_chk.add_theme_color_override("font_color", TEXT)
	auto_chk.toggled.connect(func(on: bool):
		await _post({"action": "instructions", "auto_learn": on}, 30.0)
		_toast("التدريب التلقائي: " + ("مفعّل" if on else "متوقف")))
	v.add_child(auto_chk)
	v.add_child(_label("① تعليمات أسلوبي", 28, GOLD))
	ins_edit = TextEdit.new()
	ins_edit.placeholder_text = "مثال: أجب بإيجاز دائماً، وخاطبني باسم سامي."
	ins_edit.custom_minimum_size.y = 150
	ins_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	ins_edit.add_theme_font_size_override("font_size", 25)
	ins_edit.add_theme_stylebox_override("normal", _box(CARD, 20, 14))
	ins_edit.add_theme_stylebox_override("focus", _box(CARD, 20, 14, ACCENT))
	v.add_child(ins_edit)
	v.add_child(_btn("حفظ التعليمات", func():
		var r := await _post({"action": "instructions", "instructions": ins_edit.text}, 30.0)
		_toast("تم الحفظ ✅" if r.get("ok", false) else str(r.get("message", "فشل الحفظ")))))
	v.add_child(_label("② علّمه سؤالاً وجواباً", 28, GOLD))
	var qe := _field("السؤال")
	var ae := _field("الجواب الصحيح")
	v.add_child(qe)
	v.add_child(ae)
	v.add_child(_btn("＋ أضف سؤالاً/جواباً", func():
		if qe.text.strip_edges() == "" or ae.text.strip_edges() == "":
			_toast("اكتب السؤال والجواب")
			return
		await _teach("qa", qe.text.strip_edges(), "سؤال: " + qe.text.strip_edges() + "\nالجواب: " + ae.text.strip_edges())
		qe.text = ""
		ae.text = ""))
	v.add_child(_label("③ أضف نصاً أو ملفاً", 28, GOLD))
	var te := TextEdit.new()
	te.placeholder_text = "ألصق نصاً/ملاحظات/مستنداً هنا…"
	te.custom_minimum_size.y = 200
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.add_theme_font_size_override("font_size", 25)
	te.add_theme_stylebox_override("normal", _box(CARD, 20, 14))
	te.add_theme_stylebox_override("focus", _box(CARD, 20, 14, ACCENT))
	v.add_child(te)
	var ti := _field("عنوان (اختياري)")
	v.add_child(ti)
	v.add_child(_btn("＋ احفظ النص", func():
		if te.text.strip_edges() == "":
			_toast("اكتب نصاً أولاً")
			return
		await _teach("doc", ti.text.strip_edges(), te.text)
		te.text = ""
		ti.text = ""))
	v.add_child(_btn("📂 استيراد ملف نصي (txt, md, csv, json, كود)", _pick_file))
	v.add_child(_btn("📦 استيراد مشروع كامل (ملف zip)", _pick_zip))
	import_lbl = _label("", 22, GOLD)
	v.add_child(import_lbl)
	v.add_child(_label("④ ما تعلّمه", 28, GOLD))
	kb_list = VBoxContainer.new()
	kb_list.add_theme_constant_override("separation", 8)
	v.add_child(kb_list)
	return sc

func _teach(kind: String, title: String, content: String) -> void:
	var r := await _post({"action": "teach", "kind": kind, "title": title, "content": content}, 60.0)
	if r.get("ok", false):
		_toast("تم التعلّم ✅ (%d مقطع)" % int(r.get("chunks", 1)))
		_refresh_kb()
	else:
		_toast(str(r.get("message", r.get("error", "فشل"))))

func _pick_file() -> void:
	DisplayServer.file_dialog_show("اختر ملفاً نصياً", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		PackedStringArray(["*.txt,*.md,*.csv,*.json,*.gd,*.py,*.js,*.html,*.xml,*.cfg,*.tscn;ملفات نصية"]), _file_picked)

func _file_picked(ok: bool, paths: PackedStringArray, _f: int) -> void:
	if not ok or paths.is_empty():
		return
	var p := paths[0]
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		_toast("تعذّرت قراءة الملف")
		return
	var t := f.get_as_text()
	if t.strip_edges() == "" or t.to_utf8_buffer().has(0):
		_toast("الملف ليس نصياً")
		return
	await _teach("doc", p.get_file(), t)

const TEXT_EXT := ["gd", "tscn", "tres", "godot", "cfg", "txt", "md", "json", "csv", "py", "js", "ts", "tsx", "jsx", "html", "css", "xml", "yml", "yaml", "toml", "ini", "java", "kt", "kts", "gradle", "c", "h", "cpp", "hpp", "cs", "go", "rs", "rb", "php", "swift", "sh", "sql", "mjs", "vue", "svelte", "gdshader", "properties", "lua", "dart"]
const SKIP_DIRS := ["/.git/", "node_modules/", "/.godot/", ".godot/", "/build/", "build/", "/android/build/", "/.import/", "/dist/", "/.gradle/", "/__pycache__/", "/vendor/"]

func _pick_zip() -> void:
	if importing:
		return
	DisplayServer.file_dialog_show("اختر ملف zip للمشروع", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		PackedStringArray(["*.zip;مشروع مضغوط"]), _zip_picked)

func _zip_picked(ok: bool, paths: PackedStringArray, _f: int) -> void:
	if not ok or paths.is_empty():
		return
	_import_zip(paths[0])

func _import_zip(path: String) -> void:
	importing = true
	import_lbl.text = "⏳ جارٍ قراءة الملف…"
	var data := FileAccess.get_file_as_bytes(path)
	if data.is_empty():
		import_lbl.text = "تعذّرت قراءة الملف"
		importing = false
		return
	var tmp := "user://import.zip"
	var tf := FileAccess.open(tmp, FileAccess.WRITE)
	tf.store_buffer(data)
	tf.close()
	var zr := ZIPReader.new()
	if zr.open(tmp) != OK:
		import_lbl.text = "الملف ليس zip صالحاً"
		importing = false
		return
	var proj := path.get_file().get_basename().left(40)
	var names: Array = []
	for p in zr.get_files():
		var pp := str(p)
		if pp.ends_with("/"):
			continue
		var low := "/" + pp.to_lower()
		var skip := false
		for sd in SKIP_DIRS:
			if low.contains(sd):
				skip = true
				break
		if skip or not TEXT_EXT.has(pp.get_extension().to_lower()):
			continue
		names.append(pp)
	if names.size() > 1500:
		names = names.slice(0, 1500)
	var batch: Array = []
	var bsize := 0
	var done := 0
	var sent_chunks := 0
	var ok_all := true
	for i in names.size():
		var nm: String = names[i]
		var raw := zr.read_file(nm)
		if raw.size() > 0 and raw.size() <= 200000 and not raw.has(0):
			batch.append({"path": nm, "content": raw.get_string_from_utf8()})
			bsize += raw.size()
		var last := i == names.size() - 1
		if batch.size() >= 40 or bsize >= 300000 or (last and not batch.is_empty()):
			import_lbl.text = "⏳ رفع %d / %d ملفاً…" % [i + 1, names.size()]
			var r := await _post({"action": "teach_files", "proj": proj, "files": batch}, 120.0)
			if not r.get("ok", false):
				import_lbl.text = "⚠️ " + str(r.get("message", r.get("error", "فشل الرفع")))
				ok_all = false
				break
			sent_chunks += int(r.get("chunks", 0))
			done += batch.size()
			batch = []
			bsize = 0
	zr.close()
	importing = false
	if ok_all:
		import_lbl.text = "✅ تم تعلّم «%s»: %d ملفاً (%d مقطعاً)" % [proj, done, sent_chunks]
		_refresh_kb()

func _refresh_kb() -> void:
	var r := await _post({"action": "list"}, 30.0)
	if not r.has("items"):
		return
	ins_edit.text = str(r.get("instructions", ""))
	auto_chk.set_pressed_no_signal(bool(r.get("auto_learn", true)))
	for c in kb_list.get_children():
		c.queue_free()
	var items: Array = r["items"]
	if items.is_empty():
		kb_list.add_child(_label("لا شيء بعد.", 24, MUTED))
	for it in items:
		var d: Dictionary = it
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", _box(CARD, 18, 14))
		var h := HBoxContainer.new()
		pc.add_child(h)
		var icon: String = {"qa": "❓", "doc": "📄", "note": "📝", "proj": ""}.get(str(d.get("kind", "")), "📝")
		var t := _label("%s %s\n%s" % [icon, str(d.get("title", "")), str(d.get("preview", ""))], 22)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		var grp := str(d.get("grp", ""))
		var pj := str(d.get("proj", ""))
		var del := _btn("حذف", func():
			await _post({"action": "delete", "proj": pj} if pj != "" else {"action": "delete", "grp": grp}, 60.0)
			_refresh_kb())
		del.custom_minimum_size = Vector2(110, 60)
		h.add_child(del)
		kb_list.add_child(pc)
