extends Control
## اختيار الخط بمعاينة حيّة لكل خط (بطاقات تُسحب بالإصبع)

class Preview extends Control:
	var fr: Font
	var fb: Font
	var selected := false
	func _init(pair: Array) -> void:
		fr = pair[0]
		fb = pair[1]
		custom_minimum_size = Vector2(340, 470)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_style_box(UI.box(UI.PANEL, 26, UI.GOLD if selected else UI.LINE, 4 if selected else 2), Rect2(Vector2.ZERO, size))
		draw_style_box(UI.box(UI.CARD2, 20), Rect2(18, 40, w - 70, 96))
		draw_string(fr, Vector2(36, 82), "مرحباً، كيف حالك؟", HORIZONTAL_ALIGNMENT_LEFT, w - 100, 28, UI.TEXT)
		draw_string(fr, Vector2(36, 118), "Hello 123 ZenoChat", HORIZONTAL_ALIGNMENT_LEFT, w - 100, 24, UI.MUTED)
		draw_style_box(UI.box(UI.GOLD, 20), Rect2(52, 160, w - 70, 96))
		draw_string(fb, Vector2(70, 202), "رسالة غامقة ومميزة", HORIZONTAL_ALIGNMENT_LEFT, w - 100, 28, Color.WHITE)
		draw_string(fr, Vector2(70, 238), "اجتماع اليوم الساعة 5", HORIZONTAL_ALIGNMENT_LEFT, w - 100, 24, Color(1, 1, 1, 0.85))
		draw_style_box(UI.box(UI.CARD2, 20), Rect2(18, 280, w - 110, 70))
		draw_string(fr, Vector2(36, 324), "تمام، أراك قريباً 👋", HORIZONTAL_ALIGNMENT_LEFT, w - 150, 26, UI.TEXT)
		draw_string(fb, Vector2(24, h - 40), "أ ب ت ث ج ح خ د ذ ر", HORIZONTAL_ALIGNMENT_LEFT, w - 48, 30, UI.TEXT)
		if selected:
			draw_circle(Vector2(w - 36, 24), 16, UI.GOLD)
			draw_polyline(PackedVector2Array([Vector2(w - 44, 24), Vector2(w - 38, 31), Vector2(w - 28, 18)]), Color.WHITE, 4.0, true)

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
	var t := UI.label("الخطوط", 34, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	head.add_child(t)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 30)
	m.add_theme_constant_override("margin_left", 20)
	m.add_theme_constant_override("margin_right", 20)
	m.add_child(head)
	col.add_child(m)
	var hint := UI.label("اسحب لتتصفح، واضغط على خط لتطبيقه", 22, UI.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)
	var sc := preload("res://scripts/kscroll.gd").new()
	sc.horizontal = true
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
	var cur := str(UI.pref("font", "wa"))
	for k in UI.FONT_ORDER:
		var key: String = k
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 10)
		var pv := Preview.new(UI.font_pair(key))
		pv.selected = key == cur
		card.add_child(pv)
		var nm := UI.label(UI.FONT_NAMES[key], 26, UI.TEXT)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(nm)
		var btn := Button.new()
		btn.flat = true
		btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		btn.pressed.connect(func():
			UI.set_font_choice(key)
			get_tree().reload_current_scene())
		pv.add_child(btn)
		Fx.press(btn)
		row.add_child(card)
	Fx.stagger(row, 0.07, 8)
