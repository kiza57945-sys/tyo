extends Control
## ملفي الشخصي: تغيير الاسم والصورة وتسجيل الخروج

const AvatarPicker := preload("res://scripts/avatar_picker.gd")

signal closed
signal logged_out

var name_edit: LineEdit
var picker
var save_btn: Button

func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)

	var head_bg := PanelContainer.new()
	head_bg.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 0))
	col.add_child(head_bg)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head_bg.add_child(head)
	head.add_child(UI.icon_button("arrow-right", back))
	var t := UI.label("ملفي", 36)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 28)
	scroll.add_child(pad)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 18)
	pad.add_child(inner)

	var user := UI.label("@" + str(Api.me.get("username", "")), 28, UI.MUTED)
	user.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(user)
	name_edit = UI.field("اسمك")
	name_edit.text = str(Api.me.get("display_name", ""))
	name_edit.max_length = 30
	inner.add_child(name_edit)
	picker = AvatarPicker.new()
	inner.add_child(picker)
	picker.set_values(str(Api.me.get("avatar", "cat")), str(Api.me.get("avatar_color", "f4c04a")))

	save_btn = UI.button("احفظ", _save, UI.GOLD, "check")
	save_btn.custom_minimum_size.y = 96
	inner.add_child(save_btn)
	inner.add_child(UI.button("تسجيل الخروج", _logout, UI.CARD, "log-out"))

func back() -> void:
	closed.emit()

func _save() -> void:
	var nm := name_edit.text.strip_edges()
	if nm == "":
		UI.toast("اكتب اسمك")
		return
	save_btn.disabled = true
	var ok: bool = await Api.update_profile(nm, picker.icon_name, picker.color_hex)
	if not is_inside_tree():
		return
	save_btn.disabled = false
	if ok:
		closed.emit()
	else:
		UI.toast("تعذر الحفظ")

func _logout() -> void:
	Api.logout()
	logged_out.emit()
