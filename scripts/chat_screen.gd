extends Control
## شاشة المحادثة: تجلب الرسائل الجديدة كل ثانيتين

signal closed

var conv := {}
var scroll: ScrollContainer
var msgs: VBoxContainer
var input: LineEdit
var send_btn: Button
var timer: Timer
var last_id := 0
var polling := false
var sending := false

func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)

	var head_bg := UI.header_bar()
	col.add_child(head_bg)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head_bg.add_child(head)
	head.add_child(UI.icon_button("arrow-right", back))
	var av := UI.avatar(conv, 64)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(av)
	var t := UI.label(str(conv.get("title", "")), 30, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.clip_text = true
	head.add_child(t)

	scroll = ScrollContainer.new()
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
	msgs.add_theme_constant_override("separation", 8)
	pad.add_child(msgs)

	var foot_bg := PanelContainer.new()
	var fst := UI.box(UI.PANEL, 0)
	fst.border_width_top = 1
	fst.border_color = UI.LINE
	fst.set_content_margin_all(12)
	foot_bg.add_theme_stylebox_override("panel", fst)
	col.add_child(foot_bg)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	foot_bg.add_child(foot)
	input = UI.field("اكتب رسالة")
	input.custom_minimum_size.y = 76
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.max_length = 4000
	input.add_theme_stylebox_override("normal", UI.box(UI.CARD, 38, UI.LINE, 1))
	input.add_theme_stylebox_override("focus", UI.box(UI.CARD, 38, UI.GOLD, 1))
	input.text_submitted.connect(func(_t): _send())
	foot.add_child(input)
	send_btn = UI.button("", _send, "gold", "send")
	send_btn.icon = UI.icon_flipped("send")
	send_btn.custom_minimum_size = Vector2(76, 76)
	for s in ["normal", "hover", "pressed", "disabled"]:
		send_btn.add_theme_stylebox_override(s, UI.box(UI.GOLD if s != "disabled" else UI.CARD2, 38))
	send_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(send_btn)

	timer = Timer.new()
	timer.wait_time = 2.0
	timer.timeout.connect(_poll)
	add_child(timer)
	timer.start()
	_poll()

func back() -> void:
	closed.emit()

func _poll() -> void:
	if polling:
		return
	polling = true
	var fresh: Array = await Api.fetch_messages(str(conv.id), last_id)
	polling = false
	if not is_inside_tree() or fresh.is_empty():
		return
	show_messages(fresh)

func show_messages(fresh: Array) -> void:
	var stick: bool = scroll.scroll_vertical >= scroll.get_v_scroll_bar().max_value - scroll.size.y - 80 or last_id == 0
	for m in fresh:
		last_id = maxi(last_id, int(m.id))
		msgs.add_child(_bubble(m))
	if stick:
		await get_tree().process_frame
		await get_tree().process_frame
		if is_inside_tree():
			scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)

func _send() -> void:
	var text := input.text.strip_edges()
	if text == "" or sending:
		return
	sending = true
	send_btn.disabled = true
	var ok: bool = await Api.send_message(str(conv.id), text)
	sending = false
	if not is_inside_tree():
		return
	send_btn.disabled = false
	if ok:
		input.text = ""
		_poll()
	else:
		UI.toast("تعذر إرسال الرسالة، تأكد من الإنترنت")

func _bubble(m: Dictionary) -> Control:
	var mine: bool = m.sender_id == Api.me.get("id", "")
	var group: bool = conv.get("is_group", false)
	var prof = m.get("profiles", null)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var bubble := PanelContainer.new()
	bubble.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var st := UI.box(UI.GOLD if mine else UI.CARD2, 22)
	st.set_content_margin_all(15)
	# الزاوية الصغيرة تشير إلى المرسل: يمين لي، ويسار لغيري
	if mine:
		st.corner_radius_top_right = 6
	else:
		st.corner_radius_top_left = 6
	bubble.add_theme_stylebox_override("panel", st)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 3)
	bubble.add_child(inner)
	if not mine and group and prof != null:
		var nm := UI.label(str(prof.display_name), 20, UI.tone(str(prof.get("username", prof.display_name))).lightened(0.25))
		nm.add_theme_font_override("font", UI.font_black)
		inner.add_child(nm)
	var body := UI.label(str(m.body), 26, UI.INK if mine else UI.TEXT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# عرض الفقاعة على قدر النص، بحد أقصى 450 بكسل ثم يلتف السطر
	var want := UI.font.get_string_size(str(m.body), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 6.0
	body.custom_minimum_size.x = clampf(want, 40.0, 450.0)
	inner.add_child(body)
	var tm := UI.label(UI.local_hm(str(m.created_at)), 17, Color(UI.INK, 0.55) if mine else UI.MUTED)
	tm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	inner.add_child(tm)

	# الواجهة من اليمين: أول عنصر يظهر على اليمين. رسائلي يمين، ورسائل غيري يسار.
	if mine:
		row.add_child(bubble)
		row.add_child(spacer)
	else:
		row.add_child(spacer)
		if group and prof != null:
			var av := UI.avatar(prof, 52)
			av.size_flags_vertical = Control.SIZE_SHRINK_END
			row.add_child(av)
		row.add_child(bubble)
	return row
