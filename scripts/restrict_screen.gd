extends Control
## شاشة التقييد/الحظر بتصميم عصري: خلفية متدرجة، بطاقة بيضاء، شارة الحساب، عدّاد

signal proceed

var mode := "restrict"   # restrict | ban
var demo := 0            # >0: معاينة تجريبية بعدّاد وهمي
var count: Label
var hero: Control
var box: VBoxContainer
var status: Label
var _t0 := 0.0
var _pal := {}

func _sb(col: Color, r: int, shadow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(r)
	if shadow > 0:
		s.shadow_size = shadow
		s.shadow_color = Color(0, 0, 0, 0.22)
		s.shadow_offset = Vector2(0, 8)
	return s

func _ready() -> void:
	_t0 = Time.get_unix_time_from_system()
	z_index = 200
	var ban := mode == "ban"
	_pal = {"top": Color("#44cf86"), "bot": Color("#12803f"), "acc": Color("#1fa35c"), "dark": Color("#176b3a"), "soft": Color("#e1f1e7")} if not ban else {"top": Color("#f08a78"), "bot": Color("#a82c3a"), "acc": Color("#d9423f"), "dark": Color("#8f2430"), "soft": Color("#fbe6e4")}
	# خلفية متدرجة
	var g := Gradient.new()
	g.colors = PackedColorArray([_pal.top, _pal.bot])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	gt.width = 8
	gt.height = 256
	var bg := TextureRect.new()
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco.draw.connect(func():
		var w := deco.size.x
		var h := deco.size.y
		for e in [[0.08, 0.26, 150, 0.10], [0.95, 0.12, 190, 0.08], [0.85, 0.62, 230, 0.07], [0.05, 0.78, 200, 0.08], [0.5, 0.95, 260, 0.06]]:
			deco.draw_circle(Vector2(w * float(e[0]), h * float(e[1])), float(e[2]), Color(1, 1, 1, float(e[3]))))
	add_child(deco)
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sd in ["left", "right"]:
		m.add_theme_constant_override("margin_" + sd, 34)
	m.add_theme_constant_override("margin_top", 60)
	m.add_theme_constant_override("margin_bottom", 40)
	sc.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	# الشريط العلوي: الشعار والاسم والإعدادات
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	var logo := PanelContainer.new()
	logo.add_theme_stylebox_override("panel", _sb(Color.WHITE, 22))
	logo.custom_minimum_size = Vector2(84, 84)
	var lc := CenterContainer.new()
	lc.add_child(UI.icon_rect("message-square", 46, _pal.acc))
	logo.add_child(lc)
	hb.add_child(logo)
	var nm := UI.label("ZenoChat", 40, Color.WHITE)
	nm.add_theme_font_override("font", UI.font_black)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(nm)
	hb.add_child(UI.icon_rect("settings", 54, Color(1, 1, 1, 0.9)))
	v.add_child(hb)
	hero = Control.new()
	hero.custom_minimum_size = Vector2(0, 400)
	hero.draw.connect(_draw_hero)
	v.add_child(hero)
	# البطاقة
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _sb(Color("#f3f8f5") if not ban else Color("#fdf3f2"), 56, 30))
	v.add_child(card)
	var cm := MarginContainer.new()
	for sd in ["left", "right"]:
		cm.add_theme_constant_override("margin_" + sd, 30)
	cm.add_theme_constant_override("margin_top", 38)
	cm.add_theme_constant_override("margin_bottom", 34)
	card.add_child(cm)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 20)
	cm.add_child(cv)
	var title := RichTextLabel.new()
	title.bbcode_enabled = true
	title.fit_content = true
	title.scroll_active = false
	title.add_theme_font_override("normal_font", UI.font_black)
	title.add_theme_font_size_override("normal_font_size", 66)
	title.add_theme_color_override("default_color", Color("#14201a"))
	title.text = "[center]تم [color=#%s]%s[/color] حسابك[/center]" % [str(_pal.acc.to_html(false)), "حظر" if ban else "تقييد"]
	cv.add_child(title)
	var why := str(Api.me.get("restrict_reason", "")) if demo <= 0 else "هذه معاينة تجريبية فقط"
	var sub := "بسبب مخالفة الشروط أو السلوك غير اللائق"
	if not ban and why != "" and why != "null":
		sub += "\n(" + why + ")"
	var d := UI.label(sub, 28, Color("#3a4a41"))
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(d)
	var tb := PanelContainer.new()
	tb.add_theme_stylebox_override("panel", _sb(_pal.soft, 34))
	cv.add_child(tb)
	var tm := MarginContainer.new()
	for sd in ["left", "right", "top", "bottom"]:
		tm.add_theme_constant_override("margin_" + sd, 26)
	tb.add_child(tm)
	if ban:
		box = VBoxContainer.new()
		box.add_theme_constant_override("separation", 14)
		tm.add_child(box)
		status = UI.label("", 25, Color("#5a3a3a"))
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(status)
		_load_appeal()
	else:
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tm.add_child(tv)
		var tl := UI.label("الوقت المتبقي:", 28, Color("#33443a"))
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(tl)
		count = UI.label("", 92, _pal.dark)
		count.add_theme_font_override("font", UI.font_black)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(count)
	if ban:
		cv.add_child(_big_btn("تسجيل الخروج", func(): proceed.emit(), true))
	else:
		cv.add_child(_big_btn("معرفة المزيد", _more, true))
		cv.add_child(_big_btn("متابعة (قراءة فقط)", func(): proceed.emit(), false))
	if not ban:
		_tick()

