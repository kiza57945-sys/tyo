extends Control
const KScroll := preload("res://scripts/kscroll.gd")
## شاشة الدخول: شعار ZenoChat وزرّان (دخول / حساب جديد)، ثم نموذج اسم المستخدم وكلمة المرور (بلا بريد)

signal done

var signup_mode := false
var forgot_btn: Button
var busy := false
var welcome: Control
var form: Control
var user_edit: LineEdit
var name_edit: LineEdit
var email_edit: LineEdit
var pass_edit: LineEdit
var error_label: Label
var submit: Button
var form_title: Label

func _ready() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)
	var scroll := KScroll.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 14)
	scroll.add_child(col)

	var gap := Control.new()
	gap.custom_minimum_size.y = 90
	col.add_child(gap)

	var logo_box := CenterContainer.new()
	logo_box.add_child(UI.logo(260))
	col.add_child(logo_box)
	_login_gif(col)
	col.add_child(_wordmark())
	var tag := UI.label("تواصل بلا حدود", 30, Color(UI.TEXT, 0.9))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(tag)
	var line := ColorRect.new()
	line.color = UI.CYAN
	line.custom_minimum_size = Vector2(150, 4)
	var lc := CenterContainer.new()
	lc.add_child(line)
	col.add_child(lc)

	var gap2 := Control.new()
	gap2.custom_minimum_size.y = 40
	col.add_child(gap2)

	welcome = VBoxContainer.new()
	welcome.add_theme_constant_override("separation", 22)
	col.add_child(welcome)
	var b1 := UI.button("تسجيل الدخول", func(): _open_form(false), "gold", "circle-user-round")
	b1.custom_minimum_size.y = 96
	_pill(b1, true)
	welcome.add_child(b1)
	var b2 := UI.button("إنشاء حساب جديد", func(): _open_form(true), "soft", "user-plus")
	b2.custom_minimum_size.y = 96
	_pill(b2, false)
	welcome.add_child(b2)
	var note := UI.label("لا نطلب بريداً ولا رقم هاتف، اسم مستخدم وكلمة مرور فقط", 21, UI.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	welcome.add_child(note)

	form = VBoxContainer.new()
	form.add_theme_constant_override("separation", 16)
	form.visible = false
	col.add_child(form)
	var top_row := HBoxContainer.new()
	top_row.add_child(UI.icon_button("arrow-left", func(): _show_welcome()))
	form_title = UI.label("", 32, UI.TEXT)
	form_title.add_theme_font_override("font", UI.font_black)
	form_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_row.add_child(form_title)
	var sp := Control.new()
	sp.custom_minimum_size.x = 76
	top_row.add_child(sp)
	form.add_child(top_row)
	user_edit = _pill_field("اسم المستخدم (إنجليزي)")
	user_edit.max_length = 20
	form.add_child(user_edit)
	name_edit = _pill_field("اسمك الذي يظهر للآخرين")
	name_edit.max_length = 30
	form.add_child(name_edit)
	email_edit = _pill_field("بريدك الإلكتروني (لتأكيد الحساب)")
	email_edit.max_length = 120
	email_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	form.add_child(email_edit)
	pass_edit = _pill_field("كلمة المرور", true)
	pass_edit.max_length = 64
	pass_edit.text_submitted.connect(func(_t): _submit())
	form.add_child(pass_edit)
	error_label = UI.label("", 22, UI.DANGER)
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	form.add_child(error_label)
	submit = UI.button("دخول", _submit, "gold", "log-in")
	submit.custom_minimum_size.y = 96
	_pill(submit, true)
	form.add_child(submit)
	forgot_btn = UI.button("نسيت كلمة المرور؟", func(): AccountFlow.recover(self), "soft")
	form.add_child(forgot_btn)

## GIF متحرك لشاشة الدخول: الافتراضي مضمّن، ويمكن للمستخدم تخصيصه بملفه الخاص
const LOGIN_GIF := "user://login.gif"

func _login_gif(col: VBoxContainer) -> void:
	var box := CenterContainer.new()
	var gv := GifView.new()
	gv.custom_minimum_size = Vector2(220, 220)
	box.add_child(gv)
	col.add_child(box)
	var reload := func():
		var bytes := FileAccess.get_file_as_bytes(LOGIN_GIF) if FileAccess.file_exists(LOGIN_GIF) else LoginGif.bytes()
		gv.load_bytes(bytes, 256)
	reload.call()
	var cust := UI.button("✨ تخصيص الحركة", func():
		UI.sheet("حركة شاشة الدخول", [
			{"text": "اختيار GIF من جهازك", "icon": "image", "cb": func():
				if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
					UI.toast("غير مدعوم على هذا الجهاز")
					return
				DisplayServer.file_dialog_show("اختر GIF", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
					PackedStringArray(["*.gif;GIF;image/gif"]), func(ok: bool, paths: PackedStringArray, _f: int):
						if not ok or paths.is_empty():
							return
						var b := FileAccess.get_file_as_bytes(paths[0])
						if b.size() < 14 or b.size() > 3 * 1048576 or b.slice(0, 3).get_string_from_ascii() != "GIF":
							UI.toast("اختر ملف GIF صالحاً (حتى 3MB)")
							return
						var w := FileAccess.open(LOGIN_GIF, FileAccess.WRITE)
						w.store_buffer(b)
						w.close()
						reload.call())},
			{"text": "استعادة الحركة الافتراضية", "icon": "refresh-cw", "cb": func():
				if FileAccess.file_exists(LOGIN_GIF):
					DirAccess.remove_absolute(ProjectSettings.globalize_path(LOGIN_GIF))
				reload.call()}]), "ghost")
	var cb := CenterContainer.new()
	cb.add_child(cust)
	col.add_child(cb)

func _wordmark() -> Control:
	var c := CenterContainer.new()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.layout_direction = Control.LAYOUT_DIRECTION_LTR
	var a := UI.label("Zeno", 84, Color.WHITE)
	a.add_theme_font_override("font", UI.font_black)
	var b := UI.label("Chat", 84, UI.CYAN)
	b.add_theme_font_override("font", UI.font_black)
	h.add_child(a)
	h.add_child(b)
	c.add_child(h)
	return c

func _pill(b: Button, filled: bool) -> void:
	var st := UI.box(UI.GOLD if filled else Color(0, 0, 0, 0), 48, UI.GOLD if not filled else Color(0, 0, 0, 0), 2 if not filled else 0)
	var hv := UI.box(UI.GOLD.lightened(0.1) if filled else Color(UI.GOLD, 0.12), 48, UI.GOLD, 2 if not filled else 0)
	for s in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(s, st if s != "hover" and s != "pressed" else hv)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_font_size_override("font_size", 30)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation", 20)
	b.add_theme_constant_override("icon_max_width", 38)

func _pill_field(ph: String, secret := false) -> LineEdit:
	var e := UI.field(ph, secret)
	e.custom_minimum_size.y = 92
	e.add_theme_stylebox_override("normal", UI.box(Color(UI.CARD, 0.9), 46, UI.LINE, 1))
	e.add_theme_stylebox_override("focus", UI.box(Color(UI.CARD, 0.9), 46, UI.GOLD, 2))
	var n: StyleBoxFlat = e.get_theme_stylebox("normal")
	n.content_margin_left = 34
	n.content_margin_right = 34
	return e

func _open_form(signup: bool) -> void:
	signup_mode = signup
	welcome.visible = false
	form.visible = true
	name_edit.visible = signup
	email_edit.visible = signup
	if forgot_btn != null:
		forgot_btn.visible = not signup
	error_label.text = ""
	form_title.text = "إنشاء حساب جديد" if signup else "تسجيل الدخول"
	submit.text = "أنشئ حسابي" if signup else "دخول"
	submit.icon = UI.icon("user-plus" if signup else "log-in")

func _show_welcome() -> void:
	form.visible = false
	welcome.visible = true

# للاختبارات البصرية
func _set_mode(signup: bool) -> void:
	_open_form(signup)

func back() -> void:
	if form.visible:
		_show_welcome()
	else:
		get_tree().quit()

func _submit() -> void:
	if busy:
		return
	var u := user_edit.text.strip_edges().to_lower()
	var p := pass_edit.text
	if u == "" or p == "":
		error_label.text = "اكتب اسم المستخدم وكلمة المرور"
		return
	if signup_mode and name_edit.text.strip_edges() == "":
		error_label.text = "اكتب الاسم الذي تريد أن يظهر للآخرين"
		return
	var mail := email_edit.text.strip_edges().to_lower()
	if signup_mode and (not mail.contains("@") or not mail.contains(".")):
		error_label.text = "اكتب بريداً إلكترونياً صحيحاً"
		return
	busy = true
	submit.disabled = true
	error_label.text = ""
	var ticket := ""
	if signup_mode:
		# تحقق من البريد برمز قبل إنشاء الحساب
		var s1: Dictionary = await Api.signup_mail("start", mail)
		if not s1.has("ok"):
			busy = false
			submit.disabled = false
			error_label.text = _mail_err(str(s1.get("error", "")))
			return
		var a = await AccountFlow.ask(self, "تحقق من بريدك", "أرسلنا رمزاً من 6 أرقام إلى %s" % mail, [["الرمز", false]], "تأكيد")
		if a == null or str(a[0]) == "":
			busy = false
			submit.disabled = false
			return
		var s2: Dictionary = await Api.signup_mail("verify", mail, str(a[0]))
		if not s2.has("ticket"):
			busy = false
			submit.disabled = false
			error_label.text = _mail_err(str(s2.get("error", "")))
			return
		ticket = str(s2.ticket)
	var ov := UI.loading(self, "جارٍ الدخول…" if not signup_mode else "جارٍ إنشاء حسابك…", 0.85)
	var err := ""
	if signup_mode:
		err = await Api.signup(u, p, name_edit.text, mail, ticket)
	else:
		err = await Api.login(u, p)
	busy = false
	if is_instance_valid(ov):
		ov.queue_free()
	if not is_instance_valid(submit):
		return
	submit.disabled = false
	if err != "":
		error_label.text = err
	else:
		done.emit()

func _mail_err(e: String) -> String:
	match e:
		"bad_email": return "البريد غير صحيح"
		"email_taken": return "هذا البريد مستخدم في حساب آخر"
		"bad_code": return "الرمز غير صحيح أو منتهي"
		"rate": return "طلبات كثيرة لهذا البريد، حاول بعد ساعة"
		"send_failed": return "تعذر إرسال الرمز، حاول لاحقاً"
		"offline": return "تعذر الاتصال بالإنترنت"
		_: return "حدث خطأ، حاول مرة أخرى"
