class_name BanScreen
extends Control
## شاشة الحظر: بنفس تصميم شاشة التقييد (شارة، بطاقة، طلب مراجعة)

signal logout

var status: Label
var box: VBoxContainer
var badge: Control

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var top := ColorRect.new()
	top.color = Color("#3d1414")
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 760
	add_child(top)
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var c := CenterContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	v.custom_minimum_size.x = 800
	c.add_child(v)
	badge = Control.new()
	badge.custom_minimum_size = Vector2(800, 330)
	badge.draw.connect(_draw_badge)
	v.add_child(badge)
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UI.CARD
	sb.set_corner_radius_all(36)
	sb.set_content_margin_all(32)
	card.add_theme_stylebox_override("panel", sb)
	v.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 18)
	card.add_child(cv)
	var t := UI.label("تم حظر حسابك", 54, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(t)
	var d := UI.label("بسبب مخالفة شروط الاستخدام بعد مراجعة البلاغات.\nلم يعد بإمكانك إرسال الرسائل أو استخدام الخدمة.", 26, UI.MUTED)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(d)
	status = UI.label("", 24, UI.CYAN)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(status)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	cv.add_child(box)
	_load_appeal()
	var b := UI.button("تسجيل الخروج", func(): logout.emit(), "soft", "log-out")
	b.custom_minimum_size.y = 88
	cv.add_child(b)

func _draw_badge() -> void:
	var ctr := Vector2(400, 165)
	badge.draw_circle(ctr, 150, Color("#d64545", 0.25))
	badge.draw_circle(ctr, 128, Color("#e25555"))
	badge.draw_circle(ctr, 104, Color("#f7e9e9"))
	badge.draw_circle(ctr + Vector2(0, -28), 34, Color("#c9b7b7"))
	badge.draw_circle(ctr + Vector2(0, 52), 58, Color("#c9b7b7"))
	var cl := ctr + Vector2(92, 80)
	badge.draw_circle(cl, 52, Color("#d64545"))
	badge.draw_circle(cl, 40, Color("#fff0f0"))
	badge.draw_arc(cl, 26, 0, TAU, 40, Color("#7a1c1c"), 6.0)
	badge.draw_line(cl + Vector2(-18, 18), cl + Vector2(18, -18), Color("#7a1c1c"), 6.0)
	var w := ctr + Vector2(-190, -90)
	badge.draw_colored_polygon(PackedVector2Array([w + Vector2(0, -52), w + Vector2(56, 44), w + Vector2(-56, 44)]), Color("#f2b705"))
	badge.draw_line(w + Vector2(0, -20), w + Vector2(0, 14), Color("#5a4300"), 8.0)
	badge.draw_circle(w + Vector2(0, 30), 5, Color("#5a4300"))

func _load_appeal() -> void:
	var st: String = await Api.my_appeal()
	for ch in box.get_children():
		ch.queue_free()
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
