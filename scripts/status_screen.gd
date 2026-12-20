extends Control
## الحالات: نص بخطوط عربية وإنجليزية أو صورة، وموسيقى اختيارية يضيفها صاحب الحالة.
## الموسيقى لا تعمل تلقائياً أبداً، ومخفية افتراضياً عند المستمع حتى يختار إظهارها.

const KScroll := preload("res://scripts/kscroll.gd")
const Photo := preload("res://scripts/photo.gd")

signal closed

const COLORS := ["1E3A8A", "7C3AED", "BE185D", "B45309", "047857", "0F172A", "DC2626", "0E7490"]
const FONTS := [["sans", "افتراضي"], ["naskh", "نسخ"], ["mono", "آلة كاتبة"], ["hand", "خط يد"], ["bold", "عريض"]]
const PREFS := "user://status_prefs.cfg"

var list: VBoxContainer
var feed: Array = []
var hide_music := true
var music_btn: Button
var player: AudioStreamPlayer
var overlay: Control
var view_timer: Timer
var group: Array = []
var gi := 0
var playing_id := 0
var photo: Node

static func font_for(key: String) -> Font:
	match key:
		"naskh":
			var f := SystemFont.new()
			f.font_names = PackedStringArray(["Noto Naskh Arabic", "Droid Arabic Naskh", "serif"])
			f.fallbacks = [UI.font]
			return f
		"mono":
			var f2 := SystemFont.new()
			f2.font_names = PackedStringArray(["monospace"])
			f2.fallbacks = [UI.font]
			return f2
		"hand":
			var f3 := SystemFont.new()
			f3.font_names = PackedStringArray(["cursive", "casual"])
			f3.fallbacks = [UI.font]
			return f3
		"bold":
			return UI.font_black
	return UI.font

func _ready() -> void:
	var cf := ConfigFile.new()
	if cf.load(PREFS) == OK:
		hide_music = bool(cf.get_value("s", "hide_music", true))
	var bg := ColorRect.new()
	bg.color = UI.PANEL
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
	var t := UI.label("الحالات", 30, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	music_btn = UI.button("", _toggle_music_pref, "soft", "music")
	head.add_child(music_btn)
	_update_music_btn()
	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 24)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 20)
	scroll.add_child(pad)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	pad.add_child(list)
	player = AudioStreamPlayer.new()
	add_child(player)
	view_timer = Timer.new()
	view_timer.one_shot = true
	view_timer.timeout.connect(_next)
	add_child(view_timer)
	photo = Photo.new()
	photo.mode = "media"
	add_child(photo)
	_reload()

func _update_music_btn() -> void:
	music_btn.text = "الموسيقى: مخفية" if hide_music else "الموسيقى: ظاهرة"

func _toggle_music_pref() -> void:
	hide_music = not hide_music
	var cf := ConfigFile.new()
	cf.set_value("s", "hide_music", hide_music)
	cf.save(PREFS)
	_update_music_btn()
	UI.toast("لن تظهر أزرار الموسيقى في الحالات" if hide_music else "ستظهر أزرار الموسيقى، ولا تعمل إلا إن ضغطت تشغيل")

func _reload() -> void:
	feed = await Api.status_feed()
	if is_inside_tree():
		_render()

func _groups() -> Array:
	var out: Array = []
	var idx := {}
	for s in feed:
		var uid := str(s.user_id)
		if not idx.has(uid):
			idx[uid] = out.size()
			out.append([])
		out[idx[uid]].append(s)
	return out

func _render() -> void:
	for c in list.get_children():
		c.queue_free()
	var me_id: String = str(Api.me.get("id", ""))
	var mine: Array = []
	var others: Array = []
	for g in _groups():
		if str(g[0].user_id) == me_id:
			mine = g
		else:
			others.append(g)
	var add := UI.button("إضافة حالة", _composer, "gold", "plus")
	list.add_child(add)
	if not mine.is_empty():
		list.add_child(_row(mine, "حالتي  ·  %d" % mine.size()))
	if others.is_empty() and mine.is_empty():
		var e := UI.label("لا توجد حالات بعد. ستظهر هنا حالات من تراسلهم، وتختفي بعد 24 ساعة.", 24, UI.MUTED)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(e)
	for g in others:
		list.add_child(_row(g, ""))

