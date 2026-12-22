extends Control
## معلومات المحادثة: وصف، أعضاء وأدوارهم، إدارة المشرفين والمالك، وأدوات المطوّر
const KScroll := preload("res://scripts/kscroll.gd")

const Photo := preload("res://scripts/photo.gd")
const Pins := preload("res://scripts/pins.gd")

signal closed
signal left
signal open_people

var conv := {}
var members_list: VBoxContainer
var title_box: VBoxContainer
var actions_box: VBoxContainer
var members: Array = []
var my_role := "member"

func _ready() -> void:
	my_role = str(conv.get("my_role", "member"))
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
	var t := UI.label("معلومات القناة" if conv.get("kind", "") == "channel" else ("معلومات المجموعة" if conv.get("kind", "") == "group" else "معلومات المحادثة"), 30, UI.TEXT)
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
		pad.add_theme_constant_override("margin_" + side, 30)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 30)
	scroll.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	pad.add_child(v)

	var c := CenterContainer.new()
	avatar_node = UI.avatar(conv, 170)
	c.add_child(avatar_node)
	v.add_child(c)
	title_box = VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 6)
	v.add_child(title_box)
	_render_title()
	actions_box = VBoxContainer.new()
	actions_box.add_theme_constant_override("separation", 12)
	v.add_child(actions_box)
	_render_actions()

	if conv.get("kind", "direct") != "direct":
		var mh := UI.label("الأعضاء", 28, UI.TEXT)
		mh.add_theme_font_override("font", UI.font_black)
		v.add_child(mh)
		members_list = VBoxContainer.new()
		members_list.add_theme_constant_override("separation", 0)
		v.add_child(members_list)
		_load_members()

var photo_node: Node
var avatar_node: Control

func _pick_photo() -> void:
	if photo_node == null:
		photo_node = Photo.new()
		photo_node.mode = "avatar"
		add_child(photo_node)
		photo_node.picked.connect(_on_conv_photo)
	photo_node.pick()

func _on_conv_photo(jpg: PackedByteArray, preview: Image) -> void:
	UI.toast("جارٍ رفع الصورة…")
	var r: String = await Api.upload_conv_avatar(str(conv.id), jpg)
	if not is_inside_tree():
		return
	if r.begins_with("http"):
		conv["avatar_url"] = r
		if is_instance_valid(avatar_node):
			avatar_node.set_texture(ImageTexture.create_from_image(preview))
		UI.toast("تم تغيير الصورة")
	else:
		UI.toast(r)

func _report() -> void:
	var tid := str(conv.other_id)
	var mk := func(why: String) -> Dictionary:
		return {"text": why, "icon": "ban", "danger": true, "cb": func():
			if await Api.report_user(tid, why, str(conv.id)):
				UI.toast("تم إرسال البلاغ، شكراً لك")
			else:
				UI.toast("تعذر إرسال البلاغ")}
	UI.sheet("سبب البلاغ", [mk.call("رسائل مزعجة (سبام)"), mk.call("إساءة أو تحرّش"), mk.call("احتيال أو انتحال"), mk.call("محتوى غير لائق")])

func _pol(key: String) -> String:
	return str(conv.get(key, "admins" if key != "send_policy" else "all"))

func _settings() -> void:
	var lab := func(v: String) -> String: return "الجميع" if v == "all" else "المشرفون فقط"
	var flip := func(v: String) -> String: return "admins" if v == "all" else "all"
	var cid := str(conv.id)
	var s := _pol("send_policy")
	var e := _pol("edit_policy")
	var a := _pol("add_policy")
	var save := func(ns: String, ne: String, na: String):
		if await Api.set_group_settings(cid, ns, ne, na):
			conv["send_policy"] = ns
			conv["edit_policy"] = ne
			conv["add_policy"] = na
			_settings()
		else:
			UI.toast("تعذر الحفظ")
	UI.sheet("اضغط على أي خيار لتبديله", [
		{"text": "إرسال الرسائل: " + lab.call(s), "icon": "message-square", "cb": func(): save.call(flip.call(s), e, a)},
		{"text": "تعديل إعدادات المجموعة: " + lab.call(e), "icon": "pencil", "cb": func(): save.call(s, flip.call(e), a)},
		{"text": "إضافة أعضاء: " + lab.call(a), "icon": "user-plus", "cb": func(): save.call(s, e, flip.call(a))},
		{"text": "الوضع البطيء: " + _slow_label(int(conv.get("slow_seconds", 0))), "icon": "bell", "cb": _cycle_slow}])

func _slow_label(s: int) -> String:
	return "متوقف" if s == 0 else ("%d ثانية" % s if s < 60 else "%d دقيقة" % (s / 60))

