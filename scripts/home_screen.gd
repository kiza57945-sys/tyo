extends Control
## الرئيسية: المحادثات، القنوات، Zeno AI، مع شريط تنقل سفلي (الإعدادات تفتح ملفي)
const KScroll := preload("res://scripts/kscroll.gd")
const StatusScreen := preload("res://scripts/status_screen.gd")
const FeedScreen := preload("res://scripts/feed_screen.gd")
const Pins := preload("res://scripts/pins.gd")

signal open_chat(conv)
signal open_people(mode)
signal open_profile
signal open_new_channel
signal open_communities
signal tab_changed(t)

const NAV_H := 124

var tab := 0
var convs: Array = []
var filter := 0
var query := ""
var busy := false

var chat_list: VBoxContainer
var stagger_done := false
var chip_row: HBoxContainer
var empty_box: Control
var search_row: Control
var search_edit: LineEdit
var page_chats: Control
var page_channels: Control
var page_zeno: Control
var channel_list: VBoxContainer
var channel_search: LineEdit
var fab: Button
var nav_icons: Array = []
var nav_labels: Array = []
var timer: Timer
var chan_seq := 0
var last_sig := ""
var loader: Control
var loaded := false
var ticks := {}
const CACHE := "user://convs.json"

func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	col.add_child(_header())

	search_row = MarginContainer.new()
	search_row.add_theme_constant_override("margin_left", 22)
	search_row.add_theme_constant_override("margin_right", 22)
	search_row.add_theme_constant_override("margin_bottom", 10)
	search_row.visible = false
	search_edit = UI.field("بحث")
	search_edit.add_theme_stylebox_override("normal", UI.box(Color(UI.CARD, 0.9), 40, UI.LINE, 1))
	search_edit.add_theme_stylebox_override("focus", UI.box(Color(UI.CARD, 0.9), 40, UI.GOLD, 2))
	search_edit.custom_minimum_size.y = 76
	search_edit.text_changed.connect(_on_search)
	search_row.add_child(search_edit)
	col.add_child(search_row)

	var pages := Control.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(pages)
	page_chats = _build_chats()
	page_channels = _build_channels()
	page_zeno = _build_zeno()
	for pg in [page_chats, page_channels, page_zeno]:
		pg.set_anchors_preset(Control.PRESET_FULL_RECT)
		pages.add_child(pg)

	col.add_child(_nav())

	fab = UI.button("", func(): _new_menu(), "gold", "pencil")
	fab.custom_minimum_size = Vector2(112, 112)
	for s in ["normal", "hover", "pressed"]:
		var st := UI.box(UI.GOLD if s != "pressed" else UI.GOLD_DARK, 56)
		st.shadow_color = Color(0, 0, 0, 0.45)
		st.shadow_size = 14
		fab.add_theme_stylebox_override(s, st)
	fab.add_theme_constant_override("icon_max_width", 46)
	fab.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fab.offset_right = -34
	fab.offset_left = -146
	fab.offset_bottom = -(NAV_H + 30)
	fab.offset_top = -(NAV_H + 142)
	fab.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	fab.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(fab)

	timer = Timer.new()
	timer.wait_time = 3.0 * Api.poll_factor()
	timer.timeout.connect(refresh)
	add_child(timer)
	timer.start()
	_set_tab(tab, false)
	var cached := _read_cache()
	if cached.is_empty():
		loader = UI.loading(page_chats, "جارٍ تحميل محادثاتك…")
	else:
		show_conversations(cached)
	refresh()

# ---------------------------------------------------------------- الهيكل

