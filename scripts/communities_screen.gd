class_name CommunitiesScreen
extends Control
const KScroll := preload("res://scripts/kscroll.gd")
## المجتمعات: قناة إعلانات + مجموعات تحتها، وإدارة المالك

signal closed
signal open_conv(id)

var list: VBoxContainer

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
	head.add_child(UI.icon_button("arrow-left", func(): closed.emit()))
	var t := UI.label("المجتمعات", 30, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UI.icon_button("plus", _new))
	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 28)
	scroll.add_child(pad)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 22)
	pad.add_child(list)
	_load()

func _load() -> void:
	var cs: Array = await Api.my_communities()
	if not is_instance_valid(list):
		return
	for c in list.get_children():
		c.queue_free()
	if cs.is_empty():
		var e := UI.label("لا توجد مجتمعات بعد. أنشئ مجتمعاً أو انضم بكود دعوة.", 24, UI.MUTED)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(e)
	for c in cs:
		_card(c)

func _card(c: Dictionary) -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UI.CARD
	sb.set_corner_radius_all(24)
	sb.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var n := UI.label(str(c.name), 28, UI.TEXT)
	n.add_theme_font_override("font", UI.font_black)
	v.add_child(n)
	if str(c.get("description", "")) != "":
		var d := UI.label(str(c.description), 21, UI.MUTED)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(d)
	v.add_child(UI.label("%d عضو" % int(c.members), 20, UI.MUTED))
	var cid := str(c.id)
	v.add_child(UI.button("قناة الإعلانات", func(): open_conv.emit(str(c.announce_conv)), "gold", "megaphone"))
	for g in c.groups:
		var gid := str(g.id)
		if bool(g.joined):
			v.add_child(UI.button("%s  ·  %d" % [g.name, int(g.members)], func(): open_conv.emit(gid), "soft", "users"))
		else:
			v.add_child(UI.button("انضمام: " + str(g.name), func():
				if await Api.community_join_group(cid, gid):
					open_conv.emit(gid)
				else:
					UI.toast("تعذر الانضمام"), "soft", "plus"))
	if str(c.my_role) == "owner":
		if c.get("invite_code") != null:
			v.add_child(UI.button("كود الدعوة: " + str(c.invite_code), func():
				DisplayServer.clipboard_set(str(c.invite_code))
				UI.toast("تم نسخ الكود"), "soft", "link"))
		v.add_child(UI.button("إضافة مجموعة", func(): _add_group(cid), "soft", "plus"))
		v.add_child(UI.button("حذف المجتمع", func():
			UI.confirm("حذف المجتمع نهائياً؟", "حذف", func():
				UI.toast("تم الحذف" if await Api.delete_community(cid) else "تعذر الحذف")
				_load()), "soft", "ban"))
	else:
		v.add_child(UI.button("مغادرة المجتمع", func():
			UI.confirm("مغادرة المجتمع؟", "مغادرة", func():
				await Api.leave_community(cid)
				_load()), "soft", "log-out"))
	list.add_child(p)

func _add_group(cid: String) -> void:
	var items := []
	for cv in await Api.my_conversations():
		if str(cv.get("kind")) == "group" and str(cv.get("my_role", "")) in ["owner", "admin"]:
			var gid := str(cv.id)
			items.append({"text": str(cv.name), "icon": "users", "cb": func():
				UI.toast("تمت الإضافة" if await Api.community_add_group(cid, gid) else "تعذر الإضافة")
				_load()})
	if items.is_empty():
		UI.toast("لا تملك مجموعات تديرها")
		return
	UI.sheet("اختر مجموعة", items)

func _new() -> void:
	var nm := UI.field("اسم المجتمع")
	var ds := UI.field("وصف (اختياري)")
	var box := VBoxContainer.new()
	box.add_child(nm)
	box.add_child(ds)
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cc)
	var pnl := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UI.PANEL
	sb.set_corner_radius_all(24)
	sb.set_content_margin_all(26)
	pnl.add_theme_stylebox_override("panel", sb)
	pnl.custom_minimum_size.x = 560
	cc.add_child(pnl)
	box.add_theme_constant_override("separation", 14)
	pnl.add_child(box)
	box.add_child(UI.button("إنشاء", func():
		if nm.text.strip_edges() == "":
			UI.toast("اكتب اسم المجتمع")
			return
		var ok: bool = await Api.create_community(nm.text.strip_edges(), ds.text.strip_edges())
		layer.queue_free()
		UI.toast("تم إنشاء المجتمع" if ok else "تعذر الإنشاء")
		_load(), "gold", "plus"))
	box.add_child(UI.button("إلغاء", func(): layer.queue_free(), "soft"))
	add_child(layer)
