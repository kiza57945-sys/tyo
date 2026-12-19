extends Control
## لوحة المطوّر: إحصاءات التطبيق، والتحكم بالحسابات (توثيق / حظر)

signal closed

var stats_box: GridContainer
var list: VBoxContainer
var search: LineEdit
var timer: Timer
var seq := 0

const LABELS := [["users", "المستخدمون"], ["bots", "البوتات"], ["groups", "المجموعات"], ["channels", "القنوات"],
	["messages_24h", "رسائل اليوم"], ["ai_24h", "طلبات Zeno اليوم"], ["verified", "الموثّقون"], ["banned", "المحظورون"]]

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
	head.add_child(UI.icon_rect("shield-check", 40, UI.DEV))
	var t := UI.label("لوحة المطوّر", 30, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 28)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 24)
	scroll.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	pad.add_child(v)
	stats_box = GridContainer.new()
	stats_box.columns = 2
	stats_box.add_theme_constant_override("h_separation", 14)
	stats_box.add_theme_constant_override("v_separation", 14)
	v.add_child(stats_box)
	var h := UI.label("الحسابات", 28, UI.TEXT)
	h.add_theme_font_override("font", UI.font_black)
	v.add_child(h)
	search = UI.field("ابحث بالاسم أو اسم المستخدم")
	search.text_changed.connect(func(_t): timer.start())
	v.add_child(search)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	v.add_child(list)
	timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.4
	timer.timeout.connect(_load_users)
	add_child(timer)
	_load_stats()
	_load_users()

func back() -> void:
	closed.emit()

func _load_stats() -> void:
	var d: Dictionary = await Api.dev_stats()
	if is_inside_tree():
		show_stats(d)

func show_stats(d: Dictionary) -> void:
	for c in stats_box.get_children():
		c.queue_free()
	for pair in LABELS:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UI.box(UI.CARD, 22, UI.LINE, 1))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		card.add_child(v)
		var n := UI.label(str(d.get(pair[0], "-")), 44, UI.CYAN)
		n.add_theme_font_override("font", UI.font_black)
		v.add_child(n)
		v.add_child(UI.label(pair[1], 22, UI.MUTED))
		stats_box.add_child(card)

func _load_users() -> void:
	seq += 1
	var mine := seq
	var users: Array = await Api.dev_users(search.text)
	if mine != seq or not is_inside_tree():
		return
	show_users(users)

func show_users(users: Array) -> void:
	for c in list.get_children():
		c.queue_free()
	for u in users:
		list.add_child(_row(u))

func _row(u: Dictionary) -> Control:
	var b := Button.new()
	b.custom_minimum_size.y = 104
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(0, 0, 0, 0)
	var press := StyleBoxFlat.new()
	press.bg_color = UI.CARD
	for s in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(s, flat)
	b.add_theme_stylebox_override("pressed", press)
	b.pressed.connect(func(): _menu(u))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var av := UI.avatar(u, 72)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(av)
	var tx := VBoxContainer.new()
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tx.add_child(UI.name_row(str(u.display_name), 26, bool(u.get("verified", false)), str(u.get("role", "")) == "developer"))
	var sub := "@" + str(u.username) + ("  ·  بوت" if u.get("is_bot", false) else "")
	var ul := UI.label(sub, 20, UI.MUTED)
	ul.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tx.add_child(ul)
	row.add_child(tx)
	if bool(u.get("banned", false)):
		var bl := UI.label("محظور", 21, UI.DANGER)
		bl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bl)
	return b

func _menu(u: Dictionary) -> void:
	var verified := bool(u.get("verified", false))
	var banned := bool(u.get("banned", false))
	var uid := str(u.id)
	var items := [{"text": "إلغاء التوثيق" if verified else "توثيق الحساب", "icon": "badge-check", "cb": func(): _do(await Api.dev_set_verified(uid, not verified))}]
	if str(u.get("role", "")) != "developer":
		items.append({"text": "رفع الحظر" if banned else "حظر المستخدم", "icon": "ban", "danger": not banned, "cb": func(): _do(await Api.dev_set_banned(uid, not banned))})
	UI.sheet("@" + str(u.username), items)

func _do(ok: bool) -> void:
	UI.toast("تم" if ok else "تعذر تنفيذ الإجراء")
	if ok:
		_load_users()
		_load_stats()
