extends Control
## شاشة المحادثة: نص وصور وملصقات، قنوات للقراءة فقط لغير المشرفين، وZeno AI
const KScroll := preload("res://scripts/kscroll.gd")

const Photo := preload("res://scripts/photo.gd")
const Stickers := preload("res://scripts/stickers.gd")
const GifEnc := preload("res://scripts/gif_encoder.gd")

signal closed
signal open_info(conv)

const ZENO_TRIGGER := "^\\s*(@zeno|/zeno|/?imagine\\s|/?sticker\\s|/?ارسم\\s|/?ملصق\\s|/?صورة\\s)"

var conv := {}
var scroll: ScrollContainer
var msgs: VBoxContainer
var input: LineEdit
var bot_chips_scroll: ScrollContainer
var bot_chips: HBoxContainer
var send_btn: Button
var timer: Timer
var photo: Node
var sticker_panel: Control
var zeno_img := false
var zeno_label: Label
var last_id := 0
var marked_id := 0
var polling := false
var sending := false
var zeno_until := 0.0
var trigger_re := RegEx.new()
var can_post := true
var nodes := {}
var fast_until := 0.0
var idle_since := 0.0
var loader: Control
var rx_boxes := {}
var oldest_id := 0
var loading_old := false
var no_more := false
var inertia := 0.0
var initial_done := false
var rec_btn: Button
var rec: VoiceRec
var rec_timer: Timer
var audio_player: AudioStreamPlayer
var audio_cache := {}
var playing_path := ""
var msg_data := {}
var rx_tick := 0
var reply_id := 0
var edit_id := 0
var ctx_bar: Control
var ctx_label: Label
var peer_read := 0
var sub_label: Label
var peer_seen := ""
var typing_names: Array = []
var last_typing_sent := 0.0
var search_edit: LineEdit
var col_root: VBoxContainer
var kb_lift := 0.0
var poll_boxes := {}
var base_win_h := 0
var kb_works := false
var focus_t := 0.0
var ticks := {}
var ob_restored := false
var outbox: Array = []   # رسائل بانتظار الإنترنت: {text, node}

func _cache_path() -> String:
	return "user://m_%s.json" % str(conv.id)

func _save_cache(fresh: Array) -> void:
	var old: Array = []
	var f := FileAccess.open(_cache_path(), FileAccess.READ)
	if f != null:
		var d = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_ARRAY:
			old = d
	old.append_array(fresh)
	if old.size() > 80:
		old = old.slice(old.size() - 80)
	var w := FileAccess.open(_cache_path(), FileAccess.WRITE)
	if w != null:
		w.store_string(JSON.stringify(old))

func _cache_remove(mid: int) -> void:
	var f := FileAccess.open(_cache_path(), FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_ARRAY:
		return
	var keep: Array = []
	for m in d:
		if typeof(m) == TYPE_DICTIONARY and int(m.get("id", -1)) == mid:
			continue
		keep.append(m)
	var w := FileAccess.open(_cache_path(), FileAccess.WRITE)
	if w != null:
		w.store_string(JSON.stringify(keep))

func _load_cache() -> void:
	var f := FileAccess.open(_cache_path(), FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_ARRAY and not d.is_empty():
		# نعرض آخر 30 رسالة فقط عند الفتح (الأقدم تُحمَّل بالسحب لأعلى) كي تفتح المحادثة فوراً
		if d.size() > 30:
			d = d.slice(d.size() - 30)
		show_messages(d, false)
		if is_instance_valid(loader):
			loader.queue_free()

func _ready() -> void:
	Api.open_conv = str(conv.id)
	trigger_re.compile(ZENO_TRIGGER)
	var kind := str(conv.get("kind", "direct"))
	var role := str(conv.get("my_role", "member"))
	can_post = (kind != "channel" and str(conv.get("send_policy", "all")) == "all") or role == "owner" or role == "admin"
	photo = Photo.new()
	photo.mode = "media"
	add_child(photo)
	photo.picked.connect(_on_photo)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	col_root = col
	col.add_child(_header())

	scroll = KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 22)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	scroll.add_child(pad)
	msgs = VBoxContainer.new()
	msgs.add_theme_constant_override("separation", 10)
	pad.add_child(msgs)

	pin_bar = Button.new()
	pin_bar.flat = true
	pin_bar.visible = false
	pin_bar.clip_text = true
	pin_bar.alignment = HORIZONTAL_ALIGNMENT_LEFT
	pin_bar.custom_minimum_size.y = 64
	pin_bar.add_theme_font_size_override("font_size", 22)
	pin_bar.add_theme_stylebox_override("normal", UI.box(UI.CARD, 0))
	col.add_child(pin_bar)
	col.move_child(pin_bar, 1)
	search_edit = UI.field("ابحث في هذه المحادثة")
	search_edit.visible = false
	search_edit.text_changed.connect(_on_search)
	col.add_child(search_edit)
	col.move_child(search_edit, 1)
	_render_pin()
	zeno_label = UI.label("  Zeno AI يكتب…", 22, UI.CYAN)
	zeno_label.visible = false
	col.add_child(zeno_label)

	sticker_panel = _build_stickers()
	sticker_panel.visible = false
	col.add_child(sticker_panel)
	col.add_child(_footer())

	loader = UI.loading(scroll, "", 0.0)
	timer = Timer.new()
	timer.wait_time = 1.0
	Api.mark_read_all(str(conv.id))  # يظهر للطرف الآخر فوراً أنك فتحت المحادثة
	timer.timeout.connect(_poll)
	add_child(timer)
	timer.start()
	if str(conv.get("prefill", "")) != "" and input != null:
		input.text = str(conv.prefill)
	_setup_scroll()
	_load_cache()
	_poll()

func _subtitle() -> String:
	var kind := str(conv.get("kind", "direct"))
	if kind == "channel":
		return "قناة · %d مشترك" % int(conv.get("members", 0)) if int(conv.get("members", 0)) > 0 else "قناة"
	if kind == "group":
		return "مجموعة · %d عضو" % int(conv.get("members", 0)) if int(conv.get("members", 0)) > 0 else "مجموعة"
	if str(conv.get("username", "")) == Api.ZENO_USERNAME or _is_zune():
		return "مساعد ذكي · يجيب ويولّد الصور"
	if bool(conv.get("is_bot", false)):
		return "بوت"
	return "@" + str(conv.get("username", ""))

func _is_chatty_bot() -> bool:
	return bool(conv.get("is_bot", false)) and str(conv.get("kind", "direct")) == "direct" and str(conv.get("username", "")) not in ["botfather", "zune_ai", Api.ZENO_USERNAME]

## أزرار الأوامر السريعة أسفل المحادثة (مثل واتساب للأعمال): ضغطة = إرسال الأمر
func _load_bot_chips() -> void:
	var info: Dictionary = await Api.bot_info(str(conv.get("username", "")))
	if not is_inside_tree():
		return
	var bio := str(info.bio).strip_edges()
	if bio != "" and is_instance_valid(sub_label) and typing_names.is_empty():
		sub_label.text = "بوت · " + (bio.substr(0, 34) + "…" if bio.length() > 34 else bio)
	var cmds: Array = info.commands
	if cmds.is_empty():
		return
	for c in bot_chips.get_children():
		c.queue_free()
	for i in mini(cmds.size(), 12):
		var cmd: String = cmds[i].command
		var b := UI.button("/" + cmd, func():
			input.text = "/" + cmd
			_send(), "soft")
		b.custom_minimum_size.y = 58
		b.add_theme_font_size_override("font_size", 21)
		bot_chips.add_child(b)
	var more := UI.button("☰ كل الأوامر", func():
		var opts: Array = []
		for c in cmds:
			var cc: Dictionary = c
			opts.append({"text": "/%s — %s" % [cc.command, cc.description], "icon": "terminal", "cb": func():
				input.text = "/" + str(cc.command)
				_send()})
		UI.sheet("أوامر البوت", opts), "gold")
	more.custom_minimum_size.y = 58
	more.add_theme_font_size_override("font_size", 21)
	bot_chips.add_child(more)
	bot_chips_scroll.visible = true
	Fx.stagger(bot_chips, 0.04, 12)

## اقتراحات سريعة لمحادثة الذكاء الاصطناعي: تعبّئ الخانة وتنتظر إكمالك
func _load_ai_chips() -> void:
	var presets := [
		["🔎 ابحث", "ابحث عن "], ["🎨 ارسم", "ارسم "], ["✨ ملصق", "/sticker "],
		["🎞️ ملصق متحرك", "ابعتلي ملصق متحرك "], ["📁 اصنع ملف", "اصنع لي ملف "],
		["📝 لخّص", "لخّص لي: "], ["💻 اشرح كود", "اشرح هذا الكود: "], ["🌍 ترجم", "ترجم للإنجليزية: "]]
	for p in presets:
		var pre: String = p[1]
		var b := UI.button(p[0], func():
			input.text = pre
			input.caret_column = pre.length()
			input.grab_focus(), "soft")
		b.custom_minimum_size.y = 58
		b.add_theme_font_size_override("font_size", 21)
		bot_chips.add_child(b)
	bot_chips_scroll.visible = true
	Fx.stagger(bot_chips, 0.04, 12)

func _header() -> Control:
	var head_bg := UI.header_bar()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head_bg.add_child(head)
	head.add_child(UI.icon_button("arrow-left", back))
	var tap := Button.new()
	tap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tap.custom_minimum_size.y = 80
	for s in ["normal", "hover", "pressed", "focus"]:
		tap.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	tap.pressed.connect(func(): open_info.emit(conv))
	head.add_child(tap)
	var inner := HBoxContainer.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.add_theme_constant_override("separation", 14)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tap.add_child(inner)
	var av := UI.avatar(conv, 68)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(av)
	var tv := VBoxContainer.new()
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(UI.name_row(str(conv.get("title", "")), 30, bool(conv.get("verified", false)), str(conv.get("role", "")) == "developer"))
	var sub := UI.label(_subtitle(), 20, UI.MUTED)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_label = sub
	tv.add_child(sub)
	inner.add_child(tv)
	if str(conv.get("kind", "direct")) == "direct" and not bool(conv.get("is_bot", false)) and str(conv.get("username", "")) != Api.ZENO_USERNAME:
		head.add_child(UI.icon_button("phone", func():
			var cm = get_tree().get_first_node_in_group("call_manager")
			if cm != null:
				cm.start(conv)))
	if _is_zune():
		var vb := UI.icon_button("mic-off", func(): pass)
		vb.pressed.connect(func():
			var on: bool = not bool(vb.get_meta("on", false))
			vb.set_meta("on", on)
			vb.icon = UI.icon("mic" if on else "mic-off")
			Api.rpc_ok("set_zune_voice", {"p_on": on})
			UI.toast("الرد الصوتي: " + ("مفعّل 🔊" if on else "متوقف")))
		head.add_child(vb)
		_init_zune_voice(vb)
	if can_post:
		head.add_child(UI.icon_button("sparkles", _ai_menu))
	head.add_child(UI.icon_button("search", _toggle_search))
	head.add_child(UI.icon_button("info", func(): open_info.emit(conv)))
	return head_bg

func _footer() -> Control:
	var foot_bg := PanelContainer.new()
	var fst := UI.box(UI.PANEL, 0)
	fst.border_width_top = 1
	fst.border_color = UI.LINE
	fst.set_content_margin_all(12)
	foot_bg.add_theme_stylebox_override("panel", fst)
	if not can_post:
		var l := UI.label("المشرفون وحدهم يرسلون هنا" if str(conv.get("kind", "")) != "channel" else "هذه القناة للقراءة فقط، المشرفون وحدهم ينشرون فيها", 23, UI.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.y = 76
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		foot_bg.add_child(l)
		return foot_bg
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 8)
	foot_bg.add_child(wrap)
	var cb := PanelContainer.new()
	cb.add_theme_stylebox_override("panel", UI.box(UI.CARD, 16))
	cb.visible = false
	ctx_bar = cb
	var ch := HBoxContainer.new()
	cb.add_child(ch)
	ctx_label = UI.label("", 22, UI.MUTED)
	ctx_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctx_label.clip_text = true
	ctx_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	ch.add_child(ctx_label)
	ch.add_child(UI.icon_button("x", _clear_ctx))
	wrap.add_child(cb)
	bot_chips_scroll = ScrollContainer.new()
	bot_chips_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bot_chips_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bot_chips_scroll.custom_minimum_size.y = 70
	bot_chips_scroll.visible = false
	bot_chips = HBoxContainer.new()
	bot_chips.add_theme_constant_override("separation", 8)
	bot_chips_scroll.add_child(bot_chips)
	wrap.add_child(bot_chips_scroll)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	wrap.add_child(foot)
	if _is_chatty_bot():
		_load_bot_chips.call_deferred()
	elif _is_zune() or str(conv.get("username", "")) == Api.ZENO_USERNAME:
		_load_ai_chips.call_deferred()
	foot.add_child(_round_btn("paperclip", func(): UI.sheet("إرفاق", [
		{"text": "كاميرا", "icon": "camera", "cb": _open_camera},
		{"text": "صورة", "icon": "image", "cb": func(): photo.pick()},
		{"text": "ملف (pdf, zip, docx, mp3…)", "icon": "file-text", "cb": _pick_file},
		{"text": "توليد صورة بالذكاء الاصطناعي ✨", "icon": "sparkles", "cb": _imagine_dialog},
		{"text": "كبسولة زمنية ⏳ (رسالة تُفتح في المستقبل)", "icon": "lock", "cb": _capsule_dialog},
		{"text": "استطلاع رأي", "icon": "check-check", "cb": _poll_dialog},
		{"text": "✨ لخّص المحادثة", "icon": "sparkles", "cb": _ai_summarize},
		{"text": "💡 ردود مقترحة", "icon": "sparkles", "cb": _ai_replies},
		{"text": "✍️ حسّن صياغة نصي", "icon": "sparkles", "cb": _ai_rewrite_menu},
		{"text": "سؤال مفتوح ❓ (الجميع يجيبون بنص)", "icon": "message-circle", "cb": func(): _text_dialog("سؤال مفتوح", "اكتب سؤالك للمشتركين", 300, _post_question)}])))
	input = UI.field("اكتب رسالة")
	input.custom_minimum_size.y = 76
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.max_length = 4000
	input.add_theme_stylebox_override("normal", UI.box(UI.CARD, 38, UI.LINE, 1))
	input.add_theme_stylebox_override("focus", UI.box(UI.CARD, 38, UI.GOLD, 1))
	input.text_submitted.connect(func(_t): _send())
	input.text = Drafts.get_draft(str(conv.id))
	input.text_changed.connect(_on_typing)
	foot.add_child(input)
	rec_btn = _round_btn("mic", _toggle_rec)
	foot.add_child(rec_btn)
	foot.add_child(_round_btn("sticker", _toggle_stickers))
	send_btn = UI.button("", _send, "gold", "send")
	send_btn.custom_minimum_size = Vector2(76, 76)
	for s in ["normal", "hover", "pressed", "disabled"]:
		send_btn.add_theme_stylebox_override(s, UI.box(UI.GOLD if s != "disabled" else UI.CARD2, 38))
	send_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(send_btn)
	return foot_bg

func _round_btn(icon_name: String, cb: Callable) -> Button:
	var b := UI.icon_button(icon_name, cb)
	b.custom_minimum_size = Vector2(68, 68)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_constant_override("icon_max_width", 38)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(k, UI.MUTED)
	return b

func _build_stickers() -> Control:
	var pc := PanelContainer.new()
	var st := UI.box(UI.PANEL, 0)
	st.border_width_top = 1
	st.border_color = UI.LINE
	st.set_content_margin_all(14)
	pc.add_theme_stylebox_override("panel", st)
	pc.custom_minimum_size.y = 400
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	var t_mine := UI.button("ملصقاتي", func(): _st_tab(false), "gold")
	var t_net := UI.button("متحركة 🌐", func(): _st_tab(true), "soft")
	var t_ai := UI.button("✨ AI", _st_ai, "soft")
	var t_em := UI.button("😀 إيموجي", _st_emoji, "soft")
	for tb in [t_mine, t_net, t_em, t_ai]:
		tb.custom_minimum_size.y = 64
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_font_size_override("font_size", 21)
		tabs.add_child(tb)
	st_tab_btns = [t_mine, t_net]
	var sc := KScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	st_mine_scroll = sc
	st_online = _build_online_stickers()
	st_online.visible = false
	v.add_child(st_online)
	st_emoji = _build_emoji_picker()
	st_emoji.visible = false
	v.add_child(st_emoji)
	var g := GridContainer.new()
	g.columns = 4
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	sc.add_child(g)
	st_grid = g
	var plus := UI.button("", func(): _sticker_menu(), "soft", "plus")
	plus.custom_minimum_size = Vector2(150, 150)
	g.add_child(plus)
	for n in Stickers.NAMES:
		var name: String = n
		var b := TextureButton.new()
		b.texture_normal = Stickers.texture(name)
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.custom_minimum_size = Vector2(150, 150)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			Fx.bounce(b)
			_send_sticker(name))
		g.add_child(b)
	var hint := UI.label("لملصق مخصص اكتب: /sticker وصف الملصق  (يرسمه Zeno AI)", 20, UI.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	return pc

var st_grid: GridContainer
var st_tab_btns: Array = []
var st_mine_scroll: Control
var st_online: Control
var st_online_grid: GridContainer
var st_online_edit: LineEdit
var st_online_ver := 0
var st_save_only := false
var saved_nodes: Array = []
var shimmer_node: Control

var st_emoji: Control

func _build_emoji_picker() -> Control:
	var sc := KScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var g := GridContainer.new()
	g.columns = 6
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	sc.add_child(g)
	for n in Emojis.NAMES:
		var name: String = n
		var b := TextureButton.new()
		b.texture_normal = load(Emojis.tex_path(name))
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.custom_minimum_size = Vector2(96, 96)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			Fx.bounce(b)
			var c := input.caret_column
			input.text = input.text.insert(c, ":%s:" % name)
			input.caret_column = c + name.length() + 2)
		g.add_child(b)
	return sc

