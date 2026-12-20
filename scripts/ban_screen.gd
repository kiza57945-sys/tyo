class_name BanScreen
extends Control
## شاشة الحظر: تظهر للمحظور بدل التطبيق

signal logout

var status: Label
var box: VBoxContainer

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
	status = UI.label("", 24, UI.CYAN)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(status)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	v.add_child(box)
	_load_appeal()
	var b := UI.button("تسجيل الخروج", func(): logout.emit(), "soft", "log-out")
	b.custom_minimum_size.y = 88
	v.add_child(b)

func _load_appeal() -> void:
	var st: String = await Api.my_appeal()
	for c in box.get_children():
		c.queue_free()
	match st:
		"pending":
			status.text = "طلب المراجعة قيد النظر لدى المطوّر. سنُبقي حسابك كما هو حتى يصدر القرار."
		"rejected":
			status.text = "راجع المطوّر طلبك وكان القرار نهائياً. لا يمكن تقديم طلب آخر."
		_:
			status.text = "إن كنت ترى أن الحظر خاطئ فاطلب مراجعة، وسيصل طلبك إلى المطوّر."
			var f := UI.field("اكتب سبب طلب المراجعة")
			f.max_length = 500
			box.add_child(f)
			box.add_child(UI.button("طلب مراجعة", func():
				if f.text.strip_edges() == "":
					UI.toast("اكتب سبباً أولاً")
					return
				var r: String = await Api.submit_appeal(f.text.strip_edges())
				if r == "" or r == "pending":
					UI.toast("تم إرسال طلبك للمطوّر")
				elif r == "final":
					UI.toast("القرار نهائي ولا يمكن إعادة الطلب")
				else:
					UI.toast("تعذر إرسال الطلب")
				_load_appeal(), "gold", "send"))