func _cycle_slow() -> void:
	var opts := [0, 10, 30, 60, 300]
	var i := opts.find(int(conv.get("slow_seconds", 0)))
	var nxt: int = opts[(i + 1) % opts.size()]
	if await Api.set_slow_mode(str(conv.id), nxt):
		conv["slow_seconds"] = nxt
		_settings()
	else:
		UI.toast("تعذر التغيير")

func _share_invite() -> void:
	var code: String = await Api.invite_code(str(conv.id))
	if code == "":
		UI.toast("تعذر إنشاء رابط الدعوة")
		return
	var text := "انضم إلى «%s» في ZenoChat\nhttps://kiza57945-sys.github.io/ZenoChat/?c=%s\nكود الدعوة: %s" % [conv.get("title", ""), code, code]
	DisplayServer.clipboard_set(text)
	UI.sheet("رابط الدعوة", [
		{"text": "نسخ الدعوة (تم النسخ ✓)  " + code, "icon": "copy", "cb": func(): DisplayServer.clipboard_set(text); UI.toast("تم النسخ")},
		{"text": "إنشاء كود جديد (يبطل القديم)", "icon": "refresh-cw", "cb": func():
			var c2: String = await Api.invite_code(str(conv.id), true)
			UI.toast("الكود الجديد: " + c2 if c2 != "" else "تعذر التجديد")}])

func back() -> void:
	closed.emit()

func _kind() -> String:
	return str(conv.get("kind", "direct"))

func _render_title() -> void:
	for ch in title_box.get_children():
		ch.queue_free()
	var nr := UI.name_row(str(conv.get("title", "")), 38, bool(conv.get("verified", false)), str(conv.get("role", "")) == "developer", UI.TEXT, true)
	nr.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_child(nr)
	var sub := ""
	match _kind():
		"channel": sub = "@%s  ·  %d مشترك" % [conv.get("handle", ""), int(conv.get("members", 0))] if conv.get("handle") != null else "قناة خاصة  ·  %d مشترك" % int(conv.get("members", 0))
		"group": sub = "%d عضو" % int(conv.get("members", 0))
		_: sub = "@" + str(conv.get("username", ""))
	var s := UI.label(sub, 23, UI.MUTED)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_box.add_child(s)
	var d = conv.get("description", conv.get("bio", null))
	if d != null and str(d) != "":
		var dl := UI.label(str(d), 24, Color(UI.TEXT, 0.85))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_box.add_child(dl)

func _can_manage() -> bool:
	return my_role == "owner" or my_role == "admin" or Api.is_dev()

func _render_actions() -> void:
	for ch in actions_box.get_children():
		ch.queue_free()
	var k := _kind()
	var all_edit: bool = k != "direct" and str(conv.get("edit_policy", "admins")) == "all"
	var all_add: bool = k == "group" and str(conv.get("add_policy", "admins")) == "all"
	if k != "direct" and (_can_manage() or all_add):
		actions_box.add_child(UI.button("إضافة أعضاء", func(): open_people.emit(), "gold", "user-plus"))
	if k != "direct" and (_can_manage() or all_edit):
		actions_box.add_child(UI.button("تعديل الاسم والوصف", _edit, "soft", "pencil"))
		actions_box.add_child(UI.button("تغيير الصورة", _pick_photo, "soft", "image"))
	if k != "direct" and _can_manage():
		actions_box.add_child(UI.button("رابط الدعوة", _share_invite, "soft", "link"))
		if k == "group":
			actions_box.add_child(UI.button("إعدادات المجموعة والصلاحيات", _settings, "soft", "settings"))
	if k != "channel":
		actions_box.add_child(UI.button("إحصائيات المحادثة 🔥", _open_stats, "soft", "sparkles"))
	if k == "channel" and _can_manage():
		actions_box.add_child(UI.button("رؤى القناة", _open_insights, "gold", "sparkles"))
	if k == "direct" and Api.is_dev() and str(conv.get("other_id", "")) != "":
		actions_box.add_child(UI.button("أدوات المطوّر", func(): _dev_sheet(str(conv.other_id), str(conv.title), bool(conv.get("verified", false)), false), "soft", "shield-check"))
	if k != "direct" and Api.is_dev():
		var vv := bool(conv.get("verified", false))
		actions_box.add_child(UI.button("إلغاء توثيق القناة" if vv else "توثيق القناة", func():
			if await Api.dev_set_conv_verified(str(conv.id), not vv):
				conv["verified"] = not vv
				UI.toast("تم التوثيق ✓" if not vv else "أُلغي التوثيق")
			else:
				UI.toast("تعذر التنفيذ"), "soft", "badge-check"))
	actions_box.add_child(UI.button("تثبيت / إلغاء تثبيت في أعلى القائمة", func(): UI.toast("تم تثبيت المحادثة" if Pins.toggle(str(conv.id)) else "أُلغي التثبيت"), "soft", "pin"))
	if k == "direct" or _can_manage():
		actions_box.add_child(UI.button("رسائل ذاتية الاختفاء", _ttl_menu, "soft", "trash-2"))
	if k == "direct" and str(conv.get("other_id", "")) != "" and not bool(conv.get("is_bot", false)):
		actions_box.add_child(_danger("حظر / إلغاء حظر المستخدم", "ban", _toggle_block))
	if k == "direct" and str(conv.get("other_id", "")) != "" and not bool(conv.get("is_bot", false)) and str(conv.get("role", "")) != "developer":
		actions_box.add_child(_danger("إبلاغ عن المستخدم", "ban", _report))
	if k != "direct" and my_role != "owner":
		actions_box.add_child(_danger("مغادرة", "log-out", func(): UI.confirm("مغادرة «%s»؟" % conv.get("title", ""), "مغادرة", _leave)))
	if (k != "direct" and my_role == "owner") or Api.is_dev():
		actions_box.add_child(_danger("حذف نهائياً", "trash-2", func(): UI.confirm("حذف «%s» وكل رسائلها للجميع؟ لا يمكن التراجع." % conv.get("title", ""), "حذف", _delete)))