func _st_emoji() -> void:
	st_mine_scroll.visible = false
	st_online.visible = false
	st_emoji.visible = true
	for i in 2:
		var b: Button = st_tab_btns[i]
		b.add_theme_stylebox_override("normal", UI.box(UI.PANEL, 18, UI.LINE, 1))
		b.add_theme_color_override("font_color", UI.TEXT)

func _st_tab(online: bool) -> void:
	st_emoji.visible = false
	st_mine_scroll.visible = not online
	st_online.visible = online
	for i in 2:
		var b: Button = st_tab_btns[i]
		var on := (i == 1) == online
		b.add_theme_stylebox_override("normal", UI.box(UI.GOLD if on else UI.PANEL, 18, UI.LINE, 1))
		b.add_theme_color_override("font_color", Color.BLACK if on else UI.TEXT)
	if online and st_online_grid.get_child_count() == 0:
		_online_search("")

func _st_ai() -> void:
	sticker_panel.visible = false
	input.text = "/sticker "
	input.caret_column = input.text.length()
	input.grab_focus()
	UI.toast("اكتب وصف الملصق ثم أرسل ✨")

func _build_online_stickers() -> Control:
	var v := VBoxContainer.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	st_online_edit = UI.field("ابحث: قطة، ضحك، حب، نار…")
	st_online_edit.text_submitted.connect(func(t: String): _online_search(t))
	v.add_child(st_online_edit)
	var sc := KScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var g := GridContainer.new()
	g.columns = 4
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	sc.add_child(g)
	st_online_grid = g
	return v

func _online_search(q: String) -> void:
	st_online_ver += 1
	var ver := st_online_ver
	for c in st_online_grid.get_children():
		c.queue_free()
	var wait := UI.label("جارٍ البحث…", 22, UI.MUTED)
	st_online_grid.add_child(wait)
	var items: Array = await Api.sticker_search(q.strip_edges())
	if not is_inside_tree() or ver != st_online_ver:
		return
	for c in st_online_grid.get_children():
		c.queue_free()
	if items.is_empty():
		st_online_grid.add_child(UI.label("لا نتائج أو لا يوجد اتصال", 22, UI.MUTED))
		return
	for it in items:
		var item: Dictionary = it
		var b := TextureButton.new()
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.custom_minimum_size = Vector2(150, 150)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			Fx.bounce(b)
			UI.sheet("ملصق متحرك", [
				{"text": "إرسال", "icon": "send", "cb": func(): _online_send(item, false)},
				{"text": "حفظ في ملصقاتي", "icon": "star", "cb": func(): _online_send(item, true)}]))
		st_online_grid.add_child(b)
		_load_thumb(b, str(item.get("thumb", "")), ver)

func _load_thumb(b: TextureButton, u: String, ver: int) -> void:
	var bytes: PackedByteArray = await Api.http_bytes(u, 20.0)
	if bytes.is_empty() or not is_instance_valid(b) or ver != st_online_ver:
		return
	var img := Image.new()
	if img.load_svg_from_buffer(bytes, 4.0) != OK:
		return
	b.texture_normal = ImageTexture.create_from_image(img)

func _online_send(item: Dictionary, save_only: bool) -> void:
	UI.toast("جارٍ التحميل…")
	var bytes: PackedByteArray = await Api.http_bytes(str(item.get("gif", "")), 60.0)
	if bytes.size() < 14 or bytes.slice(0, 3).get_string_from_ascii() != "GIF":
		UI.toast("تعذر تحميل الملصق")
		return
	var fn := "%s/%d.gif" % [_saved_dir(), Time.get_ticks_usec()] if save_only else "user://send_tmp.gif"
	if save_only:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_saved_dir()))
	var f := FileAccess.open(fn, FileAccess.WRITE)
	if f == null:
		UI.toast("تعذر الحفظ")
		return
	f.store_buffer(bytes)
	f.close()
	if save_only:
		UI.toast("⭐ حُفظ في ملصقاتي")
	else:
		_send_gif(fn)

## الملصقات المحفوظة (PNG وGIF محلية)
func _saved_dir() -> String:
	return "user://saved_stickers"

func _fill_saved() -> void:
	for n in saved_nodes:
		if is_instance_valid(n):
			n.queue_free()
	saved_nodes.clear()
	var d := DirAccess.open(_saved_dir())
	if d == null:
		return
	for fn in d.get_files():
		var path := _saved_dir() + "/" + fn
		var is_gif := fn.ends_with(".gif")
		if not (fn.ends_with(".png") or is_gif):
			continue
		var b := TextureButton.new()
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.custom_minimum_size = Vector2(150, 150)
		if is_gif:
			var gd := GifDecoder.decode(FileAccess.get_file_as_bytes(path), 128, 1)
			if gd.frames.is_empty():
				continue
			b.texture_normal = ImageTexture.create_from_image(gd.frames[0])
		else:
			var img := Image.load_from_file(path)
			if img == null:
				continue
			b.texture_normal = ImageTexture.create_from_image(img)
		b.pressed.connect(func():
			Fx.bounce(b)
			if is_gif:
				_send_gif(path)
			else:
				_send_saved(path))
		b.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
				_saved_delete(path))
		st_grid.add_child(b)
		st_grid.move_child(b, 1)
		saved_nodes.append(b)

func _saved_delete(path: String) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_fill_saved()

func _send_saved(path: String) -> void:
	if sending:
		return
	var img := Image.load_from_file(path)
	if img == null:
		return
	sending = true
	sticker_panel.visible = false
	var up: String = await Api.upload_sticker(str(conv.id), img.save_png_to_buffer())
	var id := 0
	if up != "":
		id = await Api.send_message(str(conv.id), "", "sticker", up)
	sending = false
	if id > 0:
		_poll()
	else:
		UI.toast("تعذر إرسال الملصق")

## حفظ ملصق وصل من شخص آخر في مجموعتي
func _save_sticker(path: String) -> void:
	var tex: Texture2D = await Api.fetch_media(path)
	if tex == null:
		UI.toast("تعذر حفظ الملصق")
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_saved_dir()))
	var fn := "%s/%d.png" % [_saved_dir(), Time.get_ticks_usec()]
	tex.get_image().save_png(fn)
	UI.toast("⭐ حُفظ الملصق في ملصقاتي")

var st_photo: Node
var st_sound := false

## يرفع ملف البوت الجاهز (my_bot.mjs) إلى المحادثة
func _send_bot_file(bt: Dictionary) -> void:
	if sending:
		return
	sending = true
	UI.toast("جارٍ تجهيز الملف…")
	var bytes: PackedByteArray = BotTemplate.make(str(bt.username), str(bt.token)).to_utf8_buffer()
	var up: String = await Api.upload_file(str(conv.id), bytes, "txt")
	var id := 0
	if up != "" and not up.begins_with("!"):
		id = await Api.send_message(str(conv.id), "my_bot.mjs", "file", up)
	sending = false
	if not is_inside_tree():
		return
	if id > 0:
		UI.toast("📄 أُرسل الملف. حمّله وشغّله (الشرح بداخله)")
		_poll()
	else:
		UI.toast("تعذر إنشاء الملف")

