class_name SettingsScreen
extends Control
const KScroll := preload("res://scripts/kscroll.gd")
## الإعدادات بشكل واتساب: قائمة أيقونة + عنوان + وصف، كل بند يفتح قائمة خياراته

signal closed
signal logged_out
signal account_switched
signal open_profile
signal open_bots
signal open_dev
signal open_legal

const Photo := preload("res://scripts/photo.gd")
var bg_photo: Node
var filter_edit: LineEdit
var rows: Array = []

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
	head.add_child(UI.icon_button("arrow-left", func(): closed.emit()))
	var t := UI.label("الإعدادات", 32, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UI.icon_button("search", func():
		filter_edit.visible = not filter_edit.visible
		if filter_edit.visible:
			filter_edit.grab_focus()))
	filter_edit = UI.field("ابحث في الإعدادات")
	filter_edit.visible = false
	filter_edit.text_changed.connect(_filter)
	col.add_child(filter_edit)

	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	scroll.add_child(list)

	var name := str(Api.me.get("display_name", ""))
	_row(list, "user", name if name != "" else "الملف الشخصي", "الاسم، النبذة، الصورة", func(): open_profile.emit())
	_row(list, "key", "الحساب", "البريد، رمز الاسترداد، تسجيل الخروج", _account)
	_row(list, "message-square", "الدردشات", "خلفية المحادثات", _chats)
	_row(list, "palette", "الشكل", "الثيم والألوان", _theme_menu)
	_row(list, "sparkles", "شاشة التحميل", "طائرة ورقية أو GIF متحرك من اختيارك", _loader_menu)
	_row(list, "image", "صانع GIF متحرك", "اصنع حركة من صورك", _open_gif_maker)
	_row(list, "shield-check", "الإبلاغ عن مشكلة", "أخبرنا بما لا يعمل وسنفحصه", _report_bug)
	_row(list, "file-text", "الخط", UI.FONT_NAMES[str(UI.pref("font", "wa"))], _font_menu)
	_row(list, "bell", "الإشعارات", "الصوت والاهتزاز", _notif)
	_row(list, "settings", "التخزين والبيانات", "مسح الذاكرة المؤقتة", _storage)
	_row(list, "globe", "لغة التطبيق", I18n.LANGS[I18n.lang()], _lang_menu)
	if not bool(Api.me.get("is_bot", false)):
		_row(list, "bot", "بوتاتي", "إنشاء وإدارة البوتات", func(): open_bots.emit())
	if Api.is_dev():
		_row(list, "shield-check", "لوحة المطوّر", "الحسابات والبلاغات والتحديثات", func(): open_dev.emit())
	_row(list, "file-text", "الحقوق", "الشروط والخصوصية والإبلاغ", func(): open_legal.emit())
	_row(list, "info", "المساعدة والتحديث", "ZenoChat 1.0.0 (بناء %d) · التحقق من التحديث" % Api.app_code(), _help)

func _row(list: VBoxContainer, icon_name: String, title: String, sub: String, cb: Callable) -> void:
	var b := Button.new()
	b.flat = true
	b.custom_minimum_size.y = 120
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, UI.box(Color(0, 0, 0, 0) if st != "pressed" else UI.CARD, 0))
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 28)
	m.add_theme_constant_override("margin_right", 28)
	b.add_child(m)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 26)
	m.add_child(h)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	var tl := UI.label(title, 27, UI.TEXT)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sl := UI.label(sub, 21, UI.MUTED)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tl)
	v.add_child(sl)
	h.add_child(v)
	var ic := TextureRect.new()
	ic.texture = UI.icon(icon_name)
	ic.custom_minimum_size = Vector2(44, 44)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.modulate = UI.MUTED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	b.pressed.connect(cb)
	list.add_child(b)
	rows.append({"node": b, "text": (title + " " + sub).to_lower()})

