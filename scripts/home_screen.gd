extends Control
## قائمة المحادثات

signal open_chat(conv)
signal open_people(group_mode)
signal open_profile

var list: VBoxContainer
var empty_box: Control
var timer: Timer
var busy := false

func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)

	var head_bg := UI.header_bar()
	col.add_child(head_bg)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head_bg.add_child(head)
	var crown := TextureRect.new()
	crown.texture = UI.icon("crown")
	crown.custom_minimum_size = Vector2(40, 40)
	crown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crown.modulate = UI.GOLD
	crown.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(crown)
	var title := UI.label("مجلس", 36, UI.TEXT)
	title.add_theme_font_override("font", UI.font_black)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UI.icon_button("users-round", func(): open_people.emit(true)))
	var me := Button.new()
	me.custom_minimum_size = Vector2(76, 76)
	for s in ["normal", "hover", "pressed"]:
		me.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	me.pressed.connect(func(): open_profile.emit())
	var av := UI.avatar(Api.me, 56)
	av.position = Vector2(10, 10)
	me.add_child(av)
	head.add_child(me)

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
	var el := UI.label("لا توجد محادثات بعد\nاضغط الزر الذهبي لتبدأ محادثة", 24, UI.MUTED)
	el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_box.add_child(el)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 160
	inner.add_child(spacer)
	spacer.add_sibling(empty_box)
	empty_box.add_theme_constant_override("separation", 18)

	# زر عائم لمحادثة جديدة
	var fab := UI.button("", func(): open_people.emit(false), "gold", "pencil")
	fab.custom_minimum_size = Vector2(104, 104)
	for s in ["normal", "hover", "pressed"]:
		var st := UI.box(UI.GOLD if s != "pressed" else UI.GOLD_DARK, 52)
		st.shadow_color = Color(0, 0, 0, 0.5)
		st.shadow_size = 12
		fab.add_theme_stylebox_override(s, st)
	fab.add_theme_constant_override("icon_max_width", 44)
	fab.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	fab.offset_left = 32
	fab.offset_bottom = -36
	fab.offset_top = -140
	fab.offset_right = 136
	fab.grow_horizontal = Control.GROW_DIRECTION_END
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
	show_conversations(convs)

func show_conversations(convs: Array) -> void:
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