func _row(g: Array, title: String) -> Control:
	var b := Button.new()
	b.custom_minimum_size.y = 112
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(0, 0, 0, 0)
	var press := StyleBoxFlat.new()
	press.bg_color = Color(UI.CARD, 0.7)
	for s in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(s, flat)
	b.add_theme_stylebox_override("pressed", press)
	b.pressed.connect(func(): _open_group(g))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var unseen := false
	for s in g:
		if not bool(s.seen) and str(s.user_id) != str(Api.me.get("id", "")):
			unseen = true
	var ring := PanelContainer.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rs := UI.box(Color(0, 0, 0, 0), 60, UI.CYAN if unseen else UI.LINE, 4)
	rs.set_content_margin_all(5)
	ring.add_theme_stylebox_override("panel", rs)
	ring.add_child(UI.avatar(g[0], 80))
	row.add_child(ring)
	var tx := VBoxContainer.new()
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := UI.label(title if title != "" else str(g[0].display_name), 28, UI.TEXT)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tx.add_child(nm)
	var tl := UI.label(UI.short_time(str(g[g.size() - 1].created_at)) + ("  ·  جديد" if unseen else ""), 21, UI.CYAN if unseen else UI.MUTED)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tx.add_child(tl)
	row.add_child(tx)
	return b

# ---------------------------------------------------------------- العرض

func _open_group(g: Array) -> void:
	group = g
	gi = 0
	for i in g.size():
		if not bool(g[i].seen) and str(g[i].user_id) != str(Api.me.get("id", "")):
			gi = i
			break
	_show_current()

func _close_viewer() -> void:
	view_timer.stop()
	player.stop()
	playing_id = 0
	if is_instance_valid(overlay):
		overlay.queue_free()
	_reload()

func _next() -> void:
	if gi + 1 < group.size():
		gi += 1
		_show_current()
	else:
		_close_viewer()

func _show_current() -> void:
	view_timer.stop()
	player.stop()
	playing_id = 0
	if is_instance_valid(overlay):
		overlay.queue_free()
	var s: Dictionary = group[gi]
	var mine: bool = str(s.user_id) == str(Api.me.get("id", ""))
	if not mine:
		Api.view_status(int(s.id))
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var bg := ColorRect.new()
	bg.color = Color(str(s.get("bg", "000000"))) if str(s.kind) == "text" else Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(bg)
	if str(s.kind) == "image":
		var tr := TextureRect.new()
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		overlay.add_child(tr)
		_load_img(tr, str(s.media_path))
	var tap := Button.new()
	tap.flat = true
	tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	tap.focus_mode = Control.FOCUS_NONE
	tap.pressed.connect(_next)
	overlay.add_child(tap)
	if str(s.get("body", "")) != "":
		var txt := UI.label(str(s.body), 46 if str(s.kind) == "text" else 30, Color.WHITE)
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt.add_theme_font_override("font", font_for(str(s.get("font", "sans"))))
		txt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
		txt.add_theme_constant_override("outline_size", 6 if str(s.kind) == "image" else 0)
		if str(s.kind) == "text":
			txt.set_anchors_preset(Control.PRESET_FULL_RECT)
			txt.offset_left = 50
			txt.offset_right = -50
		else:
			txt.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			txt.offset_top = -330
			txt.offset_bottom = -200
		overlay.add_child(txt)
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 36
	top.offset_left = 20
	top.offset_right = -20
	top.add_theme_constant_override("separation", 14)
	overlay.add_child(top)
	top.add_child(UI.icon_button("x", _close_viewer))
	var who := UI.label("%s  ·  %d/%d" % [str(s.display_name), gi + 1, group.size()], 26, Color.WHITE)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(who)
	var bottom := HBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -150
	bottom.offset_bottom = -40
	bottom.offset_left = 24
	bottom.offset_right = -24
	bottom.add_theme_constant_override("separation", 14)
	overlay.add_child(bottom)
	if str(s.get("audio_path", "")) != "" and s.get("audio_path") != null and not hide_music:
		var mb := UI.button("♪ " + str(s.get("audio_name", "موسيقى")), func(): pass, "soft", "music")
		mb.pressed.connect(func(): _toggle_audio(s, mb))
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom.add_child(mb)
		view_timer.wait_time = 60.0
	else:
		view_timer.wait_time = 7.0
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom.add_child(sp)
	if mine:
		bottom.add_child(UI.button("👁 %d" % int(s.views), func(): _viewers(s), "soft"))
		bottom.add_child(UI.icon_button("trash-2", func(): _delete(s)))
	view_timer.start()