func _filter(q: String) -> void:
	var needle := q.strip_edges().to_lower()
	for r in rows:
		r.node.visible = needle == "" or str(r.text).contains(needle)

func _account() -> void:
	var others := []
	for e in Api.accounts():
		if str(e.get("id", "")) != str(Api.me.get("id", "")):
			var uid := str(e.id)
			others.append({"text": "التبديل إلى %s (@%s)" % [str(e.get("name", "")), str(e.get("username", ""))], "icon": "user", "cb": func():
				UI.toast("جارٍ التبديل…")
				if await Api.switch_account(uid):
					account_switched.emit()
				else:
					UI.toast("انتهت جلسة هذا الحساب، سجّل دخوله من جديد")
					logged_out.emit()})
	others.append({"text": "إضافة حساب آخر", "icon": "user-plus", "cb": func():
		Api.park_account()
		logged_out.emit()})
	var base := [
		{"text": "البريد الإلكتروني", "icon": "link", "cb": func(): AccountFlow.link_email(self)},
		{"text": "رمز استرداد الحساب", "icon": "shield-check", "cb": func(): AccountFlow.make_code(self)},
		{"text": "تسجيل الخروج", "icon": "log-out", "danger": true, "cb": func():
			Api.logout()
			logged_out.emit()}]
	UI.sheet("الحساب", others + base)

func _chats() -> void:
	UI.sheet("الدردشات", [
		{"text": "خلفية من المعرض", "icon": "image", "cb": _pick_bg},
		{"text": "إزالة الخلفية المخصصة", "icon": "trash-2", "cb": func():
			get_tree().current_scene.clear_bg()
			UI.toast("تمت إزالة الخلفية")}])

func _pick_bg() -> void:
	if bg_photo == null:
		bg_photo = Photo.new()
		bg_photo.mode = "media"
		add_child(bg_photo)
		bg_photo.picked.connect(func(_jpg: PackedByteArray, img: Image):
			get_tree().current_scene.set_bg_image(img)
			UI.toast("تم تغيير الخلفية"))
	bg_photo.pick()

func _theme_menu() -> void:
	var tp := preload("res://scripts/theme_picker.gd").new()
	tp.set_anchors_preset(Control.PRESET_FULL_RECT)
	tp.z_index = 160
	add_child(tp)

func _font_menu() -> void:
	var fp := preload("res://scripts/font_picker.gd").new()
	fp.set_anchors_preset(Control.PRESET_FULL_RECT)
	fp.z_index = 160
	add_child(fp)

func _notif() -> void:
	var snd := bool(UI.pref("sound", true))
	var vib := bool(UI.pref("vibrate", true))
	var uis := bool(UI.pref("ui_sound", true))
	var items := [
		{"text": "أصوات الأزرار والرسائل: " + ("مفعّلة" if uis else "معطّلة"), "icon": "bell", "cb": func():
			UI.set_pref("ui_sound", not uis)
			if not uis:
				Sfx.ok()
			_notif()},
		{"text": "صوت الإشعارات: " + ("مفعّل" if snd else "معطّل"), "icon": "bell", "cb": func():
			UI.set_pref("sound", not snd)
			BgNotify.sync()
			_notif()},
		{"text": "الاهتزاز: " + ("مفعّل" if vib else "معطّل"), "icon": "bell", "cb": func():
			UI.set_pref("vibrate", not vib)
			BgNotify.sync()
			_notif()}]
	if BgNotify.available():
		var on := BgNotify.enabled()
		items.append({"text": "إشعارات والتطبيق مغلق: " + ("مفعّلة" if on else "معطّلة"), "icon": "bell", "cb": func():
			await BgNotify.set_enabled(not on)
			_notif()})
		items.append({"text": "استثناء التطبيق من توفير البطارية" + ("  ✓" if BgNotify.battery_ok() else ""), "icon": "settings", "cb": func():
			BgNotify.ask_battery()})
		items.append({"text": "التشغيل التلقائي (شاومي وغيرها)", "icon": "settings", "cb": func():
			BgNotify.open_autostart()})
	UI.sheet("الإشعارات", items)

