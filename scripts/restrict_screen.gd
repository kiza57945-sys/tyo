extends Control
## شاشة التقييد المؤقت: عدّاد تنازلي ومعلومات، مع إمكانية متابعة القراءة فقط

signal proceed

var count: Label
var demo := 0  # >0: معاينة تجريبية بعدّاد وهمي
var _t0 := 0.0
var badge: Control

func _ready() -> void:
	_t0 = Time.get_unix_time_from_system()
	z_index = 200
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var top := ColorRect.new()
	top.color = Color("#0f3d2c")
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.custom_minimum_size.y = 760
	top.offset_bottom = 760
	add_child(top)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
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
	var t := UI.label("تم تقييد حسابك", 54, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(t)
	var why := str(Api.me.get("restrict_reason", "")) if demo <= 0 else "هذه معاينة تجريبية فقط"
	var d := UI.label("بسبب مخالفة الشروط أو سلوك مشتبه به" + ("\n(" + why + ")" if why != "" and why != "null" else ""), 26, UI.MUTED)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(d)
	var tb := PanelContainer.new()
	var sb2 := StyleBoxFlat.new()
	sb2.bg_color = UI.CARD2
	sb2.set_corner_radius_all(24)
	sb2.set_content_margin_all(22)
	tb.add_theme_stylebox_override("panel", sb2)
	cv.add_child(tb)
	var tv := VBoxContainer.new()
	tb.add_child(tv)
	var tl := UI.label("الوقت المتبقي:", 24, UI.MUTED)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(tl)
	count = UI.label("", 76, UI.CYAN)
	count.add_theme_font_override("font", UI.font_black)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(count)
	cv.add_child(UI.button("معرفة المزيد", func():
		UI.sheet("عن التقييد المؤقت", [
			{"text": "يُقيَّد الحساب مؤقتاً عند الاشتباه بسلوك مخالف (رسائل مزعجة، تكرار، بلاغات)", "icon": "shield-check", "cb": func(): pass},
			{"text": "خلال التقييد يمكنك القراءة فقط، ويعود الإرسال تلقائياً بانتهاء الوقت", "icon": "eye", "cb": func(): pass},
			{"text": "تكرار المخالفات يطيل مدة التقييد وقد ينتهي بالحظر", "icon": "ban", "cb": func(): pass}]), "gold", "shield-check"))
	cv.add_child(UI.button("متابعة (قراءة فقط)", func(): proceed.emit(), "soft", "eye"))
	_tick()

func _draw_badge() -> void:
	var ctr := Vector2(400, 165)
	badge.draw_circle(ctr, 150, Color("#17a05f", 0.25))
	badge.draw_circle(ctr, 128, Color("#1fbf72"))
	badge.draw_circle(ctr, 104, Color("#e9f5ee"))
	badge.draw_circle(ctr + Vector2(0, -28), 34, Color("#b7c9bf"))
	badge.draw_circle(ctr + Vector2(0, 52), 58, Color("#b7c9bf"))
	var cl := ctr + Vector2(92, 80)
	badge.draw_circle(cl, 52, Color("#f2b705"))
	badge.draw_circle(cl, 40, Color("#fff4d0"))
	badge.draw_line(cl, cl + Vector2(0, -26), Color("#5a4300"), 6.0)
	badge.draw_line(cl, cl + Vector2(18, 10), Color("#5a4300"), 6.0)
	var w := ctr + Vector2(-190, -90)
	badge.draw_colored_polygon(PackedVector2Array([w + Vector2(0, -52), w + Vector2(56, 44), w + Vector2(-56, 44)]), Color("#f2b705"))
	badge.draw_line(w + Vector2(0, -20), w + Vector2(0, 14), Color("#5a4300"), 8.0)
	badge.draw_circle(w + Vector2(0, 30), 5, Color("#5a4300"))

func _tick() -> void:
	var s := Api.restricted_left() if demo <= 0 else maxi(0, demo - int(Time.get_unix_time_from_system() - _t0))
	count.text = "%02d:%02d:%02d" % [s / 3600, (s % 3600) / 60, s % 60]
	if s <= 0:
		proceed.emit()

func _process(_d: float) -> void:
	if Engine.get_process_frames() % 20 == 0:
		_tick()
