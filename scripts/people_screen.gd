extends Control
## البحث عن أشخاص: محادثة جديدة (direct)، إنشاء مجموعة (group)، أو إضافة أعضاء لمحادثة (add)
const KScroll := preload("res://scripts/kscroll.gd")

signal closed
signal chat_ready(conv)
signal added

var mode := "direct"
var conv_id := ""
var search: LineEdit
var list: VBoxContainer
var group_name: LineEdit
var create_btn: Button
var selected := {} # id -> profile
var query_seq := 0
var timer: Timer
var people: Array = []

func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)

	var head_bg := UI.header_bar()
	col.add_child(head_bg)
	var head_col := VBoxContainer.new()
	head_col.add_theme_constant_override("separation", 12)
	head_bg.add_child(head_col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head_col.add_child(head)
	head.add_child(UI.icon_button("arrow-left", back))
	var titles := {"direct": "محادثة جديدة", "group": "مجموعة جديدة", "add": "إضافة أعضاء"}
	var t := UI.label(titles.get(mode, ""), 30, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	if mode == "group":
		group_name = UI.field("اسم المجموعة")
		group_name.max_length = 60
		head_col.add_child(group_name)
	search = UI.field("اكتب اسم المستخدم كاملًا (مثل zeno_ai)")
	search.text_changed.connect(_on_text)
	head_col.add_child(search)

	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	scroll.add_child(list)

	if mode != "direct":
		var foot := PanelContainer.new()
		var fst := UI.box(UI.PANEL, 0)
		fst.border_width_top = 1
		fst.border_color = UI.LINE
		fst.set_content_margin_all(14)
		foot.add_theme_stylebox_override("panel", fst)
		col.add_child(foot)
		create_btn = UI.button("", _confirm, "gold", "users-round" if mode == "group" else "user-plus")
		create_btn.custom_minimum_size.y = 84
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
	var found: Array = await Api.search_users(search.text)
	if mine != query_seq or not is_inside_tree():
		return
	people = found
	render()

func render() -> void:
	for c in list.get_children():
		c.queue_free()
	if people.is_empty():
		var l := UI.label("اكتب اسم المستخدم كاملًا للعثور على الشخص" if search.text.strip_edges().length() < 3 else "لا يوجد مستخدم بهذا الاسم", 24, UI.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_top", 60)
		m.add_child(l)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(m)
		return
	for i in people.size():
		list.add_child(_row(people[i]))

func _row(p: Dictionary) -> Control:
	var b := Button.new()
	b.custom_minimum_size.y = 112
	var on: bool = selected.has(p.id)
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(UI.GOLD, 0.12) if on else Color(0, 0, 0, 0)
	var press := StyleBoxFlat.new()
	press.bg_color = UI.CARD
	for s in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(s, flat)
	b.add_theme_stylebox_override("pressed", press)
	b.pressed.connect(func(): _tap(p))

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 24
	row.offset_right = -24
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var av := UI.avatar(p, 78)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(av)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(UI.name_row(str(p.display_name), 27, bool(p.get("verified", false)), str(p.get("role", "")) == "developer"))
	var u := UI.label("@" + str(p.username) + ("  ·  بوت" if p.get("is_bot", false) else ""), 21, UI.CYAN if p.get("is_bot", false) else UI.MUTED)
	u.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(u)
	row.add_child(text)
	if mode != "direct":
		row.add_child(UI.icon_rect("circle-check" if on else "plus", 40, UI.GOLD if on else UI.MUTED))
	return b

func _tap(p: Dictionary) -> void:
	if mode != "direct":
		if selected.has(p.id):
			selected.erase(p.id)
		else:
			selected[p.id] = p
		_update_create()
		render()
		return
	var id: String = await Api.start_direct(str(p.id))
	if id == "":
		UI.toast("تعذر بدء المحادثة")
		return
	chat_ready.emit({"id": id, "kind": "direct", "is_group": false, "title": str(p.display_name),
		"display_name": str(p.display_name), "username": str(p.username), "avatar_url": p.get("avatar_url", null),
		"is_bot": p.get("is_bot", false), "verified": p.get("verified", false), "role": p.get("role", "user"),
		"other_id": str(p.id), "my_role": "member", "members": 2})

func _update_create() -> void:
	if mode == "group":
		create_btn.text = "إنشاء المجموعة (%d)" % selected.size()
		create_btn.disabled = false
	else:
		create_btn.text = "إضافة (%d)" % selected.size()
		create_btn.disabled = selected.is_empty()

func _confirm() -> void:
	if mode == "add":
		create_btn.disabled = true
		if await Api.add_members(conv_id, selected.keys()):
			added.emit()
		else:
			create_btn.disabled = false
			UI.toast("تعذرت الإضافة")
		return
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
	chat_ready.emit({"id": id, "kind": "group", "is_group": true, "title": nm, "display_name": nm, "username": nm,
		"my_role": "owner", "members": selected.size() + 1})