func _load_img(tr: TextureRect, path: String) -> void:
	var tex: Texture2D = await Api.status_image(path)
	if is_instance_valid(tr) and tex != null:
		tr.texture = tex

func _toggle_audio(s: Dictionary, btn: Button) -> void:
	var sid := int(s.id)
	if playing_id == sid and player.playing:
		player.stop()
		playing_id = 0
		return
	btn.disabled = true
	var url: String = await Api.status_file_url(str(s.audio_path))
	var bytes: PackedByteArray = await Api.download(url) if url != "" else PackedByteArray()
	if is_instance_valid(btn):
		btn.disabled = false
	var stream: AudioStream = null
	if str(s.audio_path).get_extension().to_lower() == "ogg":
		stream = AudioStreamOggVorbis.load_from_buffer(bytes)
	else:
		var m := AudioStreamMP3.new()
		m.data = bytes
		stream = m
	if bytes.is_empty() or stream == null:
		UI.toast("تعذر تشغيل الموسيقى")
		return
	view_timer.stop()
	player.stream = stream
	player.play()
	playing_id = sid

func _viewers(s: Dictionary) -> void:
	var v: Array = await Api.status_viewers(int(s.id))
	var items := []
	for x in v:
		items.append({"text": "%s  ·  @%s" % [str(x.display_name), str(x.username)], "icon": "eye", "cb": func(): pass})
	if items.is_empty():
		UI.toast("لم يشاهدها أحد بعد")
		return
	UI.sheet("المشاهدون", items)

func _delete(s: Dictionary) -> void:
	if await Api.delete_status(int(s.id)):
		UI.toast("حُذفت الحالة")
		_close_viewer()
	else:
		UI.toast("تعذر الحذف")

# ---------------------------------------------------------------- الإنشاء

var c_color := COLORS[0]
var c_font := "sans"
var c_jpg := PackedByteArray()
var c_audio := PackedByteArray()
var c_audio_name := ""
var c_audio_ext := "mp3"
var c_text: TextEdit
var c_bg: ColorRect
var c_audio_lbl: Label
var c_img_lbl: Label
var c_layer: Control
var c_busy := false

func _composer() -> void:
	c_color = COLORS[0]
	c_font = "sans"
	c_jpg = PackedByteArray()
	c_audio = PackedByteArray()
	c_audio_name = ""
	c_layer = Control.new()
	c_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c_layer)
	c_bg = ColorRect.new()
	c_bg.color = Color(c_color)
	c_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c_layer.add_child(c_bg)
	c_text = TextEdit.new()
	c_text.placeholder_text = "اكتب حالتك…"
	c_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	c_text.offset_left = 40
	c_text.offset_right = -40
	c_text.offset_top = 160
	c_text.offset_bottom = -470
	c_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	c_text.add_theme_font_size_override("font_size", 44)
	c_text.add_theme_color_override("font_color", Color.WHITE)
	c_text.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.5))
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "focus", "read_only"]:
		c_text.add_theme_stylebox_override(st, empty)
	c_layer.add_child(c_text)
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 36
	top.offset_left = 20
	top.offset_right = -20
	c_layer.add_child(top)
	top.add_child(UI.icon_button("x", func(): c_layer.queue_free()))
	var panel := VBoxContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_top = -450
	panel.offset_left = 20
	panel.offset_right = -20
	panel.offset_bottom = -24
	panel.add_theme_constant_override("separation", 12)
	c_layer.add_child(panel)
	var sw := HBoxContainer.new()
	sw.add_theme_constant_override("separation", 8)
	for col in COLORS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(70, 70)
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, UI.box(Color(col), 35, Color.WHITE, 3))
		b.pressed.connect(func(): _set_color(col))
		sw.add_child(b)
	panel.add_child(sw)
	var fr := HBoxContainer.new()
	fr.add_theme_constant_override("separation", 8)
	for f in FONTS:
		var fb := UI.button(f[1], func(): _set_font(f[0]), "soft")
		fb.add_theme_font_override("font", font_for(f[0]))
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fr.add_child(fb)
	panel.add_child(fr)
	var ar := HBoxContainer.new()
	ar.add_theme_constant_override("separation", 8)
	var ib := UI.button("صورة", _pick_image, "soft", "image")
	ib.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ar.add_child(ib)
	var mb := UI.button("موسيقى (اختياري)", _pick_music, "soft", "music")
	mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ar.add_child(mb)
	panel.add_child(ar)
	c_img_lbl = UI.label("", 21, Color.WHITE)
	c_audio_lbl = UI.label("", 21, Color.WHITE)
	panel.add_child(c_img_lbl)
	panel.add_child(c_audio_lbl)
	panel.add_child(UI.button("نشر الحالة", _publish, "gold", "send"))