func _open_stats() -> void:
	var s := preload("res://scripts/stats_screen.gd").new()
	s.conv_id = str(conv.id)
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(s)

func _open_insights() -> void:
	var s := preload("res://scripts/insights_screen.gd").new()
	s.conv_id = str(conv.id)
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(s)

func _danger(text: String, icon_name: String, cb: Callable) -> Button:
	var b := UI.button(text, cb, "soft", icon_name)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(key, UI.DANGER)
	return b

# ---------------------------------------------------------------- الأعضاء

func _load_members() -> void:
	var m: Array = await Api.members(str(conv.id))
	if not is_inside_tree():
		return
	show_members(m)

func show_members(list: Array) -> void:
	members = list
	for me in list:
		if me.user_id == Api.me.get("id", ""):
			my_role = str(me.role)
	conv["members"] = list.size()
	_render_title()
	_render_actions()
	for ch in members_list.get_children():
		ch.queue_free()
	# المالك ثم المشرفون ثم الأعضاء
	var order := {"owner": 0, "admin": 1, "member": 2}
	var sorted := list.duplicate()
	sorted.sort_custom(func(a, b): return order.get(str(a.role), 3) < order.get(str(b.role), 3))
	for me in sorted:
		if me.profiles != null:
			members_list.add_child(_member_row(me))

func _member_row(me: Dictionary) -> Control:
	var p: Dictionary = me.profiles
	var b := Button.new()
	b.custom_minimum_size.y = 104
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(0, 0, 0, 0)
	var press := StyleBoxFlat.new()
	press.bg_color = UI.CARD
	for s in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(s, flat)
	b.add_theme_stylebox_override("pressed", press)
	b.pressed.connect(func(): _member_menu(me))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var av := UI.avatar(p, 74)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(av)
	var tx := VBoxContainer.new()
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tx.add_child(UI.name_row(str(p.display_name), 26, bool(p.get("verified", false)), str(p.get("role", "")) == "developer"))
	var u := UI.label("@" + str(p.username), 20, UI.MUTED)
	u.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tx.add_child(u)
	row.add_child(tx)
	var r := str(me.role)
	if r != "member":
		var tag := PanelContainer.new()
		var ts := UI.box(Color(UI.DEV, 0.18) if r == "owner" else Color(UI.GOLD, 0.2), 20)
		ts.content_margin_left = 16
		ts.content_margin_right = 16
		ts.content_margin_top = 4
		ts.content_margin_bottom = 4
		tag.add_theme_stylebox_override("panel", ts)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tl := UI.label("مالك" if r == "owner" else "مشرف", 20, UI.DEV if r == "owner" else UI.CYAN)
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_child(tl)
		row.add_child(tag)
	return b

