extends Control
const KScroll := preload("res://scripts/kscroll.gd")
## إنشاء قناة: اسم ووصف، عامة (تظهر في البحث بمعرّف) أو خاصة

signal closed
signal chat_ready(conv)

var name_edit: LineEdit
var desc_edit: LineEdit
var handle_edit: LineEdit
var handle_box: Control
var pub_row: HBoxContainer
var create_btn: Button
var is_public := true
var busy := false

func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	var head_bg := UI.header_bar()
	col.add_child(head_bg)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head_bg.add_child(head)
	head.add_child(UI.icon_button("arrow-left", back))
	var t := UI.label("قناة جديدة", 30, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)

	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 36)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 36)
	scroll.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	pad.add_child(v)

	var c := CenterContainer.new()
	c.add_child(UI.avatar({"kind": "channel", "display_name": "قناة"}, 150))
	v.add_child(c)
	var info := UI.label("القناة يكتب فيها المشرفون فقط، والمشتركون يقرؤون ويتابعون.", 22, UI.MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	name_edit = UI.field("اسم القناة")
	name_edit.max_length = 60
	v.add_child(name_edit)
	desc_edit = UI.field("وصف القناة (اختياري)")
	desc_edit.max_length = 300
	v.add_child(desc_edit)

	pub_row = HBoxContainer.new()
	pub_row.add_theme_constant_override("separation", 12)
	v.add_child(pub_row)
	_render_toggle()

	handle_box = VBoxContainer.new()
	handle_box.add_theme_constant_override("separation", 8)
	handle_edit = UI.field("معرّف القناة مثل: zeno_news")
	handle_edit.max_length = 30
	handle_box.add_child(handle_edit)
	var hh := UI.label("حروف إنجليزية صغيرة وأرقام و _ (3 إلى 30). به يجدها الناس في البحث.", 20, UI.MUTED)
	hh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	handle_box.add_child(hh)
	v.add_child(handle_box)

	create_btn = UI.button("إنشاء القناة", _create, "gold", "megaphone")
	create_btn.custom_minimum_size.y = 90
	v.add_child(create_btn)

func _render_toggle() -> void:
	for c in pub_row.get_children():
		c.queue_free()
	var a := UI.chip("عامة", is_public, func():
		is_public = true
		_render_toggle())
	var b := UI.chip("خاصة", not is_public, func():
		is_public = false
		_render_toggle())
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pub_row.add_child(a)
	pub_row.add_child(b)
	if handle_box != null:
		handle_box.visible = is_public

func back() -> void:
	closed.emit()

func _create() -> void:
	if busy:
		return
	var nm := name_edit.text.strip_edges()
	if nm == "":
		UI.toast("اكتب اسماً للقناة")
		return
	var h := handle_edit.text.strip_edges().to_lower() if is_public else ""
	if is_public and h == "":
		UI.toast("اكتب معرّفاً للقناة العامة")
		return
	busy = true
	create_btn.disabled = true
	var r: Dictionary = await Api.create_channel(nm, desc_edit.text.strip_edges(), h, is_public)
	busy = false
	if not is_inside_tree():
		return
	create_btn.disabled = false
	if r.has("err"):
		UI.toast(str(r.err))
		return
	chat_ready.emit({"id": str(r.id), "kind": "channel", "is_group": true, "title": nm, "display_name": nm,
		"username": h, "handle": h, "description": desc_edit.text.strip_edges(), "my_role": "owner", "members": 1, "is_public": is_public})
