extends Control
## قائمة المحادثات

signal open_chat(conv)
signal open_people(group_mode)
signal open_profile

var list: VBoxContainer
var empty_label: Label
var timer: Timer
var busy := false

func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)

	# الشريط العلوي
	var head_bg := PanelContainer.new()
	head_bg.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 0))
	col.add_child(head_bg)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head_bg.add_child(head)
	var crown := TextureRect.new()
	crown.texture = UI.icon("crown")
	crown.custom_minimum_size = Vector2(52, 52)
	crown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crown.modulate = UI.GOLD
	head.add_child(crown)
	var title := UI.label("مجلس", 44, UI.GOLD)
	title.add_theme_font_override("font", UI.font_black)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UI.icon_button("users", func(): open_people.emit(true)))
	var me := Button.new()
	me.custom_minimum_size = Vector2(84, 84)
	for s in ["normal", "hover", "pressed"]:
		me.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	me.pressed.connect(func(): open_profile.emit())
	var av := UI.avatar(Api.me.get("avatar", "cat"), Api.me.get("avatar_color", "f4c04a"), 68)
	av.position = Vector2(8, 8)
	me.add_child(av)
	head.add_child(me)

	# القائمة
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 20)
	scroll.add_child(pad)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 12)
	pad.add_child(inner)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	inner.add_child(list)
	empty_label = UI.label("لا توجد محادثات بعد.\nاضغط زر البحث عن أصدقاء وابدأ.", 28, UI.MUTED)
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_label.visible = false
	inner.add_child(empty_label)

	# زر أصدقاء جديد
	var foot := PanelContainer.new()
	foot.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 0))
	col.add_child(foot)
	var fb := UI.button("ابحث عن أصدقاء", func(): open_people.emit(false), UI.GOLD, "user-plus")
	fb.custom_minimum_size.y = 96
	foot.add_child(fb)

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
	for c in list.get_children():
		c.queue_free()
	empty_label.visible = convs.is_empty()
	for c in convs:
		list.add_child(_row(c))

func _row(c: Dictionary) -> Control:
	var b := Button.new()
	b.custom_minimum_size.y = 116
	var st := UI.box(UI.CARD, 28, Color(UI.GOLD, 0.15), 1)
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, st)
	b.pressed.connect(func(): open_chat.emit(c))

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16
	row.offset_right = -16
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)

	var av := UI.avatar(c.avatar, c.color, 80)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(av)

	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_l := UI.label(c.title, 30)
	name_l.clip_text = true
	name_l.add_theme_font_override("font", UI.font_black)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(name_l)
	var last := UI.label(c.last if c.last != "" else "ابدأ المحادثة", 24, UI.MUTED)
	last.clip_text = true
	last.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	last.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(last)
	row.add_child(text)

	var t := UI.label(UI.local_hm(str(c.time)), 22, UI.MUTED)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(t)
	return b
