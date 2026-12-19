class_name BanScreen
extends Control
## شاشة الحظر: تظهر للمحظور بدل التطبيق

signal logout

func _ready() -> void:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	v.custom_minimum_size.x = 760
	c.add_child(v)
	var ic := CenterContainer.new()
	ic.add_child(UI.icon_rect("ban", 150, UI.DANGER))
	v.add_child(ic)
	var t := UI.label("تم حظر حسابك", 52, UI.TEXT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_override("font", UI.font_black)
	v.add_child(t)
	var d := UI.label("تم تقييد هذا الحساب بسبب مخالفة شروط الاستخدام بعد مراجعة بلاغات من مستخدمين.\nلم يعد بإمكانك إرسال الرسائل أو استخدام الخدمة.\nإن كنت ترى أن هذا خطأ فتواصل مع مطوّر التطبيق.", 26, UI.MUTED)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(d)
	var b := UI.button("تسجيل الخروج", func(): logout.emit(), "soft", "log-out")
	b.custom_minimum_size.y = 88
	v.add_child(b)