func _header() -> Control:
	var bg := UI.header_bar()
	var st: StyleBoxFlat = bg.get_theme_stylebox("panel")
	st.bg_color = Color(0, 0, 0, 0)
	st.border_width_bottom = 0
	st.content_margin_top = 22
	st.content_margin_bottom = 14
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	bg.add_child(h)
	var me := Button.new()
	me.custom_minimum_size = Vector2(84, 84)
	for s in ["normal", "hover", "pressed", "focus"]:
		me.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	me.pressed.connect(func(): open_profile.emit())
	var av := UI.avatar(Api.me, 68)
	av.position = Vector2(8, 8)
	me.add_child(av)
	h.add_child(me)
	var brand := HBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.alignment = BoxContainer.ALIGNMENT_CENTER
	brand.add_theme_constant_override("separation", 10)
	brand.add_child(UI.logo(60))
	var w1 := UI.label("Zeno", 38, Color.WHITE)
	w1.add_theme_font_override("font", UI.font_black)
	var w2 := UI.label("Chat", 38, UI.CYAN)
	w2.add_theme_font_override("font", UI.font_black)
	var wm := HBoxContainer.new()
	wm.add_theme_constant_override("separation", 0)
	wm.layout_direction = Control.LAYOUT_DIRECTION_LTR
	wm.add_child(w1)
	wm.add_child(w2)
	wm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand.add_child(wm)
	h.add_child(brand)
	h.add_child(UI.icon_button("star", _open_status))
	h.add_child(UI.icon_button("search", _toggle_search))
	h.add_child(UI.icon_button("ellipsis-vertical", _top_menu))
	return bg