func _text_to_gif(t: String) -> void:
	var g := preload("res://scripts/gif_maker_screen.gd").new()
	g.seed_text = t.left(120)
	g.can_send = can_post
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.z_index = 100
	g.send_gif.connect(func(b: PackedByteArray):
		var f := FileAccess.open("user://send_tmp.gif", FileAccess.WRITE)
		f.store_buffer(b)
		f.close()
		_send_gif("user://send_tmp.gif"))
	add_child(g)

func _pick_gif(save_only := false) -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		UI.toast("اختيار الملفات غير مدعوم على هذا الجهاز")
		return
	var err := DisplayServer.file_dialog_show("اختر GIF", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		PackedStringArray(["*.gif;ملصقات GIF;image/gif"]),
		func(ok: bool, paths: PackedStringArray, _f: int):
			if ok and not paths.is_empty():
				if save_only:
					_save_gif_file.call_deferred(paths[0])
				else:
					_send_gif.call_deferred(paths[0]))
	if err != OK:
		UI.toast("تعذر فتح الملفات")

func _save_gif_file(path: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 14 or bytes.slice(0, 3).get_string_from_ascii() != "GIF" or bytes.size() > 3 * 1024 * 1024:
		UI.toast("الملف ليس GIF صالحاً (الحد 3MB)")
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_saved_dir()))
	var f := FileAccess.open("%s/%d.gif" % [_saved_dir(), Time.get_ticks_usec()], FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	UI.toast("⭐ حُفظ في ملصقاتي")
	_fill_saved()

func _send_gif(path: String) -> void:
	if sending:
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 14 or bytes.slice(0, 3).get_string_from_ascii() != "GIF":
		UI.toast("الملف ليس GIF صالحاً")
		return
	sending = true
	sticker_panel.visible = false
	UI.toast("جارٍ رفع الـ GIF…")
	var up: String = await Api.upload_gif(str(conv.id), bytes)
	if up.begins_with("!"):
		sending = false
		UI.toast(up.substr(1))
		return
	var id := 0
	if up != "":
		id = await Api.send_message(str(conv.id), "", "sticker", up)
	sending = false
	if not is_inside_tree():
		return
	if id > 0:
		Fx.burst(self, size / 2.0)
		_poll()
	else:
		UI.toast("تعذر إرسال الـ GIF")

# ---------------------------------------------------------------- ملصق متحرك من فيديو
func _pick_video() -> void:
	if BgNotify.bridge() == null:
		UI.toast("هذه الميزة تعمل على أندرويد فقط")
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		UI.toast("اختيار الملفات غير مدعوم على هذا الجهاز")
		return
	var err := DisplayServer.file_dialog_show("اختر فيديو", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		PackedStringArray(["*.mp4,*.mov,*.3gp,*.webm,*.mkv;فيديو;video/*"]),
		func(ok: bool, paths: PackedStringArray, _f: int):
			if ok and not paths.is_empty():
				_video_choose.call_deferred(paths[0]))
	if err != OK:
		UI.toast("تعذر فتح الملفات")

func _video_choose(src: String) -> void:
	var f := FileAccess.open(src, FileAccess.READ)
	if f == null:
		UI.toast("تعذر قراءة الفيديو")
		return
	if f.get_length() > 80 * 1024 * 1024:
		UI.toast("الفيديو كبير (الحد 80MB)")
		return
	var tmp := "user://vid_tmp.mp4"
	var w := FileAccess.open(tmp, FileAccess.WRITE)
	if w == null:
		return
	while f.get_position() < f.get_length():
		w.store_buffer(f.get_buffer(1048576))
	w.close()
	f.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	var dur_ms: int = int(BgNotify.bridge().videoDurationMs(abs_tmp))
	if dur_ms <= 0:
		UI.toast("تعذر قراءة الفيديو. إن لم تثبّت آخر APK فثبّته")
		return
	var opts: Array = []
	for sec in [3, 6, 10]:
		var sc: int = sec
		if dur_ms >= sc * 1000 or sc == 3:
			opts.append({"text": "أول %d ثوانٍ" % sc, "icon": "play", "cb": func(): _video_make(abs_tmp, 0, sc * 1000)})
	if dur_ms > 12000:
		opts.append({"text": "10 ثوانٍ من المنتصف", "icon": "play", "cb": func(): _video_make(abs_tmp, dur_ms / 2 - 5000, 10000)})
	UI.sheet("مدة الملصق (الفيديو %d ثانية)" % int(dur_ms / 1000.0), opts)

func _video_make(abs_tmp: String, start_ms: int, dur_ms: int) -> void:
	if sending:
		return
	sending = true
	sticker_panel.visible = false
	UI.toast("جارٍ تجهيز الملصق المتحرك… قد يستغرق دقيقة")
	var dir := ProjectSettings.globalize_path("user://vid_frames")
	var out := [0, PackedByteArray()]
	var th := Thread.new()
	th.start(func():
		var d := DirAccess.open("user://")
		if d.dir_exists("vid_frames"):
			var fd := DirAccess.open("user://vid_frames")
			for fn in fd.get_files():
				fd.remove(fn)
		var n: int = int(BgNotify.bridge().extractFrames(abs_tmp, dir, start_ms, dur_ms, 8, 256))
		out[0] = n
		if n < 2:
			return
		var frames: Array = []
		for i in n:
			var im := Image.load_from_file("%s/f%03d.jpg" % [dir, i])
			if im != null:
				frames.append(im)
		for side in [256, 208, 168, 136, 112]:
			var gif: PackedByteArray = GifEnc.encode(frames, 12, true, side)
			out[1] = gif
			if gif.size() <= 2900 * 1024:
				break)
	while th.is_alive():
		await get_tree().process_frame
		if not is_inside_tree():
			th.wait_to_finish()
			return
	th.wait_to_finish()
	sending = false
	var gif_bytes: PackedByteArray = out[1]
	if gif_bytes.size() < 14 or gif_bytes.size() > 3 * 1024 * 1024:
		UI.toast("تعذر إنشاء الملصق (الفيديو طويل أو ثقيل). جرّب مدة أقصر")
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_saved_dir()))
	var sp := "%s/%d.gif" % [_saved_dir(), Time.get_ticks_usec()]
	var sf := FileAccess.open(sp, FileAccess.WRITE)
	sf.store_buffer(gif_bytes)
	sf.close()
	_send_gif(sp)

func _sticker_menu() -> void:
	UI.sheet("صنع ملصق", [
		{"text": "ملصق GIF متحرك", "icon": "sparkles", "cb": _pick_gif},
		{"text": "ملصق من صورة المعرض", "icon": "image", "cb": func(): _pick_sticker(false)},
		{"text": "حفظ ملصق من المعرض في ملصقاتي", "icon": "star", "cb": func(): _pick_sticker(false, true)},
		{"text": "حفظ GIF في ملصقاتي", "icon": "star", "cb": func(): _pick_gif(true)},
		{"text": "ملصق متحرك من فيديو (بلا صوت)", "icon": "play", "cb": _pick_video},
		{"text": "ملصق صوتي (صورة + صوت حتى 5 ثوانٍ)", "icon": "mic", "cb": func(): _pick_sticker(true)}])

func _pick_sticker(with_sound: bool, save_only := false) -> void:
	st_sound = with_sound
	st_save_only = save_only
	if st_photo == null:
		st_photo = Photo.new()
		st_photo.mode = "media"
		add_child(st_photo)
		st_photo.picked.connect(_on_sticker_image)
	st_photo.pick()

func _on_sticker_image(_jpg: PackedByteArray, img: Image) -> void:
	if st_save_only:
		st_save_only = false
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_saved_dir()))
		StickerMaker.stickerize(img).save_png("%s/%d.png" % [_saved_dir(), Time.get_ticks_usec()])
		UI.toast("⭐ حُفظ في ملصقاتي")
		_fill_saved()
		return
	var sound := {}
	if st_sound:
		sound = await _record_sticker_sound()
		if sound.is_empty():
			return
	if sending:
		return
	sending = true
	sticker_panel.visible = false
	UI.toast("جارٍ تجهيز الملصق…")
	await get_tree().process_frame
	var sticker_img := StickerMaker.stickerize(img)
	var png := sticker_img.save_png_to_buffer()
	if not st_sound:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_saved_dir()))
		sticker_img.save_png("%s/%d.png" % [_saved_dir(), Time.get_ticks_usec()])
	var path: String = await Api.upload_sticker(str(conv.id), png)
	var body := ""
	if path != "" and not sound.is_empty():
		var sp: String = await Api.upload_file(str(conv.id), sound.wav, "wav")
		if sp != "" and not sp.begins_with("!"):
			body = "snd:" + sp
	var id := 0
	if path != "":
		id = await Api.send_message(str(conv.id), body, "sticker", path)
	sending = false
	if not is_inside_tree():
		return
	if id > 0:
		Fx.burst(self, size / 2.0)
		_poll()
	else:
		UI.toast("تعذر إرسال الملصق")

## نافذة تسجيل صوت الملصق. ترجع {wav} أو {} عند الإلغاء
func _record_sticker_sound() -> Dictionary:
	var vr := VoiceRec.new()
	vr.max_seconds = 5
	add_child(vr)
	var layer := Control.new()
	layer.theme = UI.theme
	layer.z_index = 230
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 28, UI.LINE, 1))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size.x = 640
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var info := UI.label("سجّل صوت الملصق (حتى 5 ثوانٍ)", 26, UI.TEXT)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	var state := {"done": false, "result": {}}
	var rb: Button
	rb = UI.button("ابدأ التسجيل", func():
		if not vr.recording:
			if await vr.start():
				rb.text = "إيقاف وإرسال"
			else:
				UI.toast("يلزم السماح بالميكروفون")
		else:
			state.result = vr.stop()
			state.done = true, "gold", "mic")
	v.add_child(rb)
	v.add_child(UI.button("إلغاء", func():
		vr.stop()
		state.done = true, "ghost"))
	layer.add_child(panel)
	get_tree().root.add_child(layer)
	while not state.done:
		if not vr.recording and not vr.auto_result.is_empty():
			state.result = vr.auto_result
			state.done = true
		elif vr.recording:
			info.text = "● %.0f / 5 ث" % vr.elapsed
		await get_tree().create_timer(0.2).timeout
		if not is_inside_tree():
			break
	layer.queue_free()
	vr.queue_free()
	return state.result

func _toggle_stickers() -> void:
	sticker_panel.visible = not sticker_panel.visible
	if sticker_panel.visible and st_grid != null:
		_fill_saved()
		Fx.stagger(st_grid, 0.03, 20)

func back() -> void:
	if sticker_panel != null and sticker_panel.visible:
		sticker_panel.visible = false
		return
	if last_id > 0:
		await Api.mark_read_all(str(conv.id))
	closed.emit()

# ---------------------------------------------------------------- الجلب

var app_bg := false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		app_bg = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		app_bg = false
		if timer != null:
			_poll()

func _poll() -> void:
	if polling or app_bg:
		return
	polling = true
	if not outbox.is_empty():
		await _flush_outbox()
	var fresh: Array = await Api.fetch_messages(str(conv.id), last_id)
	# لا نبني الواجهة والإصبع على الشاشة: ننتظر رفعه (حتى نصف ثانية) كي لا يتأخر ردّ الزر
	var waited := 0
	while UI.touching and waited < 30 and is_inside_tree():
		waited += 1
		await get_tree().process_frame
	polling = false
	rx_tick += 1
	if rx_tick % 4 == 0:
		_refresh_reactions()
		_refresh_polls()
	if rx_tick % 2 == 0:
		_refresh_peer()
	_sweep_expired()
	if not is_inside_tree():
		return
	if is_instance_valid(loader):
		loader.queue_free()
	if not ob_restored:
		ob_restored = true
		_restore_outbox()
	var now := Time.get_unix_time_from_system()
	if zeno_until > 0.0 and now > zeno_until:
		_set_zeno_waiting(false)
	if not fresh.is_empty():
		idle_since = now
	# سريع بعد الإرسال أو أثناء انتظار Zeno، عادي أثناء النشاط، بطيء عند الخمول
	timer.wait_time = (0.6 if now < fast_until else (1.0 if now - idle_since < 60.0 else 3.0)) * Api.poll_factor()
	if fresh.is_empty():
		return
	_save_cache(fresh)
	show_messages(fresh)
	_refresh_reactions()
	_refresh_polls()