func _open_gif_maker() -> void:
	var g := preload("res://scripts/gif_maker_screen.gd").new()
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(g)

func _loader_menu() -> void:
	UI.sheet("شاشة التحميل", [
		{"text": "اختيار GIF من جهازك", "icon": "image", "cb": func():
			if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
				UI.toast("غير مدعوم على هذا الجهاز")
				return
			DisplayServer.file_dialog_show("اختر GIF", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
				PackedStringArray(["*.gif;GIF;image/gif"]), func(ok: bool, paths: PackedStringArray, _f: int):
					if not ok or paths.is_empty():
						return
					var b := FileAccess.get_file_as_bytes(paths[0])
					if b.size() < 14 or b.size() > 4 * 1048576 or b.slice(0, 3).get_string_from_ascii() != "GIF":
						UI.toast("اختر ملف GIF صالحاً (حتى 4MB)")
						return
					var w := FileAccess.open(UI.LOADER_GIF, FileAccess.WRITE)
					w.store_buffer(b)
					w.close()
					UI.loader_reset()
					UI.toast("تم تعيين شاشة التحميل"))},
		{"text": "صنع GIF من صورك", "icon": "sparkles", "cb": _open_gif_maker},
		{"text": "الرجوع للطائرة الورقية", "icon": "refresh-cw", "cb": func():
			if FileAccess.file_exists(UI.LOADER_GIF):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(UI.LOADER_GIF))
			UI.loader_reset()
			UI.toast("تمت استعادة الطائرة")}])

func _storage() -> void:
	UI.sheet("التخزين والبيانات", [
		{"text": "مسح الذاكرة المؤقتة للمحادثات", "icon": "trash-2", "cb": func():
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://convs.json"))
			UI.toast("تم مسح الذاكرة المؤقتة")}])

func _help() -> void:
	UI.sheet("ZenoChat · الإصدار %d" % Api.app_code(), [
		{"text": "التحقق من وجود تحديث الآن", "icon": "refresh-cw", "cb": func():
			UI.toast("جارٍ التحقق…")
			var m := get_tree().current_scene
			if m.has_method("_pull_update"):
				await m._pull_update()
				UI.toast("اكتمل التحقق")}])

func _lang_menu() -> void:
	var items := []
	for k in I18n.LANGS.keys():
		var key: String = k
		items.append({"text": I18n.LANGS[k] + ("  ✓" if key == I18n.lang() else ""), "icon": "globe", "cb": func():
			UI.set_pref("lang", key)
			get_tree().reload_current_scene()})
	UI.sheet("لغة التطبيق", items)


func _report_bug() -> void:
	var v = await AccountFlow.ask(self, "الإبلاغ عن مشكلة", "اشرح ما حدث وأين (الشاشة وما كنت تفعله)", [["وصف المشكلة", false]], "إرسال")
	if v == null or str(v[0]).strip_edges().length() < 5:
		return
	var info := {"os": OS.get_name(), "model": OS.get_model_name(), "ver": OS.get_version(), "godot": Engine.get_version_info().string, "screen": str(DisplayServer.window_get_size()), "user": str(Api.me.get("username", ""))}
	var r: Dictionary = await Api.call_api(HTTPClient.METHOD_POST, "/functions/v1/zeno-tools", {"action": "report", "text": str(v[0]).strip_edges(), "info": info})
	if r.ok and typeof(r.data) == TYPE_DICTIONARY and r.data.has("ok"):
		UI.toast("وصل بلاغك، شكراً لك 🙏")
	elif typeof(r.data) == TYPE_DICTIONARY and r.data.has("text"):
		UI.toast(str(r.data.text))
	else:
		UI.toast("تعذّر إرسال البلاغ، جرّب لاحقاً")