func _member_menu(me: Dictionary) -> void:
	var p: Dictionary = me.profiles
	var uid := str(me.user_id)
	if uid == Api.me.get("id", ""):
		return
	var t := str(me.role)
	var items := []
	var dev := Api.is_dev()
	if my_role == "owner" or dev:
		if t == "member":
			items.append({"text": "ترقية إلى مشرف", "icon": "shield", "cb": func(): _set_role(uid, "admin")})
		elif t == "admin":
			items.append({"text": "إزالة الإشراف", "icon": "user-minus", "cb": func(): _set_role(uid, "member")})
	if dev or (my_role == "owner" and t != "owner") or (my_role == "admin" and t == "member"):
		items.append({"text": "إزالة من %s" % ("القناة" if _kind() == "channel" else "المجموعة"), "icon": "ban", "danger": true,
			"cb": func(): UI.confirm("إزالة %s؟" % p.display_name, "إزالة", func(): _remove(uid))})
	if (my_role in ["owner", "admin"] or dev) and _kind() == "group" and t != "owner":
		for mins in [[30, "كتم 30 دقيقة"], [1440, "كتم يوم"], [0, "إلغاء الكتم"]]:
			var mm: int = mins[0]
			items.append({"text": mins[1], "icon": "bell", "cb": func():
				UI.toast("تم" if await Api.mute_member(str(conv.id), uid, mm) else "تعذر التنفيذ")})
	if dev:
		items.append({"text": "أدوات المطوّر", "icon": "shield-check", "cb": func(): _dev_sheet(uid, str(p.display_name), bool(p.get("verified", false)), bool(p.get("banned", false)))})
	if items.is_empty():
		return
	UI.sheet(str(p.display_name), items)

func _set_role(uid: String, role: String) -> void:
	if await Api.set_member_role(str(conv.id), uid, role):
		_load_members()
	else:
		UI.toast("تعذر تغيير الدور")

func _remove(uid: String) -> void:
	if await Api.remove_member(str(conv.id), uid):
		_load_members()
	else:
		UI.toast("تعذرت الإزالة")

func _dev_sheet(uid: String, nm: String, verified: bool, banned: bool) -> void:
	UI.sheet("أدوات المطوّر: " + nm, [
		{"text": "إلغاء التوثيق" if verified else "توثيق الحساب", "icon": "badge-check", "cb": func(): _dev_do(await Api.dev_set_verified(uid, not verified))},
		{"text": "رفع الحظر" if banned else "حظر المستخدم", "icon": "ban", "danger": not banned, "cb": func(): _dev_do(await Api.dev_set_banned(uid, not banned))}])

func _dev_do(ok: bool) -> void:
	UI.toast("تم" if ok else "تعذر تنفيذ الإجراء")
	if ok and members_list != null:
		_load_members()

# ---------------------------------------------------------------- إجراءات

func _ttl_menu() -> void:
	var cid := str(conv.id)
	UI.sheet("اختفاء الرسائل الجديدة تلقائياً", [
		{"text": "إيقاف", "icon": "x", "cb": func(): _set_ttl(cid, 0)},
		{"text": "بعد 24 ساعة", "icon": "trash-2", "cb": func(): _set_ttl(cid, 86400)},
		{"text": "بعد 7 أيام", "icon": "trash-2", "cb": func(): _set_ttl(cid, 604800)}])

func _set_ttl(cid: String, secs: int) -> void:
	if await Api.set_ttl(cid, secs):
		UI.toast("تم الإيقاف" if secs == 0 else "ستختفي الرسائل الجديدة تلقائياً")
	else:
		UI.toast("تعذر تنفيذ الإعداد")

func _toggle_block() -> void:
	var st: Dictionary = await Api.chat_status(str(conv.id))
	var now_blocked: bool = bool(st.get("blocked", false))
	if await Api.block_user(str(conv.other_id), not now_blocked):
		UI.toast("تم إلغاء الحظر" if now_blocked else "تم حظر المستخدم، لن يستطيع أحدكما مراسلة الآخر")
	else:
		UI.toast("تعذر تنفيذ العملية")

func _edit() -> void:
	var layer := Control.new()
	layer.theme = UI.theme
	layer.z_index = 150
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 28, UI.LINE, 1))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size.x = 620
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var n := UI.field("الاسم")
	n.text = str(conv.get("title", ""))
	n.max_length = 60
	v.add_child(n)
	var d := UI.field("الوصف")
	d.text = str(conv.get("description", "")) if conv.get("description") != null else ""
	d.max_length = 300
	v.add_child(d)
	var save := UI.button("حفظ", func():
		var nm := n.text.strip_edges()
		if nm == "":
			return
		if await Api.update_conversation(str(conv.id), nm, d.text.strip_edges()):
			conv["title"] = nm
			conv["display_name"] = nm
			conv["description"] = d.text.strip_edges()
			_render_title()
			layer.queue_free()
		else:
			UI.toast("تعذر الحفظ"), "gold", "check")
	v.add_child(save)
	v.add_child(UI.button("إلغاء", func(): layer.queue_free(), "ghost"))
	layer.add_child(panel)
	get_tree().root.add_child(layer)

func _leave() -> void:
	if await Api.leave_conversation(str(conv.id)):
		left.emit()
	else:
		UI.toast("تعذرت المغادرة")

func _delete() -> void:
	if await Api.delete_conversation(str(conv.id)):
		left.emit()
	else:
		UI.toast("تعذر الحذف")
