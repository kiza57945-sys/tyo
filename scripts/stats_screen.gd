extends Control
## إحصائيات المحادثة: سلسلة الأيام 🔥، من يتكلم أكثر، أنشط ساعات، آخر 14 يوماً
const KScroll := preload("res://scripts/kscroll.gd")
const Insights := preload("res://scripts/insights_screen.gd")

var conv_id := ""
var body: VBoxContainer

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	var head_bg := UI.header_bar()
	col.add_child(head_bg)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head_bg.add_child(head)
	head.add_child(UI.icon_button("arrow-left", func(): queue_free()))
	var t := UI.label("إحصائيات المحادثة", 30, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sd in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + sd, 16)
	scroll.add_child(pad)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	pad.add_child(body)
	body.add_child(UI.label("جارٍ التحميل…", 22, UI.MUTED))
	var d = await Api.rpc_data("chat_stats", {"p_conv": conv_id})
	for c in body.get_children():
		c.queue_free()
	if typeof(d) != TYPE_DICTIONARY:
		body.add_child(UI.label("تعذّر تحميل الإحصائيات", 22, UI.MUTED))
		return
	_render(d)

func _card() -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(UI.CARD, 22, UI.LINE, 1))
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 18)
	p.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	body.add_child(p)
	return v

func _big(v: Control, num: String, sub: String, col := UI.TEXT) -> void:
	var n := UI.label(num, 46, col)
	n.add_theme_font_override("font", UI.font_black)
	v.add_child(n)
	v.add_child(UI.label(sub, 20, UI.MUTED))

func _render(d: Dictionary) -> void:
	var streak := int(d.get("streak", 0))
	var c1 := _card()
	_big(c1, ("🔥 " if streak > 1 else "") + str(streak), "يوم متتالي من المحادثة" if streak > 0 else "ابدأ سلسلة جديدة اليوم!", UI.GOLD)
	var c2 := _card()
	_big(c2, str(int(d.get("total", 0))), "رسالة في %d يوم · %d منها وسائط" % [int(d.get("days", 0)), int(d.get("media", 0))])
	var senders: Array = d.get("senders", [])
	if senders.size() > 0:
		var c3 := _card()
		c3.add_child(UI.label("مَن يتكلم أكثر", 24, UI.TEXT))
		var mx := 1
		for s in senders:
			mx = maxi(mx, int(s.n))
		var helper := Insights.new()
		for i in senders.size():
			c3.add_child(helper._bar(("👑 " if i == 0 else "") + str(senders[i].name), int(senders[i].n), mx))
		helper.free()
	var hours: Array = d.get("hours", [])
	if hours.size() == 24:
		var off := int(Time.get_time_zone_from_system().bias / 60)
		var loc: Array = []
		loc.resize(24)
		var best := 0
		for h in 24:
			loc[(h + off + 24) % 24] = int(hours[h])
		for h in 24:
			if loc[h] > loc[best]:
				best = h
		var c4 := _card()
		c4.add_child(UI.label("أنشط وقت: %s" % _hour(best), 24, UI.TEXT))
		c4.add_child(_bars(loc, UI.CYAN))
	var daily: Array = d.get("daily", [])
	if daily.size() > 0:
		var c5 := _card()
		c5.add_child(UI.label("آخر 14 يوماً", 24, UI.TEXT))
		c5.add_child(_bars(daily, UI.GOLD))

func _hour(h: int) -> String:
	var ap := "ص" if h < 12 else "م"
	var hh := h % 12
	return "%d %s" % [12 if hh == 0 else hh, ap]

func _bars(vals: Array, col: Color) -> Control:
	var c := Bars.new()
	c.vals = vals
	c.col = col
	c.custom_minimum_size = Vector2(0, 110)
	return c

class Bars extends Control:
	var vals: Array = []
	var col := Color.WHITE
	func _draw() -> void:
		var n := vals.size()
		if n == 0:
			return
		var mx := 1
		for v in vals:
			mx = maxi(mx, int(v))
		var gap := 3.0
		var bw := (size.x - gap * (n - 1)) / n
		for i in n:
			var h := maxf(3.0, (size.y - 4.0) * float(vals[i]) / mx)
			draw_rect(Rect2(i * (bw + gap), size.y - h, bw, h), Color(col, 0.35 if int(vals[i]) < mx else 1.0))
