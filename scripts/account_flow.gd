class_name AccountFlow
extends RefCounted
## نوافذ ربط البريد واستعادة كلمة المرور برمز يصل إلى البريد

## نافذة بحقول؛ ترجع مصفوفة القيم أو null عند الإلغاء
static func ask(host: Node, title: String, hint: String, fields: Array, ok_text: String) -> Variant:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.z_index = 300
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cc)
	var pnl := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UI.PANEL
	sb.set_corner_radius_all(24)
	sb.set_content_margin_all(26)
	pnl.add_theme_stylebox_override("panel", sb)
	pnl.custom_minimum_size.x = 600
	cc.add_child(pnl)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	pnl.add_child(v)
	var t := UI.label(title, 30, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	v.add_child(t)
	if hint != "":
		var h := UI.label(hint, 21, UI.MUTED)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(h)
	var edits: Array = []
	for f in fields:
		var e := UI.field(str(f[0]), bool(f[1]))
		edits.append(e)
		v.add_child(e)
	var result := [null, false]
	v.add_child(UI.button(ok_text, func():
		var vals := []
		for e in edits:
			vals.append(e.text.strip_edges())
		result[0] = vals
		result[1] = true, "gold"))
	v.add_child(UI.button("إلغاء", func(): result[1] = true, "soft"))
	host.add_child(layer)
	while not result[1] and is_instance_valid(layer):
		await host.get_tree().process_frame
	if is_instance_valid(layer):
		layer.queue_free()
	return result[0]

## ربط بريد وتوثيقه برمز (من الإعدادات، بعد تسجيل الدخول)
static func link_email(host: Node) -> void:
	var cur: Dictionary = await Api.my_email()
	var hint := ""
	if cur.has("email"):
		hint = "البريد الحالي: %s (%s)" % [cur.email, "موثّق" if bool(cur.get("verified", false)) else "غير موثّق"]
	var a = await ask(host, "البريد الإلكتروني", hint + "\nيُستخدم لاستعادة كلمة المرور إن نسيتها.", [["name@example.com", false]], "إرسال الرمز")
	if a == null or a[0] == "":
		return
	var r: Dictionary = await Api.account_call({"action": "email_start", "email": a[0]}, true)
	if not r.has("ok"):
		UI.toast(Api.account_error(str(r.get("error", ""))))
		return
	var b = await ask(host, "أدخل الرمز", "أرسلنا رمزاً من 6 أرقام إلى بريدك.", [["الرمز", false]], "تأكيد")
	if b == null:
		return
	var r2: Dictionary = await Api.account_call({"action": "email_confirm", "code": b[0]}, true)
	UI.toast("تم توثيق بريدك ✓" if r2.has("ok") else Api.account_error(str(r2.get("error", ""))))

## نسيت كلمة المرور (من شاشة الدخول)
static func recover_by_email(host: Node) -> void:
	var a = await ask(host, "استعادة كلمة المرور", "اكتب اسم المستخدم وسنرسل رمزاً إلى بريدك الموثّق.", [["اسم المستخدم", false]], "إرسال الرمز")
	if a == null or a[0] == "":
		return
	var uname: String = str(a[0]).to_lower()
	var r: Dictionary = await Api.account_call({"action": "recover_start", "username": uname})
	if not r.has("ok"):
		UI.toast(Api.account_error(str(r.get("error", ""))))
		return
	var b = await ask(host, "أدخل الرمز", "أُرسل الرمز إلى %s" % str(r.get("hint", "بريدك")), [["الرمز", false], ["كلمة المرور الجديدة", true]], "تغيير كلمة المرور")
	if b == null:
		return
	var r2: Dictionary = await Api.account_call({"action": "recover_finish", "username": uname, "code": b[0], "password": b[1]})
	UI.toast("تم تغيير كلمة المرور، سجّل الدخول ✓" if r2.has("ok") else Api.account_error(str(r2.get("error", ""))))

## نسيت كلمة المرور: اختيار الطريقة
static func recover(host: Node) -> void:
	UI.sheet("استعادة الحساب", [
		{"text": "عندي رمز استرداد", "icon": "link", "cb": func(): recover_by_code(host)},
		{"text": "طلب استعادة من المطوّر", "icon": "shield-check", "cb": func(): request_dev(host)},
		{"text": "رمز عبر البريد", "icon": "message-square", "cb": func(): recover_by_email(host)}])

static func recover_by_code(host: Node) -> void:
	var a = await ask(host, "رمز الاسترداد", "اكتب اسم المستخدم ورمز الاسترداد الذي حفظته وكلمة مرور جديدة.", [["اسم المستخدم", false], ["رمز الاسترداد XXXX-XXXX-…", false], ["كلمة المرور الجديدة", true]], "تغيير كلمة المرور")
	if a == null:
		return
	var r: Dictionary = await Api.recovery_call({"action": "code_reset", "username": str(a[0]).to_lower(), "code": a[1], "password": a[2]})
	UI.toast("تم تغيير كلمة المرور، سجّل الدخول ✓" if r.has("ok") else Api.account_error(str(r.get("error", ""))))

static func request_dev(host: Node) -> void:
	var a = await ask(host, "طلب استعادة", "اكتب اسم المستخدم وما يثبت أنك صاحب الحساب (مثلاً: أسماء أصدقائك أو آخر ما كتبته). سيراجعه المطوّر ويعطيك كلمة مرور مؤقتة.", [["اسم المستخدم", false], ["ما يثبت أنك صاحب الحساب", false]], "إرسال الطلب")
	if a == null or a[0] == "" or str(a[1]).length() < 3:
		return
	UI.toast("تم إرسال طلبك للمطوّر" if await Api.request_recovery(a[0], a[1]) else "تعذر إرسال الطلب، حاول لاحقاً")

## إنشاء رمز استرداد جديد (من الإعدادات) ويُعرض مرة واحدة
static func make_code(host: Node) -> void:
	if await Api.has_recovery_code():
		UI.confirm("لديك رمز استرداد. إنشاء رمز جديد يُبطل القديم. متابعة؟", "إنشاء رمز جديد", func(): _show_new_code(host), false)
	else:
		_show_new_code(host)

static func _show_new_code(host: Node) -> void:
	var code: String = await Api.generate_recovery_code()
	if code == "":
		UI.toast("تعذر إنشاء الرمز")
		return
	DisplayServer.clipboard_set(code)
	await ask(host, "رمز الاسترداد الخاص بك", "احفظه الآن في مكان آمن (صوّر الشاشة أو اكتبه). لن يظهر مرة ثانية. نُسخ إلى الحافظة.\n\n" + code, [], "حفظته")