func show_messages(fresh: Array, animate := true) -> void:
	var played := false
	var stick: bool = scroll.scroll_vertical >= scroll.get_v_scroll_bar().max_value - scroll.size.y - 80 or last_id == 0
	for m in fresh:
		last_id = maxi(last_id, int(m.id))
		if int(m.id) > 0 and (oldest_id == 0 or int(m.id) < oldest_id):
			oldest_id = int(m.id)
		if nodes.has(int(m.id)):
			continue  # أُضيفت فوراً عند الإرسال
		var prof = m.get("profiles", null)
		if prof != null and (str(prof.get("username", "")) == Api.ZENO_USERNAME or str(prof.get("username", "")) == "zune_ai"):
			_set_zeno_waiting(false)
		var node := _bubble(m)
		nodes[int(m.id)] = node
		msg_data[int(m.id)] = m
		msgs.add_child(node)
		if animate and last_id > 0 and int(m.id) > 0 and fresh.size() < 6:
			_pop_in(node)
		if initial_done and not played and str(m.get("sender_id", "")) != str(Api.me.get("id", "")) and str(m.get("kind", "")) != "system":
			played = true
			Sfx.recv()
	if last_id > marked_id and is_inside_tree():
		marked_id = last_id
		Api.mark_read(str(conv.id), last_id)
	if stick:
		await get_tree().process_frame
		await get_tree().process_frame
		if is_inside_tree():
			scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await get_tree().create_timer(0.4).timeout
	initial_done = true

func _setup_scroll() -> void:
	scroll.get_v_scroll_bar().value_changed.connect(func(v: float):
		if v < 260.0:
			_load_older())

func _load_older() -> void:
	if loading_old or no_more or oldest_id <= 0 or not initial_done:
		return
	loading_old = true
	var bar := scroll.get_v_scroll_bar()
	var old_max := bar.max_value
	var old_val := scroll.scroll_vertical
	var older: Array = await Api.fetch_older(str(conv.id), oldest_id)
	if not is_inside_tree():
		return
	if older.size() < 40:
		no_more = true
	var idx := 0
	for m in older:
		var mid := int(m.id)
		oldest_id = mini(oldest_id, mid)
		if nodes.has(mid):
			continue
		var node := _bubble(m)
		nodes[mid] = node
		msg_data[mid] = m
		msgs.add_child(node)
		msgs.move_child(node, idx)
		idx += 1
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		scroll.scroll_vertical = old_val + int(bar.max_value - old_max)
		inertia = 0.0
		_refresh_reactions()
	loading_old = false

func _refresh_reactions() -> void:
	var ids: Array = []
	for k in nodes.keys():
		if int(k) > 0:
			ids.append(int(k))
	ids.sort()
	if ids.size() > 40:
		ids = ids.slice(ids.size() - 40)
	var rx: Dictionary = await Api.reactions(ids)
	if not is_inside_tree():
		return
	var mine: String = Api.me.get("id", "")
	for mid in rx_boxes.keys():
		var box = rx_boxes[mid]
		if not is_instance_valid(box):
			continue
		for c in box.get_children():
			c.queue_free()
		var d: Dictionary = rx.get(int(mid), {})
		box.visible = not d.is_empty()
		for e in d.keys():
			var users: Array = d[e]
			var chip := Button.new()
			chip.text = "%s %d" % [e, users.size()]
			chip.focus_mode = Control.FOCUS_NONE
			chip.add_theme_font_size_override("font_size", 20)
			var on := mine in users
			chip.add_theme_stylebox_override("normal", UI.box(Color(UI.CYAN, 0.35) if on else Color(1, 1, 1, 0.12), 20))
			chip.add_theme_stylebox_override("pressed", UI.box(Color(UI.CYAN, 0.5), 20))
			chip.add_theme_stylebox_override("hover", UI.box(Color(1, 1, 1, 0.2), 20))
			var em: String = e
			var mm: int = int(mid)
			chip.pressed.connect(func():
				await Api.react(mm, em)
				_refresh_reactions())
			box.add_child(chip)

func _refresh_polls() -> void:
	var ids: Array = []
	for k in poll_boxes.keys():
		if int(k) > 0 and is_instance_valid(poll_boxes[k]):
			ids.append(int(k))
	if ids.is_empty():
		return
	var pr: Dictionary = await Api.poll_results(ids)
	if not is_inside_tree():
		return
	for mid in ids:
		var box: VBoxContainer = poll_boxes[mid]
		var d: Dictionary = pr.get(mid, {})
		if d.is_empty() or not is_instance_valid(box):
			continue
		for c in box.get_children():
			c.queue_free()
		var opts: Array = d.get("options", [])
		var counts: Array = d.get("counts", [])
		var total := 0
		for n in counts:
			total += int(n)
		var mine = d.get("mine", null)
		for i in opts.size():
			var n := int(counts[i]) if i < counts.size() else 0
			var pct := int(round(100.0 * n / maxf(total, 1)))
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size.y = 64
			b.clip_text = true
			b.text = "%s%s   %d%%  (%d)" % ["✔ " if mine != null and int(mine) == i else "", str(opts[i]), pct, n]
			b.add_theme_font_size_override("font_size", 22)
			var sel: bool = mine != null and int(mine) == i
			b.add_theme_stylebox_override("normal", UI.box(Color(UI.CYAN, 0.45) if sel else Color(1, 1, 1, 0.12), 16))
			b.add_theme_stylebox_override("pressed", UI.box(Color(UI.CYAN, 0.6), 16))
			b.add_theme_stylebox_override("hover", UI.box(Color(1, 1, 1, 0.2), 16))
			var vm: int = mid
			var vi: int = i
			b.pressed.connect(func():
				await Api.vote_poll(vm, vi)
				_refresh_polls())
			box.add_child(b)
		box.add_child(UI.label("%d صوت" % total, 18, UI.MUTED))

func _poll_dialog() -> void:
	var ov := ColorRect.new()
	ov.color = Color(0, 0, 0, 0.65)
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ov)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 640
	var st := UI.box(UI.PANEL, 28)
	st.set_content_margin_all(26)
	card.add_theme_stylebox_override("panel", st)
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	v.add_child(UI.label("استطلاع رأي جديد", 30, UI.TEXT))
	var q := UI.field("السؤال")
	v.add_child(q)
	var fields: Array = []
	for i in 4:
		var f := UI.field("الخيار %d%s" % [i + 1, "" if i >= 2 else " (مطلوب)"])
		v.add_child(f)
		fields.append(f)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var do_cancel := func(): ov.queue_free()
	var cancel := UI.button("إلغاء", do_cancel, "soft")
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cancel)
	var do_send := func():
		var opts: Array = []
		for f in fields:
			if str(f.text).strip_edges() != "":
				opts.append(str(f.text).strip_edges())
		if q.text.strip_edges() == "" or opts.size() < 2:
			UI.toast("اكتب السؤال وخيارين على الأقل")
			return
		var id: int = await Api.create_poll(str(conv.id), q.text.strip_edges(), opts)
		if id > 0:
			ov.queue_free()
			fast_until = Time.get_unix_time_from_system() + 10.0
			_poll()
		else:
			UI.toast("تعذر إنشاء الاستطلاع")
	var ok := UI.button("إرسال", do_send, "gold")
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ok)

## نافذة نص بسيطة: عنوان + حقل + إرسال. cb(text)
func _text_dialog(title: String, hint: String, max_len: int, cb: Callable) -> void:
	var ov := ColorRect.new()
	ov.color = Color(0, 0, 0, 0.65)
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.z_index = 160
	add_child(ov)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 640
	var st := UI.box(UI.PANEL, 28)
	st.set_content_margin_all(26)
	card.add_theme_stylebox_override("panel", st)
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	v.add_child(UI.label(title, 30, UI.TEXT))
	var f := UI.field(hint)
	f.max_length = max_len
	v.add_child(f)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var cancel := UI.button("إلغاء", func(): ov.queue_free(), "soft")
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cancel)
	var go := func():
		var t := f.text.strip_edges()
		if t == "":
			return
		ov.queue_free()
		cb.call(t)
	var ok := UI.button("إرسال", go, "gold")
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ok)
	f.text_submitted.connect(func(_t): go.call())
	f.grab_focus()

func _post_question(t: String) -> void:
	var id: int = await Api.create_question(str(conv.id), t)
	if id > 0:
		fast_until = Time.get_unix_time_from_system() + 10.0
		_poll()
	else:
		UI.toast("تعذر نشر السؤال")

func _post_answer(mid: int, t: String) -> void:
	if await Api.answer_question(mid, t):
		UI.toast("✅ تم إرسال إجابتك")
	else:
		UI.toast("تعذر إرسال الإجابة")

func _show_answers(mid: int) -> void:
	var rows: Array = await Api.question_answers(mid)
	if rows.is_empty():
		UI.toast("لا إجابات بعد")
		return
	var items: Array = []
	for r in rows.slice(0, 30):
		var nm := "أنت" if bool(r.get("is_me", false)) else str(r.get("display_name", "مستخدم"))
		items.append({"text": "%s: %s" % [nm, str(r.get("body", ""))], "icon": "message-circle", "cb": func(): pass})
	UI.sheet("الإجابات (%d)" % rows.size(), items)

func _ai_busy_msg(r: Dictionary) -> String:
	match str(r.get("error", "")):
		"limit": return "وصلت للحد المسموح هذه الساعة ⏳"
		"busy": return "الذكاء الاصطناعي مزدحم، جرّب بعد قليل 🙏"
	return "تعذّر التنفيذ الآن، تحقق من الاتصال"

func _ai_summarize() -> void:
	UI.toast("✨ جارٍ التلخيص…")
	var r: Dictionary = await Api.ai_assist({"action": "summarize", "conv": str(conv.id)})
	if not bool(r.get("ok", false)):
		UI.toast(_ai_busy_msg(r))
		return
	var txt := str(r.get("text", ""))
	UI.sheet("ملخص المحادثة", [
		{"text": txt, "icon": "sparkles", "cb": func(): pass},
		{"text": "نسخ الملخص", "icon": "copy", "cb": func(): DisplayServer.clipboard_set(txt)}])

func _ai_replies() -> void:
	UI.toast("💡 جارٍ اقتراح الردود…")
	var r: Dictionary = await Api.ai_assist({"action": "replies", "conv": str(conv.id)})
	var reps: Array = r.get("replies", []) if bool(r.get("ok", false)) else []
	if reps.is_empty():
		UI.toast(_ai_busy_msg(r))
		return
	for c in bot_chips.get_children():
		c.queue_free()
	for t in reps:
		var rt: String = str(t)
		var b := UI.button(rt, func():
			input.text = rt
			input.caret_column = rt.length()
			bot_chips_scroll.visible = false
			input.grab_focus(), "soft")
		b.custom_minimum_size.y = 58
		b.add_theme_font_size_override("font_size", 21)
		bot_chips.add_child(b)
	bot_chips_scroll.visible = true
	Fx.stagger(bot_chips, 0.05, 6)

func _ai_rewrite_menu() -> void:
	var src := input.text.strip_edges()
	if src == "":
		UI.toast("اكتب نصاً في خانة الرسالة أولاً")
		return
	var mk := func(label: String, style: String) -> Dictionary:
		return {"text": label, "icon": "sparkles", "cb": func(): _ai_rewrite(src, style)}
	UI.sheet("حسّن صياغة نصك", [mk.call("أوضح وأصح لغوياً", "clear"), mk.call("رسمي", "formal"),
		mk.call("ودود", "friendly"), mk.call("أقصر", "short"), mk.call("ترجمة للإنجليزية", "en")])

func _ai_rewrite(src: String, style: String) -> void:
	UI.toast("✍️ جارٍ التحسين…")
	var r: Dictionary = await Api.ai_assist({"action": "rewrite", "text": src, "style": style})
	if bool(r.get("ok", false)) and str(r.get("text", "")) != "":
		input.text = str(r.text)
		input.caret_column = input.text.length()
		input.grab_focus()
	else:
		UI.toast(_ai_busy_msg(r))