func _nav() -> Control:
	var bg := PanelContainer.new()
	var st := UI.box(Color(UI.PANEL, 0.97), 0, UI.LINE, 0)
	st.border_width_top = 1
	st.border_color = UI.LINE
	st.set_content_margin_all(0)
	bg.add_theme_stylebox_override("panel", st)
	bg.custom_minimum_size.y = NAV_H
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	bg.add_child(row)
	var items := [["messages-square", "المحادثات", 0], ["megaphone", "القنوات", 1], ["sparkles", "Zeno AI", 2], ["settings", "الإعدادات", 3]]
	for it in items:
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		for s in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		var idx: int = it[2]
		b.pressed.connect(func(): open_profile.emit() if idx == 3 else _set_tab(idx))
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 6)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := UI.icon_rect(it[0], 44, UI.MUTED)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		var l := UI.label(it[1], 21, UI.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		b.add_child(v)
		row.add_child(b)
		nav_icons.append(ic)
		nav_labels.append(l)
	return bg

func _set_tab(t: int, notify := true) -> void:
	tab = t
	page_chats.visible = t == 0
	page_channels.visible = t == 1
	page_zeno.visible = t == 2
	fab.visible = t == 0
	for i in nav_icons.size():
		var on: bool = i == t
		nav_icons[i].modulate = UI.CYAN if on else UI.MUTED
		nav_labels[i].add_theme_color_override("font_color", UI.CYAN if on else UI.MUTED)
	search_edit.placeholder_text = "ابحث في القنوات" if t == 1 else "ابحث في المحادثات"
	if notify:
		tab_changed.emit(t)
	if t == 1:
		_load_channels()

func _toggle_search() -> void:
	search_row.visible = not search_row.visible
	if search_row.visible:
		search_edit.grab_focus()
	else:
		search_edit.text = ""
		_on_search("")

func _open_feed() -> void:
	var s := FeedScreen.new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.closed.connect(func(): s.queue_free())
	add_child(s)

func _open_status() -> void:
	var s := StatusScreen.new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.closed.connect(func(): s.queue_free())
	add_child(s)

func _top_menu() -> void:
	UI.sheet("", [
		{"text": "محادثة جديدة", "icon": "message-circle", "cb": func(): open_people.emit("direct")},
		{"text": "مجموعة جديدة", "icon": "users", "cb": func(): open_people.emit("group")},
		{"text": "قناة جديدة", "icon": "megaphone", "cb": func(): open_new_channel.emit()},
		{"text": "المنشورات", "icon": "image", "cb": _open_feed},
		{"text": "المجتمعات", "icon": "globe", "cb": func(): open_communities.emit()},
		{"text": "الانضمام بكود دعوة", "icon": "link", "cb": _join_code},
		{"text": "مراسلة قريبة بلا إنترنت 📡", "icon": "wifi-off", "cb": _open_nearby},
		{"text": "التنزيلات", "icon": "folder", "cb": _downloads},
		{"text": "ربط بوت", "icon": "bot", "cb": _link_bot},
		{"text": "الإعدادات", "icon": "settings", "cb": func(): open_profile.emit()}])

func _downloads() -> void:
	var fs: Array = Api.list_downloads()
	if fs.is_empty():
		UI.toast("لا توجد ملفات منزّلة بعد")
		return
	var items: Array = []
	for f in fs.slice(0, 30):
		var fp: String = str(f.path)
		var nm: String = str(f.name)
		items.append({"text": nm if nm.length() <= 34 else nm.substr(0, 31) + "…", "icon": "file-text", "cb": func(): Api.open_viewer(self, fp, nm)})
	UI.sheet("التنزيلات — ZenoChat", items)

func _open_nearby() -> void:
	var s := preload("res://scripts/nearby_screen.gd").new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(s)

func _join_code() -> void:
	var layer := Control.new()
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
	v.add_child(UI.label("الانضمام بكود دعوة", 28, UI.TEXT))
	var f := UI.field("الصق الكود هنا")
	f.max_length = 80
	v.add_child(f)
	v.add_child(UI.button("انضمام", func():
		var raw := f.text.strip_edges()
		var m := RegEx.create_from_string("[A-Za-z0-9]{10}").search(raw.substr(raw.find("الدعوة:") if raw.contains("الدعوة:") else 0))
		var code := m.get_string() if m != null else raw
		var r: Dictionary = await Api.join_by_invite(code)
		if r.is_empty():
			UI.toast("تم إرسال طلب الانضمام، بانتظار موافقة المشرف ⏳" if Api.join_pending else "كود غير صالح")
			if Api.join_pending:
				layer.queue_free()
			return
		layer.queue_free()
		var all: Array = await Api.my_conversations()
		for c in all:
			if str(c.id) == str(r.id):
				open_chat.emit(c)
				break, "gold", "check"))
	v.add_child(UI.button("إلغاء", func(): layer.queue_free(), "ghost"))
	layer.add_child(panel)
	get_tree().root.add_child(layer)

## ربط بوت برمز من 6 خانات، مع حركة نجاح (علامة صح تنبض) ورفض (اهتزاز أحمر)
func _link_bot() -> void:
	var layer := Control.new()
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
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)
	v.add_child(UI.label("ربط بوت", 30, UI.TEXT))
	var hint := UI.label("أدخل الرمز المكوّن من 6 خانات الذي يعطيك إياه صاحب البوت", 21, UI.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)
	var boxes := HBoxContainer.new()
	boxes.alignment = BoxContainer.ALIGNMENT_CENTER
	boxes.layout_direction = Control.LAYOUT_DIRECTION_LTR
	boxes.add_theme_constant_override("separation", 10)
	v.add_child(boxes)
	var cells: Array = []
	for i in 6:
		var pc := PanelContainer.new()
		pc.custom_minimum_size = Vector2(76, 96)
		pc.add_theme_stylebox_override("panel", UI.box(UI.CARD, 16, UI.LINE, 2))
		var l := UI.label("", 44, UI.TEXT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pc.add_child(l)
		boxes.add_child(pc)
		cells.append([pc, l])
	var f := UI.field("الرمز")
	f.max_length = 6
	f.alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(f)
	var status := UI.label("", 24, UI.MUTED)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(status)
	var busy := [false]
	var paint := func(col: Color):
		for i in 6:
			var ch: String = f.text.substr(i, 1)
			cells[i][1].text = ch
			var on: bool = ch != "" or i == f.text.length()
			cells[i][0].add_theme_stylebox_override("panel", UI.box(UI.CARD, 16, col if (ch != "" or i == f.text.length()) else UI.LINE, 2))
	paint.call(UI.GOLD)
	var reject := func():
		status.text = "✖ رمز غير صحيح أو منتهي"
		status.add_theme_color_override("font_color", UI.DANGER)
		paint.call(UI.DANGER)
		Input.vibrate_handheld(120)
		panel.pivot_offset = panel.size / 2.0
		var tw: Tween = panel.create_tween()
		for dx in [-22, 22, -16, 16, -8, 8, 0]:
			tw.tween_property(panel, "position:x", panel.position.x + dx, 0.05)
		await tw.finished
		busy[0] = false
		f.text = ""
		status.text = ""
		paint.call(UI.GOLD)
	var accept := func(r: Dictionary):
		status.text = "✔ تم ربط @%s" % str(r.get("username", ""))
		status.add_theme_color_override("font_color", Color("3ddc84"))
		paint.call(Color("3ddc84"))
		Input.vibrate_handheld(40)
		for i in 6:
			var pc: Control = cells[i][0]
			pc.pivot_offset = pc.size / 2.0
			var tw: Tween = pc.create_tween()
			tw.tween_interval(i * 0.06)
			tw.tween_property(pc, "scale", Vector2(1.18, 1.18), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(pc, "scale", Vector2.ONE, 0.12)
		panel.pivot_offset = panel.size / 2.0
		var pt: Tween = panel.create_tween()
		pt.tween_interval(0.5)
		pt.tween_property(panel, "scale", Vector2(1.04, 1.04), 0.1)
		pt.tween_property(panel, "modulate:a", 0.0, 0.25)
		await pt.finished
		layer.queue_free()
		var all: Array = await Api.my_conversations()
		for c in all:
			if str(c.id) == str(r.get("conv", "")):
				open_chat.emit(c)
				break
	f.text_changed.connect(func(t: String):
		var up := t.to_upper()
		if up != t:
			f.text = up
			f.caret_column = up.length()
		paint.call(UI.GOLD)
		if up.length() == 6 and not busy[0]:
			busy[0] = true
			status.text = "جارٍ الربط…"
			status.add_theme_color_override("font_color", UI.MUTED)
			var r: Dictionary = await Api.link_bot(up)
			if not is_instance_valid(layer):
				return
			if r.is_empty():
				await reject.call()
			else:
				await accept.call(r))
	v.add_child(UI.button("إلغاء", func(): layer.queue_free(), "ghost"))
	layer.add_child(panel)
	get_tree().root.add_child(layer)
	f.grab_focus()

func _new_menu() -> void:
	_top_menu()

# ---------------------------------------------------------------- المحادثات

func _build_chats() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var chips_scroll := ScrollContainer.new()
	chips_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chips_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	chips_scroll.custom_minimum_size.y = 84
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 22)
	cm.add_theme_constant_override("margin_right", 22)
	cm.add_theme_constant_override("margin_top", 6)
	cm.add_theme_constant_override("margin_bottom", 10)
	chips_scroll.add_child(cm)
	chip_row = HBoxContainer.new()
	chip_row.add_theme_constant_override("separation", 12)
	cm.add_child(chip_row)
	v.add_child(chips_scroll)
	_render_chips()

	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	chat_list = VBoxContainer.new()
	chat_list.add_theme_constant_override("separation", 0)
	inner.add_child(chat_list)
	empty_box = VBoxContainer.new()
	empty_box.visible = false
	empty_box.add_theme_constant_override("separation", 18)
	var sp := Control.new()
	sp.custom_minimum_size.y = 150
	empty_box.add_child(sp)
	var ic := UI.icon_rect("messages-square", 100, UI.LINE)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	empty_box.add_child(ic)
	var el := UI.label("لا توجد محادثات هنا بعد\nاضغط الزر الأزرق لتبدأ", 24, UI.MUTED)
	el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_box.add_child(el)
	inner.add_child(empty_box)
	return v

func _render_chips() -> void:
	for c in chip_row.get_children():
		c.queue_free()
	var names := ["الكل", "المجموعات", "القنوات", "غير المقروءة"]
	for i in names.size():
		var idx := i
		chip_row.add_child(UI.chip(names[i], filter == i, func():
			filter = idx
			_render_chips()
			_render_list()))

func _notification(what: int) -> void:
	if timer == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		timer.stop()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		timer.start()
		refresh()

func refresh() -> void:
	Api.ob_flush_others("")
	if busy or tab != 0 or not is_visible_in_tree() or not get_window().has_focus():
		return
	busy = true
	var fresh: Array = await Api.my_conversations()
	var tk: Dictionary = await Api.list_ticks()
	if JSON.stringify(tk) != JSON.stringify(ticks):
		ticks = tk
		last_sig = ""
	busy = false
	if not is_inside_tree():
		return
	loaded = true
	if is_instance_valid(loader):
		loader.queue_free()
	var before := last_sig
	show_conversations(fresh)
	if last_sig != before:
		_write_cache(fresh)

## لا نعيد رسم القائمة إلا إذا تغيّرت البيانات (أسرع وبلا وميض)
func show_conversations(items: Array) -> void:
	items = items.filter(func(c): return str(c.get("username", "")) != "botfather")
	var sig := JSON.stringify(items)
	if sig == last_sig:
		return
	last_sig = sig
	convs = items
	_render_list()

func _read_cache() -> Array:
	var f := FileAccess.open(CACHE, FileAccess.READ)
	if f == null:
		return []
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or d.get("uid", "") != Api.me.get("id", "x") or typeof(d.get("items")) != TYPE_ARRAY:
		return []
	return d.items

func _write_cache(items: Array) -> void:
	if items.is_empty():
		return
	var f := FileAccess.open(CACHE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"uid": Api.me.get("id", ""), "items": items}))

