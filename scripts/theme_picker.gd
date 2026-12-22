extends Control
## اختيار الثيم بمعاينة حيّة (شكل محادثة مصغّر لكل ثيم) كما في واتساب

class Preview extends Control:
	var th: Dictionary
	var selected := false
	func _init(t: Dictionary) -> void:
		th = t
		custom_minimum_size = Vector2(300, 470)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var bg := Color(th.BG)
		var bg2 := Color(th.BG2)
		var gold := Color(th.GOLD)
		draw_style_box(UI.box(bg, 26, Color(th.GOLD) if selected else Color(th.LINE), 4 if selected else 2), Rect2(Vector2.ZERO, size))
		# خلفية متدرجة
		var steps := 24
		for i in steps:
			var c := bg.lerp(bg2, float(i) / steps)
			draw_rect(Rect2(8, 78 + i * (h - 150) / steps, w - 16, (h - 150) / steps + 1), c)
		# الشريط العلوي
		draw_style_box(UI.box(Color(th.PANEL), 22), Rect2(8, 8, w - 16, 62))
		draw_circle(Vector2(w - 40, 39), 18, gold)
		draw_rect(Rect2(w - 150, 28, 90, 10), Color(1, 1, 1, 0.7))
		draw_rect(Rect2(w - 130, 46, 60, 7), Color(1, 1, 1, 0.3))
		# فقاعات
		draw_style_box(UI.box(Color(th.CARD2), 18), Rect2(18, 100, w * 0.58, 52))
		draw_rect(Rect2(32, 118, w * 0.38, 8), Color(1, 1, 1, 0.55))
		draw_style_box(UI.box(gold, 18), Rect2(w - 18 - w * 0.62, 170, w * 0.62, 52))
		draw_rect(Rect2(w - 18 - w * 0.62 + 16, 188, w * 0.4, 8), Color(1, 1, 1, 0.85))
		draw_style_box(UI.box(Color(th.CARD2), 18), Rect2(18, 240, w * 0.45, 52))
		draw_rect(Rect2(32, 258, w * 0.28, 8), Color(1, 1, 1, 0.55))
		draw_style_box(UI.box(gold, 18), Rect2(w - 18 - w * 0.5, 310, w * 0.5, 52))
		draw_rect(Rect2(w - 18 - w * 0.5 + 16, 328, w * 0.3, 8), Color(1, 1, 1, 0.85))
		# شريط الإدخال
		draw_style_box(UI.box(Color(th.CARD), 24), Rect2(10, h - 66, w - 90, 52))
		draw_circle(Vector2(w - 42, h - 40), 26, gold)
		if selected:
			draw_circle(Vector2(36, 36), 18, gold)
			draw_polyline(PackedVector2Array([Vector2(28, 36), Vector2(34, 43), Vector2(45, 29)]), Color.WHITE, 4.0, true)

func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = UI.BG
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(UI.icon_button("arrow-left", func(): queue_free()))
	var t := UI.label("الثيمات", 34, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	head.add_child(t)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 30)
	m.add_theme_constant_override("margin_left", 20)
	m.add_theme_constant_override("margin_right", 20)
	m.add_child(head)
	col.add_child(m)
	var hint := UI.label("اضغط على ثيم لتطبيقه", 22, UI.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.add_theme_constant_override("separation", 22)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_child(row)
	sc.add_child(pad)
	var cur := str(UI.pref("theme", "ocean"))
	for k in UI.THEMES.keys():
		var key: String = k
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 10)
		var pv := Preview.new(UI.THEMES[key])
		pv.selected = key == cur
		card.add_child(pv)
		var nm := UI.label(UI.THEME_NAMES.get(key, key), 26, UI.TEXT)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(nm)
		var btn := Button.new()
		btn.flat = true
		btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		btn.pressed.connect(func():
			UI.apply_theme(key)
			get_tree().reload_current_scene())
		pv.add_child(btn)
		Fx.press(btn)
		row.add_child(card)
	Fx.stagger(row, 0.07, 8)