func _react_picker(mid: int) -> void:
	var layer := Control.new()
	layer.z_index = 160
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			layer.queue_free())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 44, UI.LINE, 1))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	panel.add_child(row)
	for e in ["👍", "❤️", "😂", "😮", "😢", "🙏", "🔥", "👏"]:
		var b := Button.new()
		b.text = e
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 46)
		b.custom_minimum_size = Vector2(76, 84)
		var em: String = e
		b.pressed.connect(func():
			layer.queue_free()
			await Api.react(mid, em)
			_refresh_reactions())
		row.add_child(b)
	layer.add_child(panel)
	panel.scale = Vector2(0.6, 0.6)
	panel.pivot_offset = Vector2(300, 45)
	create_tween().tween_property(panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	get_tree().root.add_child(layer)

var pin_bar: Button

func _render_pin() -> void:
	if pin_bar == null:
		return
	var pid := int(conv.get("pinned_id", 0))
	pin_bar.visible = pid > 0
	if pid > 0:
		var md: Dictionary = msg_data.get(pid, {})
		var k := str(md.get("kind", "text"))
		pin_bar.text = "  📌  " + (str(md.get("body", "")) if k in ["text", "file"] else ("صورة" if k == "image" else "رسالة مثبتة"))
		pin_bar.pressed.connect(func():
			if nodes.has(pid) and is_instance_valid(nodes[pid]):
				scroll.ensure_control_visible(nodes[pid]), CONNECT_ONE_SHOT)

func _pop_in(node: Control) -> void:
	Fx.pop(node)

func _init_zune_voice(vb: Button) -> void:
	var v = await Api.rpc_data("get_zune_voice")
	if is_instance_valid(vb) and v == true:
		vb.set_meta("on", true)
		vb.icon = UI.icon("mic")

func _exit_tree() -> void:
	if is_instance_valid(input):
		Drafts.set_draft(str(conv.id), input.text)
	if Api.open_conv == str(conv.id):
		Api.open_conv = ""

## رسائل كُتبت بلا إنترنت وبقيت محفوظة على الجهاز: نعرضها بشكل باهت ونعيد إرسالها
func _restore_outbox() -> void:
	for e in Api.ob_for(str(conv.id)):
		var temp := {"id": -1, "body": str(e.text), "kind": "text", "sender_id": Api.me.get("id", ""), "profiles": null,
			"reply_to": int(e.get("reply", 0)) if int(e.get("reply", 0)) > 0 else null, "created_at": Time.get_datetime_string_from_system(true) + "Z"}
		var node := _bubble(temp)
		node.modulate = Color(1, 1, 1, 0.45)
		msgs.add_child(node)
		outbox.append({"text": str(e.text), "node": node, "uid": int(e.uid)})
	if not outbox.is_empty():
		_scroll_bottom()

func _flush_outbox() -> void:
	var pending := outbox.duplicate()
	outbox.clear()
	for o in pending:
		if not is_instance_valid(o.node):
			continue
		var id: int = await Api.send_message(str(conv.id), o.text)
		if id > 0:
			Api.ob_done(int(o.get("uid", -1)))
			o.node.modulate = Color.WHITE
			nodes[id] = o.node
			if _triggers_zeno(o.text):
				_set_zeno_waiting(true, o.text)
				if not _is_zune():
					Api.ask_zeno(id)
		else:
			outbox.append(o)
			break

func _imagine_dialog() -> void:
	var r = await AccountFlow.ask(self, "توليد صورة ✨", "صف الصورة التي تريدها", [["مثال: قطة فضائية على القمر", false]], "ارسم")
	if r == null or str(r[0]).strip_edges() == "":
		return
	input.text = "/imagine " + str(r[0]).strip_edges()
	_send()

func _set_shimmer(on: bool) -> void:
	if on and not is_instance_valid(shimmer_node):
		shimmer_node = Fx.Shimmer.new()
		var row := HBoxContainer.new()
		row.add_child(shimmer_node)
		shimmer_node.set_meta("row", row)
		msgs.add_child(row)
		Fx.pop(row)
		_scroll_bottom()
	elif not on and is_instance_valid(shimmer_node):
		var row: Node = shimmer_node.get_meta("row")
		if is_instance_valid(row):
			row.queue_free()
		shimmer_node = null

var wait_base := "Zeno AI يكتب"
var _draw_re := RegEx.create_from_string("^\\s*(/imagine|ارسم|draw|imagine)|(ولّ?د|اعمل|سوّ?ي|صمّ?م|انشئ|أنشئ|اصنع|هات|اعطني|generate|create|make)\\S*\\s+(لي\\s+)?(صورة|صوره|لوحة|رسمة|رسمه|image|picture|photo)")

func _is_zune() -> bool:
	return str(conv.get("username", "")) == "zune_ai"

func _wait_text_for(text: String) -> String:
	var t := text.strip_edges()
	if _draw_re.search(t) != null:
		return "🎨 Zeno AI يرسم صورتك"
	if t.begins_with("/sticker"):
		return "Zeno AI يصنع الملصق"
	return "Zeno AI يكتب"

func _set_zeno_waiting(on: bool, text := "") -> void:
	if on and text != "":
		wait_base = _wait_text_for(text)
		zeno_img = RegEx.create_from_string("^\\s*/?(imagine|ارسم|صورة|sticker|ملصق)\\s").search(text) != null or _draw_re.search(text) != null
	_set_shimmer(on and zeno_img)
	zeno_until = Time.get_unix_time_from_system() + 150.0 if on else 0.0
	if on:
		fast_until = maxf(fast_until, zeno_until)
	if zeno_label != null:
		zeno_label.visible = on

# ---------------------------------------------------------------- الإرسال

func _triggers_zeno(text: String) -> bool:
	if (str(conv.get("username", "")) == Api.ZENO_USERNAME or _is_zune()) and str(conv.get("kind", "direct")) == "direct":
		return true
	return trigger_re.search(text) != null

func _send() -> void:
	var text := input.text.strip_edges()
	if text == "":
		return
	if Api.restricted_left() > 0:
		UI.toast("حسابك مقيّد مؤقتاً — يعود الإرسال بعد %d دقيقة" % ceili(Api.restricted_left() / 60.0))
		return
	Sfx.send()
	if edit_id > 0:
		var eid := edit_id
		_clear_ctx()
		input.text = ""
		Drafts.set_draft(str(conv.id), "")
		if await Api.edit_message(eid, text) and msg_data.has(eid):
			msg_data[eid]["body"] = text
			msg_data[eid]["edited_at"] = Time.get_datetime_string_from_system(true) + "Z"
			_rebuild(eid)
		else:
			UI.toast("تعذر تعديل الرسالة")
		return
	var rid := reply_id
	_clear_ctx()
	input.text = ""
	Drafts.set_draft(str(conv.id), "")
	UI.send_anim(send_btn)
	fast_until = Time.get_unix_time_from_system() + 20.0
	# تظهر الرسالة فوراً ثم تُثبَّت عند رد الخادم
	var temp := {"id": -1, "body": text, "kind": "text", "sender_id": Api.me.get("id", ""), "profiles": null,
		"reply_to": rid if rid > 0 else null, "created_at": Time.get_datetime_string_from_system(true) + "Z"}
	var node := _bubble(temp)
	node.modulate = Color(1, 1, 1, 0.65)
	msgs.add_child(node)
	_scroll_bottom()
	var id: int = await Api.send_message(str(conv.id), text, "text", "", rid)
	if not is_instance_valid(node):
		return
	if id > 0:
		node.modulate = Color.WHITE
		if nodes.has(id):
			node.queue_free()  # سبقنا الاستطلاع وأضافها
		else:
			nodes[id] = node
			temp["id"] = id
			msg_data[id] = temp
			_rebuild(id)
		if _triggers_zeno(text):
			_set_zeno_waiting(true, text)
			if not _is_zune():
				Api.ask_zeno(id)
		elif str(conv.get("username", "")) == "botfather":
			Api.ask_botfather(id)
		elif _hosted_cmd(text):
			_run_hosted(id)
		_poll()
	else:
		node.modulate = Color(1, 1, 1, 0.45)
		outbox.append({"text": text, "node": node, "uid": Api.ob_add(str(conv.id), text, rid)})
		UI.toast("لا يوجد اتصال، أو أنت محظور من هذا المستخدم. ستُعاد المحاولة تلقائياً")

## يرفع الشاشة فوق لوحة المفاتيح بدل أن تغطي خانة الكتابة
func _process(d: float) -> void:
	if col_root == null:
		return
	if zeno_label != null and zeno_label.visible:
		var tt := Time.get_ticks_msec() / 1000.0
		zeno_label.text = "  " + wait_base + ".".repeat(1 + int(tt * 2.5) % 3)
		zeno_label.modulate.a = 0.65 + 0.35 * sin(tt * 4.0)
	var kb := DisplayServer.virtual_keyboard_get_height()
	var win := DisplayServer.window_get_size()
	var target := float(kb) * size.y / float(win.y) if kb > 0 and win.y > 0 else 0.0
	# بعض الأجهزة لا تُبلغ عن ارتفاع الكيبورد: إن كانت خانة الكتابة نشطة ولم تتغير نافذة التطبيق نرفع بمقدار تقديري
	if base_win_h == 0:
		base_win_h = win.y
	if kb > 0:
		kb_works = true
	if not kb_works and input != null and input.has_focus() and win.y >= base_win_h - 20:
		focus_t += d
		if focus_t > 0.45:
			target = size.y * 0.36
	else:
		focus_t = 0.0
	if absf(target - kb_lift) < 1.0:
		return
	kb_lift = lerpf(kb_lift, target, 0.45)
	if absf(target - kb_lift) < 2.0:
		kb_lift = target
	col_root.offset_bottom = -kb_lift
	if target > 0.0:
		_scroll_bottom()

func _ai_menu() -> void:
	UI.sheet("مساعد Zeno", [
		{"text": "لخّص لي المحادثة (ما فاتني)", "icon": "sparkles", "cb": func(): _ai_run("summarize")},
		{"text": "اقترح ردودًا سريعة", "icon": "zap", "cb": func(): _ai_run("replies")}])

func _ai_run(action: String) -> void:
	UI.toast("Zeno يفكّر…")
	var t: String = await Api.zeno_tool(action, str(conv.id))
	if t == "":
		UI.toast("تعذّر تنفيذ الطلب الآن")
		return
	if action == "summarize":
		UI.sheet("ملخص المحادثة", [{"text": t, "icon": "sparkles", "cb": func(): DisplayServer.clipboard_set(t)}])
		return
	var items := []
	for line in t.split("\n", false):
		var l := line.strip_edges().lstrip("-•*0123456789.) ").strip_edges()
		if l != "" and items.size() < 3:
			items.append({"text": l, "icon": "send", "cb": func():
				if is_instance_valid(input):
					input.text = l
					input.grab_focus()
					input.caret_column = l.length()})
	if items.is_empty():
		UI.toast("لا توجد اقتراحات")
		return
	UI.sheet("اقتراحات الرد", items)

func _translate(txt: String) -> void:
	UI.toast("جارٍ الترجمة…")
	var arabic := RegEx.create_from_string("[\\x{0600}-\\x{06FF}]").search(txt) != null
	var t: String = await Api.zeno_tool("translate", "", txt, "en" if arabic else "ar")
	if t == "":
		UI.toast("تعذّرت الترجمة")
		return
	UI.sheet("الترجمة", [{"text": t, "icon": "globe", "cb": func(): DisplayServer.clipboard_set(t)}])

## يخفي الرسائل التي انتهت مدتها (الخادم يحذفها فعلياً خلال دقيقة)
func _sweep_expired() -> void:
	var now := Time.get_unix_time_from_system()
	for mid in msg_data.keys():
		var e = msg_data[mid].get("expires_at", null)
		if e != null and Time.get_unix_time_from_datetime_string(str(e).substr(0, 19)) < now and nodes.has(mid) and is_instance_valid(nodes[mid]):
			nodes[mid].queue_free()
			nodes.erase(mid)
			msg_data.erase(mid)

func _clear_ctx() -> void:
	reply_id = 0
	edit_id = 0
	if is_instance_valid(ctx_bar):
		ctx_bar.visible = false

func _preview(m: Dictionary) -> String:
	match str(m.get("kind", "text")):
		"image": return "📷 صورة"
		"sticker": return "🙂 ملصق"
		"audio": return "🎤 رسالة صوتية"
		"file": return "📎 " + str(m.get("body", ""))
		"poll": return "📊 " + str(m.get("body", ""))
		"question": return "❓ " + str(m.get("body", ""))
		"system": return Markup.system_text(m)
		"capsule": return "⏳ كبسولة زمنية"
	return str(m.get("body", "")).replace("\n", " ")

func _set_ctx(text: String) -> void:
	if is_instance_valid(ctx_bar) and is_instance_valid(ctx_label):
		ctx_label.text = text
		ctx_bar.visible = true
		if is_instance_valid(input):
			input.grab_focus()

func _rebuild(mid: int) -> void:
	if not nodes.has(mid) or not is_instance_valid(nodes[mid]) or not msg_data.has(mid):
		return
	var old: Control = nodes[mid]
	var n := _bubble(msg_data[mid])
	msgs.add_child(n)
	msgs.move_child(n, old.get_index())
	old.queue_free()
	nodes[mid] = n

func _update_ticks() -> void:
	for mid in ticks.keys():
		var lb = ticks[mid]
		if not is_instance_valid(lb):
			ticks.erase(mid)
			continue
		var base: String = lb.get_meta("base", "")
		lb.text = base + ("  ✓✓" if int(mid) <= peer_read else "  ✓")

func _refresh_peer() -> void:
	var st: Dictionary = await Api.chat_status(str(conv.id))
	if not is_inside_tree() or st.is_empty():
		return
	typing_names = st.get("typing", [])
	peer_seen = str(st.get("last_seen", "")) if st.get("last_seen") != null else ""
	var v := int(st.get("peer_read", 0))
	if v != peer_read:
		peer_read = v
		_update_ticks()
	_update_subtitle()

func _update_subtitle() -> void:
	if not is_instance_valid(sub_label):
		return
	var kind := str(conv.get("kind", "direct"))
	if not typing_names.is_empty() and kind != "channel":
		sub_label.text = "يكتب الآن…" if kind == "direct" else "%s يكتب…" % str(typing_names[0])
		sub_label.add_theme_color_override("font_color", UI.CYAN)
		return
	sub_label.remove_theme_color_override("font_color")
	var t := _subtitle()
	if kind == "direct" and not bool(conv.get("is_bot", false)) and peer_seen != "":
		var ago := Time.get_unix_time_from_system() - Time.get_unix_time_from_datetime_string(peer_seen.substr(0, 19))
		t = "متصل الآن" if ago < 75.0 else "آخر ظهور " + UI.local_hm(peer_seen)
	sub_label.text = t

func _on_typing(_t: String) -> void:
	Drafts.set_draft(str(conv.id), input.text)
	var now := Time.get_unix_time_from_system()
	if now - last_typing_sent > 3.0 and input.text != "":
		last_typing_sent = now
		Api.set_typing(str(conv.id))

func _toggle_search() -> void:
	search_edit.visible = not search_edit.visible
	if search_edit.visible:
		search_edit.grab_focus()
	else:
		search_edit.text = ""
		_on_search("")

func _on_search(q: String) -> void:
	var needle := q.strip_edges().to_lower()
	for mid in nodes.keys():
		var n = nodes[mid]
		if not is_instance_valid(n):
			continue
		var d = msg_data.get(mid, null)
		n.visible = needle == "" or (d != null and str(d.get("body", "")).to_lower().contains(needle))

func _forward(m: Dictionary) -> void:
	var all: Array = await Api.my_conversations()
	var items := []
	for c in all.slice(0, 10):
		var cc: Dictionary = c
		if str(cc.get("kind", "")) == "channel" and str(cc.get("my_role", "member")) == "member":
			continue
		items.append({"text": str(cc.get("title", "")), "icon": "send", "cb": func():
			var id: int = await Api.send_message(str(cc.id), str(m.get("body", "")), str(m.get("kind", "text")))
			UI.toast("تمت إعادة التوجيه" if id > 0 else "تعذر الإرسال")})
	if items.is_empty():
		UI.toast("لا توجد محادثات")
		return
	UI.sheet("إعادة توجيه إلى", items)

func _scroll_bottom() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)

