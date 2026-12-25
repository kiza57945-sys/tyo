extends Control
const KScroll := preload("res://scripts/kscroll.gd")
## بوتاتي: إنشاء بوت وتوليد مفتاحه ونسخه. المفتاح يظهر مرة واحدة فقط.

signal closed
signal open_chat(conv: Dictionary)
var _opening := false

var list: VBoxContainer
var user_edit: LineEdit
var name_edit: LineEdit
var create_btn: Button
var result_box: VBoxContainer
var busy := false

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
	var t := UI.label("بوتاتي", 30, UI.TEXT)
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
		pad.add_theme_constant_override("margin_" + side, 30)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 30)
	scroll.add_child(pad)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 18)
	pad.add_child(inner)

	var intro := UI.label("البوت حساب آلي في ZenoChat يرد على الرسائل بحسب برنامج تشغّله أنت. لا يحتاج رقم هاتف: له اسم مستخدم ومفتاح سري فقط.", 22, UI.MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(intro)

	result_box = VBoxContainer.new()
	result_box.add_theme_constant_override("separation", 12)
	inner.add_child(result_box)

	var form := PanelContainer.new()
	form.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 22, UI.LINE, 1))
	inner.add_child(form)
	form.visible = false  # صانع البوتات أُزيل: الربط بالرمز مثل الواتساب
	var fcol := VBoxContainer.new()
	fcol.add_theme_constant_override("separation", 12)
	form.add_child(fcol)
	var ft := UI.label("بوت جديد", 26, UI.GOLD)
	ft.add_theme_font_override("font", UI.font_black)
	fcol.add_child(ft)
	user_edit = UI.field("اسم البوت (إنجليزي) مثل: helper")
	user_edit.max_length = 16
	fcol.add_child(user_edit)
	name_edit = UI.field("الاسم الذي يظهر للناس")
	name_edit.max_length = 40
	fcol.add_child(name_edit)
	create_btn = UI.button("إنشاء البوت", _create, "gold", "bot")
	create_btn.custom_minimum_size.y = 80
	fcol.add_child(create_btn)
	var tip := UI.label("يضاف «_bot» تلقائياً في آخر الاسم.", 20, UI.MUTED)
	fcol.add_child(tip)

	var how := UI.label("لربط بوت: شغّل البوت على جهازك فيعرض رمزاً من 6 خانات، ثم من الشاشة الرئيسية ⋮ ← ربط بوت وأدخل الرمز.", 22, UI.MUTED)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(how)
	var lt := UI.label("بوتاتي الحالية", 26, UI.TEXT)
	lt.add_theme_font_override("font", UI.font_black)
	inner.add_child(lt)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	inner.add_child(list)
	_reload()

func back() -> void:
	closed.emit()

func _reload() -> void:
	var cached: Array = Api.cached_bots()
	if not cached.is_empty():
		show_bots(cached)
	else:
		list.add_child(UI.label("جارٍ التحميل…", 22, UI.MUTED))
	var bots: Array = await Api.my_bots()
	if not is_inside_tree():
		return
	if bots.is_empty() and not cached.is_empty():
		UI.toast("الشبكة ضعيفة — تُعرض نسخة محفوظة")
		return
	Api.save_bots_cache(bots)
	show_bots(bots)

func _pick_bot_photo(b: Dictionary, av: Control) -> void:
	var ph: Node = preload("res://scripts/photo.gd").new()
	add_child(ph)
	ph.picked.connect(func(jpg: PackedByteArray, preview: Image):
		UI.toast("جارٍ رفع الصورة…")
		var err: String = await Api.upload_bot_avatar(b, jpg)
		if err != "":
			UI.toast(err)
			return
		if is_instance_valid(av) and av.has_method("set_texture"):
			av.set_texture(ImageTexture.create_from_image(preview))
		Api.save_bots_cache([])
		UI.toast("تم تغيير صورة البوت ✅")
		ph.queue_free())
	ph.pick()

func _open_bot(b: Dictionary) -> void:
	if _opening:
		return
	_opening = true
	var conv: Dictionary = await Api.bot_conversation(b)
	_opening = false
	if conv.is_empty():
		UI.toast("تعذر فتح المحادثة، تحقق من الشبكة")
		return
	open_chat.emit(conv)

func show_bots(bots: Array) -> void:
	for c in list.get_children():
		c.queue_free()
	if bots.is_empty():
		list.add_child(UI.label("لم تنشئ أي بوت بعد", 22, UI.MUTED))
		return
	for b in bots:
		list.add_child(_bot_row(b))

