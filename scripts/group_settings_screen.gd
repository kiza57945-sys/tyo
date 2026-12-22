extends Control
## أذونات المجموعة بشكل أقسام (الانضمام / المراسلة / الإدارة) — اضغط على أي صف لتبديله
const KScroll := preload("res://scripts/kscroll.gd")
signal changed

var conv: Dictionary = {}
var body: VBoxContainer

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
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
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label("أذونات المجموعة", 30, UI.TEXT))
	tv.add_child(UI.label(str(conv.get("title", "")), 20, UI.MUTED))
	head.add_child(tv)
	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	scroll.add_child(body)
	_render()

func _lab(v: String) -> String:
	return "الجميع" if v == "all" else "المشرفون فقط"

func _flip(v: String) -> String:
	return "admins" if v == "all" else "all"

func _pol(k: String) -> String:
	return str(conv.get(k, "all"))

func _slow_label(s: int) -> String:
	return "متوقف" if s == 0 else ("%d ثانية" % s if s < 60 else "%d دقيقة" % (s / 60))

func _render() -> void:
	for c in body.get_children():
		c.queue_free()
	_section("الانضمام إلى المجموعة")
	_row("user-plus", "إضافة أعضاء جدد", _lab(_pol("add_policy")), func(): _save("add_policy"))
	_section("المراسلة")
	_row("message-square", "إرسال رسائل جديدة", _lab(_pol("send_policy")), func(): _save("send_policy"))
	_row("bell", "الوضع البطيء", _slow_label(int(conv.get("slow_seconds", 0))), _cycle_slow)
	_section("إدارة المجموعة")
	_row("pencil", "تعديل إعدادات المجموعة", _lab(_pol("edit_policy")), func(): _save("edit_policy"))

func _section(text: String) -> void:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 22)
	m.add_theme_constant_override("margin_right", 22)
	m.add_theme_constant_override("margin_top", 26)
	m.add_theme_constant_override("margin_bottom", 8)
	m.add_child(UI.label(text, 21, UI.MUTED))
	body.add_child(m)

func _row(icon_name: String, title: String, sub: String, cb: Callable) -> void:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 96)
	b.pressed.connect(cb)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 22)
	m.add_theme_constant_override("margin_right", 22)
	b.add_child(m)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 22)
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	m.add_child(h)
	var ic := UI.icon_rect(icon_name, 34, UI.MUTED)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	var t := UI.label(title, 27, UI.TEXT)
	var s := UI.label(sub, 21, UI.MUTED)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(t)
	v.add_child(s)
	h.add_child(v)
	body.add_child(b)

func _save(key: String) -> void:
	var p := {"send_policy": _pol("send_policy"), "edit_policy": _pol("edit_policy"), "add_policy": _pol("add_policy")}
	p[key] = _flip(p[key])
	if await Api.set_group_settings(str(conv.id), p.send_policy, p.edit_policy, p.add_policy):
		for k in p:
			conv[k] = p[k]
		_render()
		changed.emit()
	else:
		UI.toast("تعذر الحفظ")

func _cycle_slow() -> void:
	var opts := [0, 10, 30, 60, 300]
	var i := opts.find(int(conv.get("slow_seconds", 0)))
	var nxt: int = opts[(i + 1) % opts.size()]
	if await Api.set_slow_mode(str(conv.id), nxt):
		conv["slow_seconds"] = nxt
		_render()
		changed.emit()
	else:
		UI.toast("تعذر التغيير")