func _send_sticker(name: String) -> void:
	if sending:
		return
	sending = true
	sticker_panel.visible = false
	UI.send_anim(send_btn)
	fast_until = Time.get_unix_time_from_system() + 20.0
	var id: int = await Api.send_message(str(conv.id), Stickers.PREFIX + name, "sticker")
	sending = false
	if not is_inside_tree():
		return
	if id > 0:
		_poll()
	else:
		UI.toast("تعذر إرسال الملصق")

func _toggle_rec() -> void:
	if rec != null and (rec.recording or rec_timer.time_left > 0.0):
		var r: Dictionary = rec.stop() if rec.recording else rec.auto_result
		rec_timer.stop()
		input.placeholder_text = "اكتب رسالة"
		for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			rec_btn.add_theme_color_override(k, UI.MUTED)
		if r.is_empty():
			UI.toast("التسجيل قصير جداً")
			return
		_send_audio(r.wav, int(r.seconds))
		return
	if rec == null:
		rec = VoiceRec.new()
		add_child(rec)
		rec_timer = Timer.new()
		rec_timer.wait_time = 0.3
		rec_timer.timeout.connect(func():
			if rec.recording:
				var s := int(rec.elapsed)
				input.placeholder_text = "● %d:%02d  اضغط الميكروفون للإرسال" % [s / 60, s % 60]
			else:
				_toggle_rec())
		add_child(rec_timer)
	if not await rec.start():
		UI.toast("يلزم السماح بالميكروفون")
		return
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		rec_btn.add_theme_color_override(k, UI.DANGER)
	rec_timer.start()

func _send_audio(wav: PackedByteArray, secs: int) -> void:
	if sending:
		return
	sending = true
	UI.toast("جارٍ إرسال الرسالة الصوتية…")
	var up: String = await Api.upload_file(str(conv.id), wav, "wav")
	var id := 0
	if up != "" and not up.begins_with("!"):
		id = await Api.send_message(str(conv.id), str(secs), "audio", up)
	sending = false
	if not is_inside_tree():
		return
	if id > 0:
		_poll()
	else:
		UI.toast("تعذر إرسال الرسالة الصوتية")

func _play_audio(path: String, btn: Button) -> void:
	if audio_player == null:
		audio_player = AudioStreamPlayer.new()
		add_child(audio_player)
	if playing_path == path and audio_player.playing:
		audio_player.stop()
		playing_path = ""
		btn.icon = UI.icon("play")
		return
	var stream: AudioStream = audio_cache.get(path)
	if stream == null:
		btn.disabled = true
		var u: String = await Api.file_url(path)
		var bytes: PackedByteArray = await Api.download(u) if u != "" else PackedByteArray()
		btn.disabled = false
		if bytes.size() > 3 and (bytes.slice(0, 3).get_string_from_ascii() == "ID3" or (bytes[0] == 0xFF and (bytes[1] & 0xE0) == 0xE0)):
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			stream = mp3
		else:
			stream = VoiceRec.to_stream(bytes)
		if stream == null:
			UI.toast("تعذر تشغيل الرسالة")
			return
		audio_cache[path] = stream
	audio_player.stream = stream
	audio_player.play()
	playing_path = path
	btn.icon = UI.icon("square")
	await audio_player.finished
	if is_instance_valid(btn):
		btn.icon = UI.icon("play")

func _open_camera() -> void:
	var cam := CameraCapture.new()
	cam.captured.connect(func(img: Image):
		var res := Photo.prepare_media(img.save_jpg_to_buffer(0.9))
		if res.is_empty():
			UI.toast("تعذر تجهيز الصورة")
		else:
			_on_photo(res.jpg, res.image))
	get_tree().root.add_child(cam)

func _pick_file() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		UI.toast("اختيار الملفات غير مدعوم على هذا الجهاز")
		return
	var err := DisplayServer.file_dialog_show("اختر ملفاً", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		PackedStringArray(["*.pdf,*.zip,*.txt,*.doc,*.docx,*.xls,*.xlsx,*.pptx,*.mp3,*.m4a,*.ogg,*.mp4;ملفات"]),
		func(ok: bool, paths: PackedStringArray, _f: int):
			if ok and not paths.is_empty():
				_send_file.call_deferred(paths[0]))
	if err != OK:
		UI.toast("تعذر فتح الملفات")

func _send_file(path: String) -> void:
	if sending:
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		UI.toast("تعذر قراءة الملف")
		return
	sending = true
	UI.toast("جارٍ رفع الملف…")
	var up: String = await Api.upload_file(str(conv.id), bytes, path.get_extension())
	var id := 0
	if up != "" and not up.begins_with("!"):
		id = await Api.send_message(str(conv.id), path.get_file().substr(0, 150), "file", up)
	sending = false
	if not is_inside_tree():
		return
	if id > 0:
		_poll()
	else:
		UI.toast(up.substr(1) if up.begins_with("!") else "تعذر إرسال الملف")

func _open_file(path: String, fname := "") -> void:
	var name := fname if fname != "" else path.get_file()
	var local: String = Api.find_download(name)
	if local == "":
		UI.toast("جارٍ التنزيل…")
		var u: String = await Api.file_url(path)
		var bytes: PackedByteArray = await Api.download(u) if u != "" else PackedByteArray()
		if bytes.is_empty():
			UI.toast("تعذر التنزيل")
			return
		local = Api.save_download(name, bytes)
		if local == "":
			UI.toast("تعذر حفظ الملف")
			return
		UI.toast("تم التنزيل في مجلد ZenoChat")
		if not is_inside_tree():
			return
	Api.open_viewer(self, local, name)

func _on_photo(jpg: PackedByteArray, _preview: Image) -> void:
	if sending:
		return
	sending = true
	UI.toast("جارٍ إرسال الصورة…")
	var path: String = await Api.upload_media(str(conv.id), jpg)
	var id := 0
	if path != "":
		id = await Api.send_message(str(conv.id), "", "image", path)
	sending = false
	if not is_inside_tree():
		return
	if id > 0:
		_poll()
	else:
		UI.toast("تعذر إرسال الصورة")

# ---------------------------------------------------------------- الفقاعات

func _bubble(m: Dictionary) -> Control:
	var mine: bool = m.sender_id == Api.me.get("id", "")
	var grouped: bool = str(conv.get("kind", "direct")) != "direct"
	var prof = m.get("profiles", null)
	var kind := str(m.get("kind", "text"))
	if kind == "system":
		return _system_row(m)
	if kind == "capsule":
		return _capsule_row(m, mine)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var content: Control
	if kind == "sticker":
		content = _sticker_content(m, mine, grouped, prof)
	else:
		content = _bubble_content(m, mine, grouped, prof, kind)
	_attach_hold(content, m, mine)
	if typeof(m.get("buttons")) == TYPE_ARRAY and not m.buttons.is_empty():
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override("separation", 8)
		wrap.add_child(content)
		wrap.add_child(_buttons_view(m))
		content = wrap
	# رسالة BotFather فيها مفتاح بوت: زر لإنشاء ملف بوت جاهز بالشرح
	var bt: Dictionary = BotTemplate.parse(str(m.get("body", ""))) if (not mine and prof != null and str(prof.get("username", "")) == "botfather") else {}
	if not bt.is_empty():
		var w2 := VBoxContainer.new()
		w2.add_theme_constant_override("separation", 8)
		w2.add_child(content)
		w2.add_child(UI.button("📄 إنشاء ملف البوت (جاهز + شرح)", func(): _send_bot_file(bt), "soft"))
		content = w2

	# LTR: رسائلي على اليمين وغيري على اليسار
	if mine:
		row.add_child(spacer)
		row.add_child(content)
	else:
		if grouped and prof != null:
			var av := UI.avatar(prof, 56)
			av.size_flags_vertical = Control.SIZE_SHRINK_END
			row.add_child(av)
		row.add_child(content)
		row.add_child(spacer)
	return row

## هل المحادثة مع بوت عادي (قد يكون مستضافاً بقالب)، أو أمر قالب داخل مجموعة؟
func _hosted_cmd(text: String) -> bool:
	var un := str(conv.get("username", ""))
	if str(conv.get("kind", "direct")) == "direct":
		return bool(conv.get("is_bot", false)) and un not in ["botfather", "zune_ai", Api.ZENO_USERNAME]
	return RegEx.create_from_string("^\\s*/(xo|decor|marid|زخرفة|مارد)(\\s|@|$)").search(text) != null

func _run_hosted(id: int) -> void:
	await Api.ask_runner(id)
	await get_tree().create_timer(0.4).timeout
	if is_inside_tree():
		_poll()

func _refresh_msg(id: int) -> void:
	var m: Dictionary = await Api.message_by_id(id)
	if m.is_empty() or not is_inside_tree():
		return
	msg_data[id] = m
	_rebuild(id)