func _big_btn(text: String, cb: Callable, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 112
	b.add_theme_font_override("font", UI.font_black)
	b.add_theme_font_size_override("font_size", 36)
	var col: Color = _pal.acc if primary else Color(0, 0, 0, 0)
	var s := _sb(col, 56, 14 if primary else 0)
	var s2 := _sb(col.darkened(0.12) if primary else Color(0, 0, 0, 0.06), 56)
	for n in ["normal", "focus"]:
		b.add_theme_stylebox_override(n, s)
	for n in ["hover", "pressed"]:
		b.add_theme_stylebox_override(n, s2)
	var fc: Color = Color.WHITE if primary else _pal.dark
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(n, fc)
	b.pressed.connect(cb)
	return b

func _more() -> void:
	UI.sheet("عن التقييد المؤقت", [
		{"text": "يُقيَّد الحساب مؤقتاً عند الاشتباه بسلوك مخالف (رسائل مزعجة، تكرار، بلاغات)", "icon": "shield-check", "cb": func(): pass},
		{"text": "خلال التقييد يمكنك القراءة فقط، ويعود الإرسال تلقائياً بانتهاء الوقت", "icon": "eye", "cb": func(): pass},
		{"text": "تكرار المخالفات يطيل مدة التقييد وقد ينتهي بالحظر", "icon": "ban", "cb": func(): pass}])

func _draw_hero() -> void:
	var cx := hero.size.x / 2.0
	var ctr := Vector2(cx, 200)
	var ban := mode == "ban"
	hero.draw_circle(ctr + Vector2(0, 10), 188, Color(1, 1, 1, 0.14))
	hero.draw_circle(ctr, 170, Color(1, 1, 1, 0.22))
	hero.draw_circle(ctr + Vector2(0, 8), 150, Color(0, 0, 0, 0.18))
	hero.draw_circle(ctr, 150, _pal.dark)
	hero.draw_circle(ctr, 132, Color("#eaf3ee") if not ban else Color("#f7e9e9"))
	var sil := Color("#c3d3c9") if not ban else Color("#d4bcbc")
	hero.draw_circle(ctr + Vector2(0, -36), 44, sil)
	hero.draw_circle(ctr + Vector2(0, 76), 78, sil)
	hero.draw_circle(ctr + Vector2(0, -36), 44, Color(1, 1, 1, 0.25), false, 3.0)
	# شارة الساعة/المنع
	var cl := ctr + Vector2(126, 104)
	var badge_col := Color("#f6a800") if not ban else Color("#e2403c")
	hero.draw_circle(cl + Vector2(0, 6), 66, Color(0, 0, 0, 0.2))
	hero.draw_circle(cl, 66, badge_col)
	hero.draw_circle(cl, 54, Color("#fffaf0"))
	if ban:
		hero.draw_arc(cl, 34, 0, TAU, 48, Color("#b52a2a"), 9.0)
		hero.draw_line(cl + Vector2(-24, 24), cl + Vector2(24, -24), Color("#b52a2a"), 9.0)
	else:
		hero.draw_arc(cl, 40, 0, TAU, 48, badge_col.darkened(0.1), 5.0)
		hero.draw_line(cl, cl + Vector2(0, -32), Color("#2a4a38"), 8.0)
		hero.draw_line(cl, cl + Vector2(24, 12), Color("#2a4a38"), 8.0)
		hero.draw_circle(cl, 6, Color("#2a4a38"))
	# مثلث التحذير
	var w := ctr + Vector2(-230, -96)
	var tri := PackedVector2Array([w + Vector2(0, -64), w + Vector2(70, 56), w + Vector2(-70, 56)])
	hero.draw_colored_polygon(tri + PackedVector2Array([Vector2(0, 8), Vector2(0, 8), Vector2(0, 8)]), Color(0, 0, 0, 0.18))
	hero.draw_colored_polygon(tri, Color("#ffc21a"))
	hero.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color("#ffc21a").darkened(0.1), 6.0)
	hero.draw_line(w + Vector2(0, -22), w + Vector2(0, 20), Color("#3a2c00"), 10.0)
	hero.draw_circle(w + Vector2(0, 38), 7, Color("#3a2c00"))
	# شرطة زخرفية
	hero.draw_line(ctr + Vector2(-110, -150), ctr + Vector2(-80, -190), Color("#ffc21a"), 7.0)

func _load_appeal() -> void:
	var st := "none"
	if demo <= 0:
		st = await Api.my_appeal()
	for ch in box.get_children():
		if ch != status:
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
			box.add_child(_big_btn("طلب مراجعة", func():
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
				_load_appeal(), true))

func _tick() -> void:
	var s := Api.restricted_left() if demo <= 0 else maxi(0, demo - int(Time.get_unix_time_from_system() - _t0))
	count.text = "%02d:%02d:%02d" % [s / 3600, (s % 3600) / 60, s % 60]
	if s <= 0:
		proceed.emit()

func _process(_d: float) -> void:
	if count != null and Engine.get_process_frames() % 20 == 0:
		_tick()
