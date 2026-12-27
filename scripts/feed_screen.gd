extends Control
## المنشورات: خلاصة عامة بمنشورات نصية وصور مع إعجاب وتعليقات (مستوحاة من Socialix)

const KScroll := preload("res://scripts/kscroll.gd")
const Photo := preload("res://scripts/photo.gd")

signal closed

var list: VBoxContainer
var scroll: KScroll
var photo: Node
var last_id := 0
var loading_more := false
var ended := false
var pending_jpg := PackedByteArray()

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	var hb := UI.header_bar()
	col.add_child(hb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	hb.add_child(head)
	head.add_child(UI.icon_button("arrow-left", func(): closed.emit()))
	var t := UI.label("المنشورات", 30, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UI.icon_button("refresh-cw", _reload))
	scroll = KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 14)
	scroll.add_child(inner)
	inner.add_child(_composer())
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 14)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(list)
	photo = Photo.new()
	photo.mode = "media"
	add_child(photo)
	photo.picked.connect(func(jpg: PackedByteArray, _img: Image):
		pending_jpg = jpg
		UI.toast("📎 أُرفقت الصورة بمنشورك القادم"))
	scroll.get_v_scroll_bar().value_changed.connect(_on_scroll)
	_reload()

func _composer() -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 22, UI.LINE, 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	var f := UI.field("بماذا تفكر؟")
	f.max_length = 1500
	v.add_child(f)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var img := UI.button("🖼️ صورة", func(): photo.pick(), "soft")
	img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(img)
	var go := UI.button("نشر", func(): _publish(f), "gold", "send")
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(go)
	return card

func _publish(f: LineEdit) -> void:
	var txt := f.text.strip_edges()
	if txt == "" and pending_jpg.is_empty():
		return
	var media := ""
	if not pending_jpg.is_empty():
		media = await Api.upload_post_image(pending_jpg)
		if media == "":
			UI.toast("تعذر رفع الصورة")
			return
	var id: int = await Api.create_post(txt, media)
	if id <= 0:
		UI.toast("تعذر النشر (قد يكون حسابك مقيّداً)")
		return
	pending_jpg = PackedByteArray()
	f.text = ""
	Sfx.ok()
	_reload()

func _reload() -> void:
	for c in list.get_children():
		c.queue_free()
	last_id = 0
	ended = false
	await _more()

func _on_scroll(_v: float) -> void:
	var bar := scroll.get_v_scroll_bar()
	if not loading_more and not ended and bar.value + bar.page > bar.max_value - 600.0:
		_more()

func _more() -> void:
	if loading_more:
		return
	loading_more = true
	var rows: Array = await Api.feed_posts(last_id)
	loading_more = false
	if not is_inside_tree():
		return
	if rows.size() < 20:
		ended = true
	for r in rows:
		last_id = int(r.id)
		list.add_child(_post_card(r))
	if list.get_child_count() == 0:
		list.add_child(UI.label("لا منشورات بعد. كن أول من ينشر ✨", 24, UI.MUTED))

func _post_card(p: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 22, UI.LINE, 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)
	top.add_child(UI.avatar(p, 64))
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	names.add_child(UI.label(str(p.get("display_name", "")) + (" ✔" if bool(p.get("verified", false)) else ""), 26, UI.TEXT))
	names.add_child(UI.label("@%s · %s" % [str(p.get("username", "")), UI.local_hm(str(p.get("created_at", "")))], 19, UI.MUTED))
	if bool(p.get("mine", false)):
		top.add_child(UI.icon_button("trash-2", func():
			UI.confirm("حذف هذا المنشور؟", "حذف", func():
				await Api.delete_post(int(p.id))
				card.queue_free())))
	var body := str(p.get("body", ""))
	if body != "":
		var rt := RichTextLabel.new()
		rt.bbcode_enabled = true
		rt.fit_content = true
		rt.scroll_active = false
		rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rt.add_theme_font_size_override("normal_font_size", 26)
		rt.add_theme_color_override("default_color", UI.TEXT)
		rt.add_theme_font_override("normal_font", UI.font)
		rt.add_theme_font_override("bold_font", UI.font_black)
		rt.add_theme_font_override("italics_font", UI.font_italic)
		rt.add_theme_font_override("bold_italics_font", UI.font_italic)
		rt.add_theme_font_override("mono_font", UI.font_mono)
		rt.text = Markup.to_bbcode(body, false, UI.TEXT)
		rt.meta_clicked.connect(func(m): Markup.open_link(get_tree(), str(m)))
		v.add_child(rt)
	var media = p.get("media_url")
	if media != null and str(media) != "":
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(0, 520)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		v.add_child(tr)
		_load_img(tr, str(media))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	v.add_child(bar)
	var liked := bool(p.get("liked", false))
	var likes := int(p.get("likes", 0))
	var lb := UI.button("", func(): pass, "soft")
	var upd := func():
		lb.text = "%s %d" % ["❤️" if liked else "🤍", likes]
	upd.call()
	lb.pressed.connect(func():
		liked = not liked
		likes += 1 if liked else -1
		upd.call()
		Fx.bounce(lb)
		Api.toggle_like(int(p.id)))
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(lb)
	var cb := UI.button("💬 %d" % int(p.get("comments", 0)), func(): _comments(p), "soft")
	cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(cb)
	var sb := UI.button("↗️ مشاركة", func():
		DisplayServer.clipboard_set(str(p.get("body", "")))
		UI.toast("تم نسخ نص المنشور"), "soft")
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sb)
	return card

func _load_img(tr: TextureRect, url: String) -> void:
	var tex: Texture2D = await Api.fetch_image(url)
	if tex != null and is_instance_valid(tr):
		tr.texture = tex

func _comments(p: Dictionary) -> void:
	var rows: Array = await Api.post_comments(int(p.id))
	var items: Array = []
	for r in rows.slice(max(0, rows.size() - 25)):
		var nm := "أنت" if bool(r.get("mine", false)) else str(r.get("display_name", ""))
		items.append({"text": "%s: %s" % [nm, str(r.get("body", ""))], "icon": "message-circle", "cb": func(): pass})
	items.append({"text": "✍️ أضف تعليقاً", "icon": "send", "cb": func(): _add_comment(p)})
	UI.sheet("التعليقات (%d)" % rows.size(), items)

func _add_comment(p: Dictionary) -> void:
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
	v.add_child(UI.label("تعليقك", 30, UI.TEXT))
	var f := UI.field("اكتب تعليقاً")
	f.max_length = 500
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
		if await Api.add_comment(int(p.id), t) > 0:
			UI.toast("تم التعليق ✅")
		else:
			UI.toast("تعذر إرسال التعليق")
	var ok := UI.button("إرسال", go, "gold")
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ok)
	f.text_submitted.connect(func(_t): go.call())
	f.grab_focus()