func _press(mid: int, data: String) -> void:
	var un := str(conv.get("username", ""))
	var hosted := bool(conv.get("is_bot", false)) and un not in ["botfather", "zune_ai", Api.ZENO_USERNAME]
	if not hosted:
		UI.toast("تم")
	var upd: int = await Api.press_button(mid, data, un == "botfather", hosted)
	if upd > 0:
		_refresh_msg(upd)

func _buttons_view(m: Dictionary) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	for row in m.buttons:
		if typeof(row) != TYPE_ARRAY:
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		for b in row:
			var btn := UI.button(str(b.get("text", "")), _press.bind(int(m.id), str(b.get("data", ""))))
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.custom_minimum_size.y = 72
			h.add_child(btn)
		col.add_child(h)
	return col

var capsule_cache := {}

func _capsule_dialog() -> void:
	var opts := [["بعد ساعة", 3600], ["غداً", 86400], ["بعد أسبوع", 604800], ["بعد شهر", 2592000], ["بعد 6 أشهر", 15552000], ["بعد سنة", 31536000]]
	var items := []
	for o in opts:
		var secs: int = o[1]
		var lbl: String = o[0]
		items.append({"text": lbl, "icon": "lock", "cb": func(): _capsule_write(secs, lbl)})
	UI.sheet("متى تُفتح الكبسولة؟", items)

func _capsule_write(secs: int, lbl: String) -> void:
	var r = await AccountFlow.ask(self, "كبسولة زمنية ⏳", "اكتب رسالتك، ستبقى مختومة " + lbl + " ولن يراها أحد قبل ذلك", [["رسالة للمستقبل…", false]], "اختم الكبسولة")
	if r == null or str(r[0]).strip_edges() == "":
		return
	var mid := await Api.send_capsule(str(conv.id), str(r[0]).strip_edges(), int(Time.get_unix_time_from_system()) + secs)
	if mid <= 0:
		UI.toast("تعذر إرسال الكبسولة")
		return
	capsule_cache[mid] = str(r[0]).strip_edges()
	UI.toast("🔒 خُتمت الكبسولة")
	_poll()

static func _left_text(secs: int) -> String:
	if secs <= 0:
		return "حان وقت الفتح!"
	var d := secs / 86400
	var h := (secs % 86400) / 3600
	var mi := (secs % 3600) / 60
	if d > 0:
		return "تُفتح بعد %d يوم و %d ساعة" % [d, h]
	if h > 0:
		return "تُفتح بعد %d ساعة و %d دقيقة" % [h, mi]
	return "تُفتح بعد %d دقيقة" % maxi(mi, 1)

func _capsule_row(m: Dictionary, mine: bool) -> Control:
	var mid := int(m.get("id", 0))
	var unlock := int(str(m.get("body", "0")))
	var row := HBoxContainer.new()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pc := PanelContainer.new()
	var st := UI.box(UI.CARD2, 24, UI.GOLD, 2)
	st.set_content_margin_all(18)
	pc.add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size.x = 400
	pc.add_child(v)
	var head := UI.label("⏳ كبسولة زمنية", 24, UI.GOLD)
	head.add_theme_font_override("font", UI.font_black)
	v.add_child(head)
	if capsule_cache.has(mid):
		var body := UI.label(str(capsule_cache[mid]), 26, UI.TEXT)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size.x = 380
		v.add_child(body)
	else:
		var left: int = unlock - int(Time.get_unix_time_from_system())
		var info := UI.label("🔒 " + _left_text(left), 22, UI.MUTED)
		v.add_child(info)
		if left <= 0 or mine:
			var b := UI.button("افتح الكبسولة" if left <= 0 else "اقرأ كبسولتك", func():
				var t = await Api.open_capsule(mid)
				if t == null:
					UI.toast("لم يحن وقتها بعد")
					return
				capsule_cache[mid] = str(t)
				Fx.burst(self, get_viewport_rect().size * 0.5)
				_rebuild(mid), "gold", "lock")
			b.custom_minimum_size.y = 64
			v.add_child(b)
		else:
			var tm := Timer.new()
			tm.wait_time = 20.0
			tm.autostart = true
			tm.timeout.connect(func():
				var l2: int = unlock - int(Time.get_unix_time_from_system())
				if l2 <= 0:
					_rebuild(mid)
				else:
					info.text = "🔒 " + _left_text(l2))
			pc.add_child(tm)
	if mine:
		row.add_child(spacer)
		row.add_child(pc)
	else:
		row.add_child(pc)
		row.add_child(spacer)
	return row

func _system_row(m: Dictionary) -> Control:
	var row := CenterContainer.new()
	var pc := PanelContainer.new()
	var st := UI.box(Color(0, 0, 0, 0.28), 18)
	st.set_content_margin_all(10)
	pc.add_theme_stylebox_override("panel", st)
	var l := UI.label(Markup.system_text(m), 20, UI.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 420
	pc.add_child(l)
	row.add_child(pc)
	return row

func _bubble_content(m: Dictionary, mine: bool, grouped: bool, prof, kind: String) -> Control:
	var bubble := PanelContainer.new()
	bubble.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var st := UI.box(UI.GOLD if mine else UI.CARD2, 24)
	st.set_content_margin_all(15)
	if mine:
		st.corner_radius_bottom_right = 6
	else:
		st.corner_radius_bottom_left = 6
	bubble.add_theme_stylebox_override("panel", st)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 4)
	bubble.add_child(inner)
	if not mine and grouped and prof != null:
		inner.add_child(UI.name_row(str(prof.display_name), 21, bool(prof.get("verified", false)),
			str(prof.get("role", "")) == "developer", UI.tone(str(prof.get("username", prof.display_name))).lightened(0.35)))
	if m.get("reply_to") != null and int(m.get("reply_to")) > 0:
		var q := PanelContainer.new()
		var qs := UI.box(Color(0, 0, 0, 0.18), 10)
		qs.border_width_left = 5
		qs.border_color = UI.CYAN
		qs.set_content_margin_all(8)
		q.add_theme_stylebox_override("panel", qs)
		var qt := "↩ رسالة"
		var src = msg_data.get(int(m.get("reply_to")), null)
		if src != null:
			qt = _preview(src)
		var ql := UI.label(qt.substr(0, 80), 20, Color(UI.INK, 0.8) if mine else UI.MUTED)
		ql.clip_text = true
		ql.autowrap_mode = TextServer.AUTOWRAP_OFF
		ql.custom_minimum_size.x = 260
		q.add_child(ql)
		inner.add_child(q)
	if kind == "image":
		inner.add_child(_image_view(str(m.get("media_path", "")), 440))
	var body_text := str(m.get("body", ""))
	if kind == "audio":
		var ab := Button.new()
		ab.flat = true
		ab.custom_minimum_size = Vector2(330, 84)
		ab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ab.icon = UI.icon("play")
		ab.expand_icon = false
		ab.add_theme_constant_override("icon_max_width", 44)
		ab.add_theme_constant_override("h_separation", 16)
		var secs := int(str(m.get("body", "0")))
		ab.text = "رسالة صوتية  %d:%02d" % [secs / 60, secs % 60]
		ab.add_theme_font_size_override("font_size", 24)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			ab.add_theme_color_override(k, UI.INK if mine else UI.TEXT)
		var ap := str(m.get("media_path", ""))
		ab.pressed.connect(func(): _play_audio(ap, ab))
		inner.add_child(ab)
		body_text = ""
	if kind == "file":
		var fb := Button.new()
		fb.flat = true
		fb.custom_minimum_size = Vector2(420, 84)
		fb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		fb.icon = UI.icon("file-text")
		fb.expand_icon = false
		fb.add_theme_constant_override("icon_max_width", 44)
		fb.add_theme_constant_override("h_separation", 14)
		fb.text = body_text
		fb.clip_text = true
		fb.add_theme_font_size_override("font_size", 24)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			fb.add_theme_color_override(k, UI.INK if mine else UI.TEXT)
		var mp := str(m.get("media_path", ""))
		var fnm := fb.text
		fb.pressed.connect(func(): _open_file(mp, fnm))
		inner.add_child(fb)
		body_text = ""
	var think_txt := ""
	if kind == "text":
		var ti := body_text.find("[[think]]")
		if ti >= 0:
			var te := body_text.find("[[/think]]", ti)
			var tend: int = te if te >= 0 else body_text.length()
			think_txt = body_text.substr(ti + 9, tend - ti - 9).strip_edges()
			body_text = body_text.substr(0, ti).strip_edges()
	if body_text != "" and not (kind == "image" and body_text == ""):
		var tcol: Color = UI.INK if mine else UI.TEXT
		var want := UI.font.get_string_size(Markup.strip(body_text), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 26.0
		var maxw := 470.0 if kind == "text" else 440.0
		if kind == "text" and body_text.contains("```"):
			_add_with_code(inner, body_text, tcol, maxw)
		elif kind == "text" and Markup.has_markup(body_text):
			var rt := RichTextLabel.new()
			rt.bbcode_enabled = true
			rt.fit_content = true
			rt.scroll_active = false
			rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rt.mouse_filter = Control.MOUSE_FILTER_PASS
			rt.add_theme_font_size_override("normal_font_size", 26)
			rt.add_theme_font_size_override("bold_font_size", 26)
			rt.add_theme_font_size_override("italics_font_size", 26)
			rt.add_theme_font_size_override("bold_italics_font_size", 26)
			rt.add_theme_font_size_override("mono_font_size", 24)
			rt.add_theme_color_override("default_color", tcol)
			rt.add_theme_font_override("normal_font", UI.font)
			rt.add_theme_font_override("bold_font", UI.font_black)
			rt.add_theme_font_override("italics_font", UI.font_italic)
			rt.add_theme_font_override("bold_italics_font", UI.font_italic)
			rt.add_theme_font_override("mono_font", UI.font_mono)
			rt.text = Markup.to_bbcode(body_text, false, tcol)
			rt.meta_clicked.connect(func(meta):
				var ms := str(meta)
				if ms == "spoiler":
					rt.text = Markup.to_bbcode(body_text, true, tcol)
				else:
					Markup.open_link(get_tree(), ms))
			rt.custom_minimum_size.x = clampf(want, 40.0, maxw)
			inner.add_child(rt)
		else:
			var body := UI.label(body_text, 26, tcol)
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.custom_minimum_size.x = clampf(want, 40.0, maxw)
			inner.add_child(body)
	if think_txt != "":
		var tl := UI.label(think_txt, 22, Color(UI.MUTED, 0.95))
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.custom_minimum_size.x = 440
		tl.visible = false
		var tbn := Button.new()
		tbn.flat = true
		tbn.text = "💭 مسار التفكير"
		tbn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tbn.add_theme_font_size_override("font_size", 22)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			tbn.add_theme_color_override(k, UI.GOLD)
		tbn.pressed.connect(func():
			tl.visible = not tl.visible
			tbn.text = "💭 إخفاء مسار التفكير" if tl.visible else "💭 مسار التفكير")
		inner.add_child(tbn)
		inner.add_child(tl)
	if kind == "poll":
		var pb := VBoxContainer.new()
		pb.add_theme_constant_override("separation", 6)
		pb.custom_minimum_size.x = 440
		inner.add_child(pb)
		poll_boxes[int(m.get("id", -1))] = pb
	if kind == "question" and int(m.get("id", -1)) > 0:
		var qid := int(m.id)
		var qr := HBoxContainer.new()
		qr.add_theme_constant_override("separation", 8)
		var ab := UI.button("✍️ أجب", func(): _text_dialog("إجابتك", "اكتب إجابتك", 300, func(t: String): _post_answer(qid, t)), "gold")
		var lb := UI.button("💬 الإجابات", func(): _show_answers(qid), "soft")
		for b in [ab, lb]:
			b.custom_minimum_size.y = 56
			b.add_theme_font_size_override("font_size", 21)
			qr.add_child(b)
		inner.add_child(qr)
	var tbase := UI.local_hm(str(m.get("created_at", "")))
	if m.get("edited_at") != null:
		tbase += "  · معدّلة"
	var tm := UI.label(tbase, 17, Color(UI.INK, 0.65) if mine else UI.MUTED)
	tm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	inner.add_child(tm)
	if mine and int(m.get("id", -1)) > 0 and str(conv.get("kind", "direct")) == "direct":
		tm.set_meta("base", tbase)
		tm.text = tbase + ("  ✓✓" if int(m.id) <= peer_read else "  ✓")
		ticks[int(m.id)] = tm
	var rb := HFlowContainer.new()
	rb.add_theme_constant_override("h_separation", 6)
	rb.visible = false
	inner.add_child(rb)
	rx_boxes[int(m.get("id", -1))] = rb
	return bubble

## نص يحتوي كتل كود: النص العادي + كتل بإطار وزر نسخ
func _add_with_code(inner: Control, text: String, tcol: Color, maxw: float) -> void:
	var rx := RegEx.create_from_string("```([^\\n`]*)\\n?([\\s\\S]*?)```")
	var last := 0
	for mm in rx.search_all(text):
		_add_plain(inner, text.substr(last, mm.get_start() - last), tcol, maxw)
		_add_code_block(inner, mm.get_string(1).strip_edges(), mm.get_string(2).strip_edges(), maxw)
		last = mm.get_end()
	_add_plain(inner, text.substr(last), tcol, maxw)

func _add_plain(inner: Control, t: String, tcol: Color, maxw: float) -> void:
	t = t.strip_edges()
	if t == "":
		return
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.mouse_filter = Control.MOUSE_FILTER_PASS
	for k in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size"]:
		rt.add_theme_font_size_override(k, 26)
	rt.add_theme_font_size_override("mono_font_size", 24)
	rt.add_theme_color_override("default_color", tcol)
	rt.add_theme_font_override("normal_font", UI.font)
	rt.add_theme_font_override("bold_font", UI.font_black)
	rt.add_theme_font_override("italics_font", UI.font_italic)
	rt.add_theme_font_override("bold_italics_font", UI.font_italic)
	rt.add_theme_font_override("mono_font", UI.font_mono)
	rt.text = Markup.to_bbcode(t, false, tcol)
	rt.meta_clicked.connect(func(meta):
		Markup.open_link(get_tree(), str(meta)))
	rt.custom_minimum_size.x = maxw
	inner.add_child(rt)

## سحب أفقي سلس بقصور ذاتي، ولا يعترض السحب العمودي للمحادثة
func _smooth_hdrag(hs: ScrollContainer) -> void:
	hs.scroll_deadzone = 100000
	var st := {"vel": 0.0, "down": false, "lock": 0}
	hs.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			st.down = ev.pressed
			if ev.pressed:
				st.vel = 0.0
				st.lock = 0
			elif absf(float(st.vel)) > 2.0 and int(st.lock) == 1:
				var tw := hs.create_tween()
				tw.tween_property(hs, "scroll_horizontal", hs.scroll_horizontal - int(float(st.vel) * 14.0), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		elif ev is InputEventMouseMotion and bool(st.down):
			var rx: float = ev.relative.x
			var ry: float = ev.relative.y
			if int(st.lock) == 0 and (absf(rx) + absf(ry)) > 3.0:
				st.lock = 1 if absf(rx) > absf(ry) else 2
			if int(st.lock) == 1:
				hs.scroll_horizontal -= int(rx)
				st.vel = rx
				hs.accept_event())

func _add_code_block(inner: Control, lang: String, code: String, maxw: float) -> void:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("0d1117")
	sb.border_color = Color(1, 1, 1, 0.18)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 12
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size.x = maxw
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var hb := HBoxContainer.new()
	var ll := UI.label(lang if lang != "" else "code", 20, Color("8b949e"))
	ll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ll.clip_text = true
	ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hb.add_child(ll)
	var cb := Button.new()
	cb.text = "نسخ"
	cb.flat = true
	cb.icon = UI.icon("copy")
	cb.expand_icon = false
	cb.add_theme_constant_override("icon_max_width", 26)
	cb.add_theme_constant_override("h_separation", 8)
	cb.add_theme_font_size_override("font_size", 22)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		cb.add_theme_color_override(k, Color("c9d1d9"))
	cb.pressed.connect(func():
		DisplayServer.clipboard_set(code)
		cb.text = "تم ✓"
		UI.toast("تم نسخ الكود"))
	hb.add_child(cb)
	v.add_child(hb)
	var cl := Label.new()
	cl.text = code
	cl.autowrap_mode = TextServer.AUTOWRAP_OFF
	cl.text_direction = Control.TEXT_DIRECTION_LTR
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cl.add_theme_font_override("font", UI.font_mono)
	cl.add_theme_font_size_override("font_size", 22)
	cl.add_theme_color_override("font_color", Color("e6edf3"))
	var hs := ScrollContainer.new()
	hs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	hs.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_smooth_hdrag(hs)
	hs.custom_minimum_size = Vector2(maxw - 30, float(code.count("\n") + 1) * 31.0 + 12.0)
	hs.add_child(cl)
	v.add_child(hs)
	inner.add_child(pc)

func _sticker_content(m: Dictionary, mine: bool, grouped: bool, prof) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if not mine and grouped and prof != null:
		v.add_child(UI.name_row(str(prof.display_name), 21, bool(prof.get("verified", false)),
			str(prof.get("role", "")) == "developer", UI.tone(str(prof.get("username", prof.display_name))).lightened(0.35)))
	var path = m.get("media_path", null)
	if path != null and str(path) != "":
		Fx.pop(v)
		if str(path).ends_with(".gif"):
			var gv := GifView.new()
			gv.load_path(str(path))
			v.add_child(gv)
		else:
			var siv := _image_view(str(path), 300)
			Fx.idle(siv, randf() * 1.5)
			v.add_child(siv)
		var sb := str(m.get("body", ""))
		if sb.begins_with("snd:"):
			var sbtn := Button.new()
			sbtn.text = "  تشغيل الصوت"
			sbtn.icon = UI.icon("play")
			sbtn.expand_icon = false
			sbtn.add_theme_constant_override("icon_max_width", 36)
			sbtn.add_theme_stylebox_override("normal", UI.box(Color(UI.CYAN, 0.28), 24))
			sbtn.add_theme_stylebox_override("hover", UI.box(Color(UI.CYAN, 0.4), 24))
			sbtn.add_theme_stylebox_override("pressed", UI.box(Color(UI.CYAN, 0.5), 24))
			sbtn.add_theme_font_size_override("font_size", 22)
			sbtn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			var sp := sb.trim_prefix("snd:")
			sbtn.pressed.connect(func(): _play_audio(sp, sbtn))
			v.add_child(sbtn)
	else:
		var name := str(m.get("body", "")).trim_prefix(Stickers.PREFIX)
		var t := TextureRect.new()
		t.texture = Stickers.texture(name)
		t.custom_minimum_size = Vector2(230, 230)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		Fx.idle(t, randf() * 1.5)
		v.add_child(t)
	var tm := UI.label(UI.local_hm(str(m.get("created_at", ""))), 17, UI.MUTED)
	tm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if mine else HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(tm)
	return v

## صورة من التخزين الخاص: مربع انتظار ثم الصورة بنسبتها الأصلية
func _image_view(path: String, max_side: float) -> Control:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(max_side * 0.8, max_side * 0.6)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var ph := UI.icon_rect("image", 56, UI.MUTED)
	ph.set_anchors_preset(Control.PRESET_CENTER)
	ph.position = t.custom_minimum_size / 2.0 - Vector2(28, 28)
	t.add_child(ph)
	_load_image(t, ph, path, max_side)
	t.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and t.texture != null and not holding:
			_view_image(t.texture))
	return t