func _on_search(t: String) -> void:
	query = t.strip_edges().to_lower()
	if tab == 1:
		_load_channels()
	else:
		_render_list()

func _visible_convs() -> Array:
	var out := []
	for c in convs:
		match filter:
			1: if c.kind != "group": continue
			2: if c.kind != "channel": continue
			3: if int(c.unread) == 0: continue
		if query != "" and not str(c.title).to_lower().contains(query):
			continue
		out.append(c)
	var pins: Array = Pins.all()
	if not pins.is_empty():
		var top := []
		var rest := []
		for c in out:
			if str(c.id) in pins:
				top.append(c)
			else:
				rest.append(c)
		out = top + rest
	return out

func _render_list() -> void:
	for c in chat_list.get_children():
		c.queue_free()
	var items := _visible_convs()
	empty_box.visible = items.is_empty()
	for c in items:
		chat_list.add_child(_row(c))
	if not stagger_done and not items.is_empty():
		stagger_done = true
		Fx.stagger(chat_list, 0.04, 12)

func _row(c: Dictionary) -> Control:
	var b := Button.new()
	b.custom_minimum_size.y = 128
	b.clip_contents = true
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(0, 0, 0, 0)
	var press := StyleBoxFlat.new()
	press.bg_color = Color(UI.CARD, 0.7)
	for s in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(s, flat)
	b.add_theme_stylebox_override("pressed", press)
	b.pressed.connect(func(): open_chat.emit(c))

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 24
	row.offset_right = -24
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)

	var av := UI.avatar(c, 92)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(av)

	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 4)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var is_dev: bool = str(c.get("role", "")) == "developer"
	var nr := UI.name_row(str(c.title), 29, bool(c.get("verified", false)), is_dev)
	if c.kind == "group":
		nr.add_child(UI.icon_rect("users", 26, UI.MUTED))
	if Pins.has(str(c.id)):
		nr.add_child(UI.icon_rect("pin", 24, UI.MUTED))
	text.add_child(nr)
	var last_txt := str(c.last).replace("\n", " ").replace("\r", " ").strip_edges()
	if last_txt.length() > 90:
		last_txt = last_txt.substr(0, 90)
	var tk: int = int(ticks.get(str(c.id), 0))
	if tk > 0 and last_txt != "":
		last_txt = ("✓✓ " if tk == 2 else "✓ ") + last_txt
	var dr := Drafts.get_draft(str(c.id)).replace("\n", " ").strip_edges()
	if dr != "":
		last_txt = "✏️ مسودة: " + dr.substr(0, 70)
	var last := UI.label(last_txt if last_txt != "" else "ابدأ المحادثة", 23, UI.CYAN if dr != "" else (UI.MUTED if int(c.unread) == 0 else UI.TEXT))
	last.clip_text = true
	last.autowrap_mode = TextServer.AUTOWRAP_OFF
	last.max_lines_visible = 1
	last.custom_minimum_size.x = 10
	last.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	last.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(last)
	row.add_child(text)

	var side := VBoxContainer.new()
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 8)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := UI.label(UI.short_time(str(c.time)), 21, UI.GOLD if int(c.unread) > 0 else UI.MUTED)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(t)
	if int(c.unread) > 0:
		var badge := PanelContainer.new()
		var bs := UI.box(UI.GOLD, 24)
		bs.content_margin_left = 12
		bs.content_margin_right = 12
		bs.content_margin_top = 2
		bs.content_margin_bottom = 2
		badge.add_theme_stylebox_override("panel", bs)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_END
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var n := UI.label(str(mini(int(c.unread), 99)) + ("+" if int(c.unread) > 99 else ""), 20, Color.WHITE)
		n.add_theme_font_override("font", UI.font_black)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.custom_minimum_size.x = 14
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(n)
		side.add_child(badge)
	row.add_child(side)
	return b