func _bot_row(b: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 20, UI.LINE, 1))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	var av := UI.avatar(b, 64)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(av)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UI.label(str(b.display_name), 25, UI.TEXT))
	text.add_child(UI.label("@" + str(b.username), 20, UI.MUTED))
	row.add_child(text)
	var tpl: String = str(b.get("hosted_template", "")) if b.get("hosted_template") != null else ""
	if tpl != "":
		text.add_child(UI.label("⚙️ يعمل على خادمنا: " + tpl, 17, UI.CYAN))
	text.add_child(UI.label("اضغط للمراسلة 💬", 17, UI.MUTED))
	panel.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_open_bot(b)
		elif ev is InputEventScreenTouch and not ev.pressed:
			_open_bot(b))
	var ph := UI.button("صورة", func(): _pick_bot_photo(b, av), "soft", "camera")
	ph.custom_minimum_size = Vector2(0, 68)
	ph.add_theme_font_size_override("font_size", 21)
	row.add_child(ph)
	var cp := UI.button("نسخ المعرّف", func():
		DisplayServer.clipboard_set("@" + str(b.username))
		UI.toast("تم نسخ @" + str(b.username)), "soft", "link")
	cp.custom_minimum_size = Vector2(0, 68)
	cp.add_theme_font_size_override("font_size", 21)
	row.add_child(cp)
	var key := UI.button("مفتاح جديد", func(): _reset(b), "soft", "key-round")
	key.custom_minimum_size = Vector2(0, 68)
	key.add_theme_font_size_override("font_size", 21)
	row.add_child(key)
	var lk := UI.button("كود ربط", func():
		var c: String = await Api.bot_link_code(str(b.username))
		if c == "":
			UI.toast("تعذر إنشاء الكود")
			return
		DisplayServer.clipboard_set(c)
		UI.sheet("كود الربط: %s  (صالح 10 دقائق، تم نسخه)" % c, [{"text": "الشاشة الرئيسية ⋮ ← ربط بوت، ثم أدخل الكود", "icon": "link", "cb": func(): pass}]), "soft", "link")
	var tp := UI.button("قالب", func():
		var cur: String = await Api.bot_template(str(b.username))
		var names := {"xo": "🎮 XO — لعبة ضد البوت", "decor": "✨ زخرفة النصوص", "marid": "🧞 المارد — يخمّن رقمك"}
		var items := []
		for k in names.keys():
			var tkey: String = k
			items.append({"text": names[k] + ("  ✓" if cur == tkey else ""), "icon": "bot", "cb": func():
				if await Api.set_bot_template(str(b.username), tkey):
					UI.toast("يعمل الآن على خادمنا: " + str(names[tkey]))
				else:
					UI.toast("تعذر تفعيل القالب")})
		items.append({"text": "إيقاف القالب (أشغّل بوتي بنفسي)", "icon": "x", "cb": func():
			if await Api.set_bot_template(str(b.username), null):
				UI.toast("أُوقف القالب")})
		UI.sheet("قوالب جاهزة تعمل على خادمنا بلا برمجة", items), "soft", "bot")
	tp.custom_minimum_size = Vector2(0, 68)
	tp.add_theme_font_size_override("font_size", 21)
	row.add_child(tp)
	lk.custom_minimum_size = Vector2(0, 68)
	lk.add_theme_font_size_override("font_size", 21)
	row.add_child(lk)
	return panel

func _create() -> void:
	if busy:
		return
	var u := user_edit.text.strip_edges().to_lower()
	var n := name_edit.text.strip_edges()
	if u == "" or n == "":
		UI.toast("اكتب اسم البوت والاسم الظاهر")
		return
	busy = true
	create_btn.disabled = true
	if not await Api.can_i_make_bots():
		busy = false
		create_btn.disabled = false
		UI.toast("🔒 صنع البوتات للمطوّر ومن يختارهم فقط")
		return
	var r: Dictionary = await Api.create_bot(u, n)
	busy = false
	if not is_inside_tree():
		return
	create_btn.disabled = false
	if r.err != "":
		UI.toast(r.err)
		return
	user_edit.text = ""
	name_edit.text = ""
	show_token(r.username, r.token)
	_reload()

func _reset(b: Dictionary) -> void:
	if busy:
		return
	busy = true
	var r: Dictionary = await Api.reset_bot(str(b.id))
	busy = false
	if not is_inside_tree():
		return
	if r.err != "":
		UI.toast(r.err)
		return
	show_token(r.username, r.token)

## يعرض مفتاح البوت مع زر نسخ
func show_token(username: String, token: String) -> void:
	for c in result_box.get_children():
		c.queue_free()
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(Color(UI.GOLD, 0.10), 22, UI.GOLD, 1))
	result_box.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var t := UI.label("مفتاح البوت — احفظه الآن", 25, UI.GOLD)
	t.add_theme_font_override("font", UI.font_black)
	col.add_child(t)
	var warn := UI.label("لن يظهر مرة أخرى. من يملكه يتحكم بالبوت، فلا تشاركه مع أحد.", 20, UI.MUTED)
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(warn)
	col.add_child(UI.label("اسم البوت: " + username, 22, UI.TEXT))
	var tok := LineEdit.new()
	tok.text = token
	tok.editable = false
	tok.custom_minimum_size.y = 72
	tok.add_theme_font_size_override("font_size", 22)
	tok.add_theme_stylebox_override("read_only", UI.box(UI.BG, 16, UI.LINE, 1))
	tok.add_theme_color_override("font_uneditable_color", UI.TEXT)
	tok.layout_direction = Control.LAYOUT_DIRECTION_LTR
	col.add_child(tok)
	var cp := UI.button("نسخ المفتاح", func():
		DisplayServer.clipboard_set(token)
		UI.toast("تم نسخ المفتاح"), "gold", "copy")
	cp.custom_minimum_size.y = 72
	col.add_child(cp)