func _load_image(t: TextureRect, ph: Control, path: String, max_side: float) -> void:
	var tex: Texture2D = await Api.fetch_media(path)
	if not is_instance_valid(t):
		return
	if tex == null:
		ph.modulate = UI.DANGER
		return
	ph.queue_free()
	t.texture = tex
	var s := Vector2(tex.get_size())
	var k := minf(max_side / s.x, max_side / s.y)
	t.custom_minimum_size = s * minf(k, 1.0 if s.x >= 200 else k)

func _view_image(tex: Texture2D) -> void:
	var layer := Control.new()
	layer.theme = UI.theme
	layer.z_index = 160
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var t := TextureRect.new()
	t.texture = tex
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	layer.add_child(t)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			layer.queue_free())
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var x := UI.icon_button("x", func(): layer.queue_free(), "soft")
	x.position = Vector2(size.x - 110, 40)
	layer.add_child(x)
	var sv := UI.icon_button("arrow-down", func(): _save_to_gallery(tex), "soft")
	sv.position = Vector2(30, 40)
	layer.add_child(sv)
	get_tree().root.add_child(layer)

func _save_to_gallery(tex: Texture2D) -> void:
	var img := tex.get_image()
	if img == null or img.is_empty():
		UI.toast("تعذر حفظ الصورة")
		return
	var base := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if base == "":
		base = "user://"
	var dir := base.path_join("ZenoChat")
	DirAccess.make_dir_recursive_absolute(dir)
	var has_alpha := img.detect_alpha() != Image.ALPHA_NONE
	var file := dir.path_join("ZenoChat_%d.%s" % [int(Time.get_unix_time_from_system()), "png" if has_alpha else "jpg"])
	var err := img.save_png(file) if has_alpha else img.save_jpg(file, 0.92)
	if err == OK:
		UI.toast("تم الحفظ في المعرض (Pictures/ZenoChat)")
	else:
		UI.toast("تعذر الحفظ، تحقق من إذن التخزين")

# ---------------------------------------------------------------- الضغط المطوّل: نسخ / حذف

var holding := false

func _attach_hold(node: Control, m: Dictionary, mine: bool) -> void:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = 0.5
	node.add_child(t)
	var origin := Vector2.ZERO
	t.timeout.connect(func():
		holding = true
		_message_menu(m, mine)
		get_tree().create_timer(0.4).timeout.connect(func(): holding = false))
	node.gui_input.connect(func(e):
		if e is InputEventMouseButton:
			if e.pressed:
				origin = e.position
				t.start()
			else:
				t.stop()
		elif e is InputEventMouseMotion and t.time_left > 0.0 and e.position.distance_to(origin) > 24.0:
			t.stop())
	if node.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		node.mouse_filter = Control.MOUSE_FILTER_PASS

func _message_menu(m: Dictionary, mine: bool) -> void:
	var items := []
	if int(m.id) > 0:
		var rid := int(m.id)
		items.append({"text": "تفاعل", "icon": "smile", "cb": func(): _react_picker(rid)})
		items.append({"text": "رد", "icon": "send", "cb": func():
			edit_id = 0
			reply_id = rid
			_set_ctx("↩ " + _preview(m))})
		if mine and str(m.get("kind", "text")) == "text":
			items.append({"text": "تعديل", "icon": "pencil", "cb": func():
				reply_id = 0
				edit_id = rid
				_set_ctx("✏️ تعديل الرسالة")
				if is_instance_valid(input):
					input.text = str(m.get("body", ""))})
		if str(conv.get("my_role", "member")) in ["owner", "admin"] or Api.is_dev():
			var pinned := int(conv.get("pinned_id", 0)) == rid
			items.append({"text": "إلغاء التثبيت" if pinned else "تثبيت الرسالة", "icon": "pin", "cb": func():
				if await Api.pin_message(str(conv.id), null if pinned else rid):
					conv["pinned_id"] = 0 if pinned else rid
					_render_pin()
				else:
					UI.toast("تعذر التثبيت")})
	var txt := str(m.get("body", ""))
	var smp := str(m.get("media_path", ""))
	if str(m.get("kind", "text")) == "sticker" and smp != "" and not smp.ends_with(".gif"):
		items.append({"text": "حفظ الملصق في ملصقاتي", "icon": "star", "cb": func(): _save_sticker(smp)})
	if int(m.id) > 0 and str(m.get("kind", "text")) in ["text", "sticker"] and txt != "":
		items.append({"text": "إعادة توجيه", "icon": "send", "cb": func(): _forward(m)})
	if str(m.get("kind", "text")) == "text" and txt != "":
		items.append({"text": "نسخ النص", "icon": "copy", "cb": func(): DisplayServer.clipboard_set(txt)})
		items.append({"text": "ترجمة", "icon": "globe", "cb": func(): _translate(txt)})
		items.append({"text": "تحويل إلى GIF متحرك", "icon": "sparkles", "cb": func(): _text_to_gif(txt)})
	var role := str(conv.get("my_role", "member"))
	if mine or role == "owner" or role == "admin" or Api.is_dev():
		var mid := int(m.id)
		items.append({"text": "حذف الرسالة", "icon": "trash-2", "danger": true, "cb": func(): _delete(mid)})
	if not items.is_empty():
		UI.sheet("", items)

func _delete(mid: int) -> void:
	if await Api.delete_message(mid):
		if nodes.has(mid) and is_instance_valid(nodes[mid]):
			nodes[mid].queue_free()
		nodes.erase(mid)
		_cache_remove(mid)
	else:
		UI.toast("تعذر حذف الرسالة")