func _set_color(hex: String) -> void:
	c_color = hex
	c_bg.color = Color(hex)

func _set_font(key: String) -> void:
	c_font = key
	c_text.add_theme_font_override("font", font_for(key))

func _pick_image() -> void:
	if photo.picked.is_connected(_on_photo):
		photo.picked.disconnect(_on_photo)
	photo.picked.connect(_on_photo)
	photo.pick()

func _on_photo(jpg: PackedByteArray, _p: Image) -> void:
	c_jpg = jpg
	c_img_lbl.text = "✔ تم اختيار صورة (تُنشر والنص كتعليق)"
	c_bg.color = Color.BLACK

func _pick_music() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		UI.toast("اختيار الملفات غير مدعوم على هذا الجهاز")
		return
	var err := DisplayServer.file_dialog_show("اختر موسيقى (mp3 أو ogg)", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		PackedStringArray(["*.mp3,*.ogg;موسيقى;audio/*"]),
		func(ok: bool, paths: PackedStringArray, _f: int):
			if ok and not paths.is_empty():
				_on_music.call_deferred(paths[0]))
	if err != OK:
		UI.toast("تعذر فتح الملفات")

func _on_music(path: String) -> void:
	var ext := path.get_extension().to_lower()
	if ext != "mp3" and ext != "ogg":
		UI.toast("الصيغ المدعومة: mp3 و ogg فقط")
		return
	var b := FileAccess.get_file_as_bytes(path)
	if b.is_empty() or b.size() > 8 * 1024 * 1024:
		UI.toast("الملف فارغ أو أكبر من 8 ميجا")
		return
	c_audio = b
	c_audio_ext = ext
	c_audio_name = path.get_file().get_basename().substr(0, 60)
	c_audio_lbl.text = "♪ " + c_audio_name + "  (لن تعمل عند أحد إلا إن ضغط تشغيل بنفسه)"

func _publish() -> void:
	if c_busy:
		return
	var text := c_text.text.strip_edges()
	if c_jpg.is_empty() and text == "":
		UI.toast("اكتب نصًا أو اختر صورة")
		return
	c_busy = true
	UI.toast("جارٍ النشر…")
	var kind := "text"
	var media := ""
	if not c_jpg.is_empty():
		kind = "image"
		media = await Api.upload_status_file(c_jpg, "jpg", "image/jpeg")
		if media == "":
			c_busy = false
			UI.toast("تعذر رفع الصورة")
			return
	var audio := ""
	if not c_audio.is_empty():
		audio = await Api.upload_status_file(c_audio, c_audio_ext, "audio/mpeg" if c_audio_ext == "mp3" else "audio/ogg")
		if audio == "":
			c_busy = false
			UI.toast("تعذر رفع الموسيقى")
			return
	var id: int = await Api.post_status(kind, text, c_color, c_font, media, audio, c_audio_name)
	c_busy = false
	if id > 0:
		if is_instance_valid(c_layer):
			c_layer.queue_free()
		UI.toast("نُشرت حالتك لمدة 24 ساعة")
		_reload()
	else:
		UI.toast("تعذر النشر")
