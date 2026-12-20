extends Control
## رؤى القناة (المتابعون / النمو / الوصول) للمشرفين
const KScroll := preload("res://scripts/kscroll.gd")
const C_NET := Color("4c8dff")
const C_JOIN := Color("2fcf78")
const C_LEAVE := Color("ff5d5d")

var conv_id := ""
var data: Dictionary = {}
var body: VBoxContainer
var tab := 0
var tab_btns: Array = []

func _ready() -> void:
	var bg := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, UI.BG2)
	g.set_color(1, UI.BG)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0)
	gt.fill_to = Vector2(0.5, 0.6)
	bg.texture = gt
	bg.stretch_mode = TextureRect.STRETCH_SCALE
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
	var t := UI.label("رؤى القناة", 30, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var tabs_wrap := MarginContainer.new()
	for sd in ["left", "right"]:
		tabs_wrap.add_theme_constant_override("margin_" + sd, 18)
	for sd in ["top", "bottom"]:
		tabs_wrap.add_theme_constant_override("margin_" + sd, 12)
	col.add_child(tabs_wrap)
	var seg := PanelContainer.new()
	seg.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 26, UI.LINE, 1))
	tabs_wrap.add_child(seg)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	seg.add_child(tabs)
	var names := ["المتابعون", "النمو", "الوصول"]
	for i in names.size():
		var idx := i
		var b := UI.button(names[i], func(): _set_tab(idx), "soft")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
		tab_btns.append(b)
	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sd in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + sd, 18)
	for sd in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + sd, 6)
	scroll.add_child(pad)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	pad.add_child(body)
	body.add_child(UI.label("جارٍ التحميل…", 22, UI.MUTED))
	var d = await Api.rpc_data("channel_insights", {"p_conv": conv_id, "p_days": 30})
	if typeof(d) != TYPE_DICTIONARY:
		_clear()
		body.add_child(UI.label("تعذّر تحميل الرؤى (للمشرفين فقط)", 22, UI.MUTED))
		return
	data = d
	_render()

func _set_tab(i: int) -> void:
	tab = i
	_render()

func _clear() -> void:
	for c in body.get_children():
		c.queue_free()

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

func _big(v: Control, num: String, sub: String) -> void:
	var n := UI.label(num, 46, UI.TEXT)
	n.add_theme_font_override("font", UI.font_black)
	v.add_child(n)
	v.add_child(UI.label(sub, 20, UI.MUTED))

func _render() -> void:
	_clear()
	for i in tab_btns.size():
		var tb: Button = tab_btns[i]
		var on := i == tab
		var sb := UI.box(UI.GOLD if on else Color(0, 0, 0, 0), 22)
		for st in ["normal", "hover", "pressed", "focus"]:
			tb.add_theme_stylebox_override(st, sb)
		tb.add_theme_color_override("font_color", Color.WHITE if on else UI.MUTED)
		tb.add_theme_color_override("font_hover_color", Color.WHITE if on else UI.MUTED)
		tb.add_theme_color_override("font_pressed_color", Color.WHITE)
		tb.add_theme_color_override("font_focus_color", Color.WHITE if on else UI.MUTED)
	if data.is_empty():
		return
	var total := int(data.get("total", 0))
	var joins := int(data.get("joins", 0))
	var leaves := int(data.get("leaves", 0))
	var net := joins - leaves
	var series: Array = data.get("series", [])
	if tab == 0:
		var c := _card()
		var before := total - net
		var pct := 0.0
		if before > 0:
			pct = net * 100.0 / before
		_big(c, str(total), "إجمالي المتابعين")
		var chg := UI.label("%s%.1f%% خلال آخر 30 يومًا" % ["+" if pct >= 0 else "", pct], 22, C_JOIN if pct >= 0 else C_LEAVE)
		c.add_child(chg)
		var c2 := _card()
		c2.add_child(UI.label("آخر 7 أيام", 24, UI.TEXT))
		var j7 := 0
		var l7 := 0
		for i in range(max(0, series.size() - 7), series.size()):
			j7 += int(series[i].j)
			l7 += int(series[i].l)
		c2.add_child(UI.label("انضم %d  ·  غادر %d" % [j7, l7], 22, UI.MUTED))
	elif tab == 1:
		var c := _card()
		c.add_child(UI.label("آخر 30 يومًا", 22, UI.MUTED))
		c.add_child(_stat_row("صافي المتابعين", net, C_NET))
		c.add_child(_stat_row("المتابعون (انضمام)", joins, C_JOIN))
		c.add_child(_stat_row("إلغاء المتابعة", -leaves, C_LEAVE))
		var ch := LineChart.new()
		ch.series = series
		ch.custom_minimum_size = Vector2(0, 300)
		c.add_child(ch)
	else:
		var posts: Array = data.get("posts", [])
		var c := _card()
		var views := 0
		for p in posts:
			views += int(p.views)
		_big(c, str(int(data.get("readers", 0))), "حسابات وصلت إليها المنشورات (آخر 30 يومًا)")
		var rd := int(data.get("readers", 0))
		var pc := int(data.get("posts_count", 0))
		c.add_child(UI.label("%d منشور  ·  %d مشاهدة إجمالًا" % [pc, views], 22, UI.MUTED))
		var dn := Donut.new()
		dn.a = rd
		dn.b = max(0, total - rd)
		dn.custom_minimum_size = Vector2(0, 220)
		c.add_child(dn)
		c.add_child(UI.label("● قرأوا  %d      ● لم يصلهم  %d" % [dn.a, dn.b], 20, UI.MUTED))
		var c3 := _card()
		c3.add_child(UI.label("أكثر المنشورات مشاهدة", 24, UI.TEXT))
		var sorted := posts.duplicate()
		sorted.sort_custom(func(a, b): return int(a.views) > int(b.views))
		var mx := 1
		if sorted.size() > 0:
			mx = max(1, int(sorted[0].views))
		for i in min(6, sorted.size()):
			var p = sorted[i]
			var label := str(p.body)
			if label == "":
				label = "[%s]" % str(p.kind)
			c3.add_child(_bar(label, int(p.views), mx))
		if sorted.is_empty():
			c3.add_child(UI.label("لا منشورات بعد", 20, UI.MUTED))

