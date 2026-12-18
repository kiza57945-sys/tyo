extends Control
## البحث عن أصدقاء وبدء محادثة، أو إنشاء مجموعة

signal closed
signal chat_ready(conv)

var group_mode := false
var search: LineEdit
var list: VBoxContainer
var group_name: LineEdit
var create_btn: Button
var selected := {} # id -> profile
var query_seq := 0
var timer: Timer

func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)

	var head_bg := PanelContainer.new()
	head_bg.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 0))
	col.add_child(head_bg)
	var head_col := VBoxContainer.new()
	head_col.add_theme_constant_override("separation", 12)
	head_bg.add_child(head_col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head_col.add_child(head)
	head.add_child(UI.icon_button("arrow-right", back))
	var t := UI.label("مجموعة جديدة" if group_mode else "ابحث عن أصدقاء", 36)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	if group_mode:
		group_name = UI.field("اسم المجموعة")
		group_name.max_length = 40
		head_col.add_child(group_name)
	search = UI.field("اكتب اسماً أو اسم مستخدم")
	search.text_changed.connect(_on_text)
	head_col.add_child(search)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 20)
	scroll.add_child(pad)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	pad.add_child(list)

	if group_mode:
		var foot := PanelContainer.new()
		foot.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 0))
		col.add_child(foot)
		create_btn = UI.button("أنشئ المجموعة", _create_group, UI.GOLD, "users-round")
		create_btn.custom_minimum_size.y = 96
		foot.add_child(create_btn)
		_update_create()

	timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.4
	timer.timeout.connect(_run_search)
	add_child(timer)
	_run_search()

func back() -> void:
	closed.emit()

func _on_text(_t: String) -> void:
	timer.start()

func _run_search() -> void:
	query_seq += 1
	var mine := query_seq
	var people: Array = await Api.search_users(search.text)
	if mine != query_seq or not is_inside_tree():
		return
	for c in list.get_children():
		c.queue_free()
	if people.is_empty():
		var l := UI.label("لا يوجد أحد بهذا الاسم", 28, UI.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(l)
		return
	for p in people:
		list.add_child(_row(p))

func _row(p: Dictionary) -> Control:
	var b := Button.new()
	b.custom_minimum_size.y = 108
	var on: bool = selected.has(p.id)
	var st := UI.box(Color(UI.GOLD, 0.16) if on else UI.CARD, 28, UI.GOLD if on else Color(UI.GOLD, 0.15), 2 if on else 1)
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, st)
	b.pressed.connect(func(): _tap(p))

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16
	row.offset_right = -16
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var av := UI.avatar(p.avatar, p.avatar_color, 76)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(av)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n := UI.label(str(p.display_name), 30)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(n)
	var u := UI.label("@" + str(p.username), 22, UI.MUTED)
	u.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(u)
	row.add_child(text)
	var ic := TextureRect.new()
	ic.texture = UI.icon("check" if on else ("plus" if group_mode else "message-circle"))
	ic.custom_minimum_size = Vector2(44, 44)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.modulate = UI.GOLD
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	return b

func _tap(p: Dictionary) -> void:
	if group_mode:
		if selected.has(p.id):
			selected.erase(p.id)
		else:
			selected[p.id] = p
		_update_create()
		_run_search()
		return
	var id: String = await Api.start_direct(str(p.id))
	if id == "":
		UI.toast("تعذر بدء المحادثة")
		return
	chat_ready.emit({"id": id, "is_group": false, "title": str(p.display_name),
		"avatar": p.avatar, "color": p.avatar_color})

func _update_create() -> void:
	create_btn.text = "أنشئ المجموعة (%d)" % selected.size()
	create_btn.disabled = selected.is_empty()

func _create_group() -> void:
	var nm := group_name.text.strip_edges()
	if nm == "":
		UI.toast("اكتب اسماً للمجموعة")
		return
	create_btn.disabled = true
	var id: String = await Api.create_group(nm, selected.keys())
	if id == "":
		create_btn.disabled = false
		UI.toast("تعذر إنشاء المجموعة")
		return
	chat_ready.emit({"id": id, "is_group": true, "title": nm, "avatar": "users-round", "color": "4ecdc4"})
