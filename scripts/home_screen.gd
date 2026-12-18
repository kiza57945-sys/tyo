extends Control
## قائمة المحادثات

signal open_chat(conv)
signal open_people(group_mode)
signal open_profile

var list: VBoxContainer
var empty_box: Control
var timer: Timer
var busy := false
var chip_all: Button
var chip_groups: Button
var only_groups := false
var all_convs: Array = []

func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)

	var head_bg := UI.header_bar()
	var hst := UI.box(Color(0, 0, 0, 0), 0)
	hst.content_margin_left = 18
	hst.content_margin_right = 18
	hst.content_margin_top = 14
	hst.content_margin_bottom = 6
	head_bg.add_theme_stylebox_override("panel", hst)
	col.add_child(head_bg)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head_bg.add_child(head)
	var me := Button.new()
	me.custom_minimum_size = Vector2(76, 76)
	for st in ["normal", "hover", "pressed"]:
		me.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	me.pressed.connect(func(): open_profile.emit())
	var av := UI.avatar(Api.me, 60)
	av.position = Vector2(8, 8)
	me.add_child(av)
	head.add_child(me)
	var mark := TextureRect.new()
	mark.texture = UI.icon("logo")
	mark.custom_minimum_size = Vector2(52, 52)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(mark)
	var name_row := HBoxContainer.new()
	name_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	name_row.add_theme_constant_override("separation", 0)
	name_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var zeno := UI.label("Zeno", 36, UI.TEXT)
	zeno.add_theme_font_override("font", UI.font_black)
	var chat := UI.label("Chat", 36, UI.CYAN)
	chat.add_theme_font_override("font", UI.font_black)
	name_row.add_child(zeno)
	name_row.add_child(chat)
	head.add_child(name_row)
	head.add_child(UI.icon_button("search", func(): open_people.emit(false)))

	# أزرار التصفية: الكل / المجموعات
	var chips_wrap := MarginContainer.new()
	chips_wrap.add_theme_constant_override("margin_left", 18)
	chips_wrap.add_theme_constant_override("margin_right", 18)
	chips_wrap.add_theme_constant_override("margin_top", 8)
	chips_wrap.add_theme_constant_override("margin_bottom", 10)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 12)
	chip_all = UI.button("الكل", func(): _set_filter(false), "ghost")
	chip_groups = UI.button("المجموعات", func(): _set_filter(true), "ghost")
	for c in [chip_all, chip_groups]:
		c.custom_minimum_size = Vector2(170, 64)
		chips.add_child(c)
	chips_wrap.add_child(chips)
	col.add_child(chips_wrap)
	_style_chips()

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	inner.add_child(list)

	empty_box = VBoxContainer.new()
	empty_box.visible = false
	var ic := TextureRect.new()
	ic.texture = UI.icon("messages-square")
	ic.custom_minimum_size = Vector2(90, 90)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.modulate = UI.LINE
	empty_box.add_child(ic)
	var el := UI.label("لا توجد محادثات بعد\nاضغط الزر الأزرق لتبدأ محادثة", 24, UI.MUTED)
	el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_box.add_child(el)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 160
	inner.add_child(spacer)
	spacer.add_sibling(empty_box)
	empty_box.add_theme_constant_override("separation", 18)

	col.add_child(_bottom_nav())

	# زر عائم لمحادثة جديدة
	var fab := UI.button("", func(): open_people.emit(false), "gold", "pencil")
	fab.custom_minimum_size = Vector2(104, 104)
	for s in ["normal", "hover", "pressed"]:
		var st := UI.box(UI.GOLD if s != "pressed" else UI.GOLD_DARK, 52)
		st.shadow_color = Color(0, 0, 0, 0.5)
		st.shadow_size = 12
		fab.add_theme_stylebox_override(s, st)
	fab.add_theme_constant_override("icon_max_width", 44)
	fab.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fab.offset_left = -136
	fab.offset_right = -32
	fab.offset_top = -262
	fab.offset_bottom = -158
	fab.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	fab.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(fab)

	timer = Timer.new()
	timer.wait_time = 4.0
	timer.timeout.connect(refresh)
	add_child(timer)
	timer.start()
	refresh()

func refresh() -> void:
	if busy:
		return
	busy = true
	var convs: Array = await Api.my_conversations()
	busy = false
	if not is_inside_tree():
		return
	all_convs = convs
	show_conversations(convs)

func _set_filter(groups: bool) -> void:
	only_groups = groups
	_style_chips()
	show_conversations(all_convs)

func _style_chips() -> void:
	for pair in [[chip_all, not only_groups], [chip_groups, only_groups]]:
		var on: bool = pair[1]
		var st := UI.box(UI.GOLD if on else UI.CARD, 32)
		for k in ["normal", "hover", "pressed"]:
			pair[0].add_theme_stylebox_override(k, st)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			pair[0].add_theme_color_override(k, UI.INK if on else UI.MUTED)

func _bottom_nav() -> Control:
	var bar := PanelContainer.new()
	var st := UI.box(UI.PANEL, 0)
	st.border_width_top = 1
	st.border_color = UI.LINE
	st.content_margin_top = 10
	st.content_margin_bottom = 12
	bar.add_theme_stylebox_override("panel", st)
	var row := HBoxContainer.new()
	bar.add_child(row)
	var items := [["settings", "الإعدادات", func(): open_profile.emit(), false],
		["users-round", "المجموعات", func(): open_people.emit(true), false],
		["message-circle", "المحادثات", func(): pass, true]]
	for it in items:
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 96
		for k in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
		b.pressed.connect(it[2])
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tint: Color = UI.CYAN if it[3] else UI.MUTED
		var ic := TextureRect.new()
		ic.texture = UI.icon(it[0])
		ic.custom_minimum_size = Vector2(40, 40)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.modulate = tint
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ic)
		var l := UI.label(it[1], 20, tint)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		b.add_child(v)
		row.add_child(b)
	return bar

func show_conversations(all: Array) -> void:
	var convs: Array = all.filter(func(c): return not only_groups or bool(c.get("is_group", false)))
	for c in list.get_children():
		c.queue_free()
	empty_box.visible = convs.is_empty()
	for i in convs.size():
		list.add_child(_row(convs[i]))
		if i < convs.size() - 1:
			var d := UI.divider()
			d.modulate = Color(1, 1, 1, 0.8)
			var wrap := MarginContainer.new()
			wrap.add_theme_constant_override("margin_right", 126)
			wrap.add_child(d)
			list.add_child(wrap)

func _row(c: Dictionary) -> Control:
	var b := Button.new()
	b.custom_minimum_size.y = 118
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(0, 0, 0, 0)
	var press := StyleBoxFlat.new()
	press.bg_color = UI.CARD
	for s in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(s, flat)
	b.add_theme_stylebox_override("pressed", press)
	b.pressed.connect(func(): open_chat.emit(c))

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 22
	row.offset_right = -22
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)

	var av := UI.avatar(c, 84)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(av)

	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 2)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_l := UI.label(str(c.title), 28, UI.TEXT)
	name_l.clip_text = true
	name_l.add_theme_font_override("font", UI.font_black)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(name_l)
	var last := UI.label(str(c.last) if c.last != "" else "ابدأ المحادثة", 22, UI.MUTED)
	last.clip_text = true
	last.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	last.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(last)
	row.add_child(text)

	var t := UI.label(UI.local_hm(str(c.time)), 20, UI.MUTED)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(t)
	return b