func _stat_row(text: String, v: int, col: Color) -> Control:
	var h := HBoxContainer.new()
	var dot := UI.label("●", 22, col)
	h.add_child(dot)
	var l := UI.label(text, 22, UI.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(UI.label(str(v), 24, UI.TEXT))
	return h

func _bar(text: String, v: int, mx: int) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var h := HBoxContainer.new()
	var l := UI.label(text, 20, UI.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	h.add_child(l)
	h.add_child(UI.label(str(v), 20, UI.MUTED))
	col.add_child(h)
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.max_value = mx
	pb.value = v
	pb.custom_minimum_size = Vector2(0, 10)
	pb.add_theme_stylebox_override("background", UI.box(UI.LINE, 6))
	pb.add_theme_stylebox_override("fill", UI.box(UI.CYAN, 6))
	col.add_child(pb)
	return col

class LineChart extends Control:
	var series: Array = []
	func _draw() -> void:
		var n := series.size()
		if n < 2:
			return
		var w := size.x
		var h := size.y - 30.0
		var mx := 1
		var mn := 0
		var net: Array = []
		var acc := 0
		for s in series:
			var nv := int(s.j) - int(s.l)
			net.append(nv)
			mx = max(mx, int(s.j), int(s.l), nv)
			mn = min(mn, nv)
		var rng := float(mx - mn)
		if rng <= 0.0:
			rng = 1.0
		for g in 4:
			var y := h * g / 3.0
			draw_line(Vector2(0, y), Vector2(w, y), UI.LINE, 1.0)
		_line(net, Color("4c8dff"), w, h, mn, rng)
		var js: Array = []
		var ls: Array = []
		for s in series:
			js.append(int(s.j))
			ls.append(-int(s.l))
		_line(js, Color("2fcf78"), w, h, mn, rng)
		_line(ls, Color("ff5d5d"), w, h, mn, rng)
		var f := UI.font
		draw_string(f, Vector2(0, size.y - 4), str(series[0].d).substr(5), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.MUTED)
		draw_string(f, Vector2(w - 70, size.y - 4), str(series[n - 1].d).substr(5), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.MUTED)
	func _line(vals: Array, col: Color, w: float, h: float, mn: int, rng: float) -> void:
		var pts := PackedVector2Array()
		for i in vals.size():
			var x := w * i / float(vals.size() - 1)
			var y := h - (float(vals[i]) - mn) / rng * h
			pts.append(Vector2(x, y))
		draw_polyline(pts, col, 3.0, true)

class Donut extends Control:
	var a := 0
	var b := 0
	func _draw() -> void:
		var t := a + b
		var c := size / 2.0
		var r: float = min(size.x, size.y) / 2.0 - 12.0
		if t <= 0:
			draw_arc(c, r, 0, TAU, 64, UI.LINE, 22.0, true)
			return
		var sa := TAU * a / float(t)
		draw_arc(c, r, -PI / 2, -PI / 2 + TAU, 64, Color("8a8f98"), 22.0, true)
		if a > 0:
			draw_arc(c, r, -PI / 2, -PI / 2 + sa, 64, Color("4c8dff"), 22.0, true)