# ---------------------------------------------------------------- القنوات

func _build_channels() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_left", 24)
	top.add_theme_constant_override("margin_right", 24)
	top.add_theme_constant_override("margin_top", 6)
	top.add_theme_constant_override("margin_bottom", 14)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 12)
	top.add_child(tv)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	tv.add_child(hb)
	var t := UI.label("القنوات العامة", 32, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(t)
	var mk := UI.button("إنشاء قناة", func(): open_new_channel.emit(), "gold", "plus")
	mk.custom_minimum_size = Vector2(0, 68)
	hb.add_child(mk)
	var jr := HBoxContainer.new()
	jr.add_theme_constant_override("separation", 10)
	var je := UI.field("الصق رابط دعوة للانضمام")
	je.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jr.add_child(je)
	var jb := UI.button("انضم", func(): _join_link(je), "soft", "paperclip")
	jb.custom_minimum_size = Vector2(0, 68)
	jr.add_child(jb)
	tv.add_child(jr)
	v.add_child(top)
	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	channel_list = VBoxContainer.new()
	channel_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	channel_list.add_theme_constant_override("separation", 0)
	scroll.add_child(channel_list)
	return v

func _join_link(edit: LineEdit) -> void:
	var c: Dictionary = await Api.join_by_link(edit.text)
	if c.is_empty():
		UI.toast("تم إرسال طلب الانضمام، بانتظار موافقة المشرف ⏳" if Api.join_pending else "رابط غير صالح")
		return
	edit.text = ""
	open_chat.emit(c)

func _load_channels() -> void:
	chan_seq += 1
	var mine := chan_seq
	var found: Array = await Api.discover_channels(query if tab == 1 else "")
	if mine != chan_seq or not is_inside_tree():
		return
	show_channels(found)

func show_channels(items: Array) -> void:
	for c in channel_list.get_children():
		c.queue_free()
	if items.is_empty():
		var l := UI.label("لا توجد قنوات عامة بعد.\nكن أول من ينشئ قناة!", 24, UI.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_top", 100)
		m.add_child(l)
		channel_list.add_child(m)
		return
	for c in items:
		channel_list.add_child(_channel_row(c))

func _channel_row(c: Dictionary) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var m := MarginContainer.new()
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 24)
	for side in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 14)
	pc.add_child(m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	m.add_child(row)
	var av := UI.avatar({"kind": "channel", "display_name": str(c.get("name", "")), "username": str(c.get("handle", ""))}, 88)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(av)
	var tx := VBoxContainer.new()
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tx.add_theme_constant_override("separation", 3)
	tx.add_child(UI.name_row(str(c.get("name", "")), 28))
	tx.add_child(UI.label("@%s  ·  %d مشترك" % [c.get("handle", ""), int(c.get("members", 0))], 21, UI.MUTED))
	if c.get("description") != null and str(c.description) != "":
		var d := UI.label(str(c.description), 21, Color(UI.TEXT, 0.75))
		d.clip_text = true
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tx.add_child(d)
	row.add_child(tx)
	var joined: bool = bool(c.get("joined", false))
	var btn := UI.button("فتح" if joined else "انضم", func(): _join(c, joined), "soft" if joined else "gold")
	btn.custom_minimum_size = Vector2(130, 68)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(btn)
	return pc

func _join(c: Dictionary, joined: bool) -> void:
	if not joined and not await Api.join_channel(str(c.id)):
		UI.toast("تعذر الانضمام للقناة")
		return
	open_chat.emit({"id": str(c.id), "kind": "channel", "is_group": true, "title": str(c.get("name", "")),
		"display_name": str(c.get("name", "")), "username": str(c.get("handle", "")), "handle": c.get("handle", null),
		"description": c.get("description", null), "my_role": "member", "members": int(c.get("members", 0)), "is_public": true})

# ---------------------------------------------------------------- Zeno AI

func _build_zeno() -> Control:
	var scroll := KScroll.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 40)
	m.add_theme_constant_override("margin_top", 30)
	m.add_theme_constant_override("margin_bottom", 40)
	scroll.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	m.add_child(v)
	var c := CenterContainer.new()
	var av := UI.avatar({"username": "zeno_ai", "display_name": "Zeno AI"}, 190)
	c.add_child(av)
	v.add_child(c)
	var t := UI.label("Zeno AI", 54, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var s := UI.label("مساعدك الذكي: يجيب على أسئلتك ويولّد الصور والملصقات", 25, UI.MUTED)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	var go := UI.button("ابدأ المحادثة", func(): _open_zune(""), "gold", "sparkles")
	go.custom_minimum_size.y = 92
	v.add_child(go)
	var h := UI.label("جرّب أن تكتب:", 23, UI.MUTED)
	v.add_child(h)
	for ex in ["اشرح لي الذكاء الاصطناعي ببساطة", "/imagine غروب الشمس على الصحراء", "/sticker قطة سعيدة", "اكتب لي رسالة اعتذار مهذبة"]:
		var e: String = ex
		var b := UI.button(e, func(): _open_zune(e), "soft")
		b.custom_minimum_size.y = 76
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(b)
	var bk := UI.button("Zeno AI الاحتياطي ✨ — النسخة الأصلية", func(): _open_zeno(""), "ghost", "sparkles")
	bk.custom_minimum_size.y = 76
	v.add_child(bk)
	var note := UI.label("في أي محادثة أو مجموعة اكتب @zeno أو /imagine أو /sticker ليستجيب Zeno.", 20, UI.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	return scroll

func _open_botfather() -> void:
	var conv: Dictionary = await Api.botfather_conversation()
	if conv.is_empty():
		UI.toast("تعذر فتح BotFather")
		return
	conv["prefill"] = "/help"
	open_chat.emit(conv)

func _open_zune(prefill := "") -> void:
	var conv: Dictionary = await Api.zune_conversation()
	if conv.is_empty():
		await _open_zeno(prefill)  # احتياطي تلقائي
		return
	conv["prefill"] = prefill
	open_chat.emit(conv)

func _open_zeno(prefill: String) -> void:
	var conv: Dictionary = await Api.zeno_conversation()
	if conv.is_empty():
		UI.toast("تعذر فتح Zeno AI، تأكد من الإنترنت")
		return
	conv["prefill"] = prefill
	open_chat.emit(conv)
