extends Control
## صنع GIF متحرك من صور: اختر صوراً، اضبط السرعة، شاهد المعاينة، ثم احفظه أو اجعله شاشة التحميل / حركة الدخول
const KScroll := preload("res://scripts/kscroll.gd")
const GifEnc := preload("res://scripts/gif_encoder.gd")
const SPEEDS := [[0.08, "سريع جداً"], [0.15, "سريع"], [0.3, "متوسط"], [0.6, "بطيء"], [1.0, "بطيء جداً"]]

var frames: Array = []      # Image
var tex: Array = []         # ImageTexture
var speed := 2
var pingpong := false
var body: VBoxContainer
var prev: TextureRect
var thumbs: GridContainer
var info: Label
var spd_btn: Button
var pp_btn: Button
var _t := 0.0
var _i := 0
var _dir := 1
var busy := false
signal send_gif(bytes: PackedByteArray)
var seed_text := ""
var can_send := false
var txt: LineEdit
var tstyle := 0
var tstyle_btn: Button
var aibtn: Button
var astyle := 0
const AFX := ["حركة: تقريب سينمائي", "حركة: اهتزاز", "حركة: نبض", "حركة: تحريك جانبي"]
const TSTYLES := ["كتابة حرفاً حرفاً", "ألوان متوهجة", "نبض", "نص متحرك (شريط)"]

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
	var t := UI.label("صانع GIF متحرك 🎞️", 30, UI.TEXT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sd in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + sd, 18)
	scroll.add_child(pad)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	pad.add_child(body)
	var c := CenterContainer.new()
	prev = TextureRect.new()
	prev.custom_minimum_size = Vector2(420, 420)
	prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	c.add_child(prev)
	body.add_child(c)
	info = UI.label("أضف صوراً (2 إلى 24) لتصنع منها حركة", 22, UI.MUTED)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(info)
	txt = UI.field("اكتب نصاً لتحويله إلى GIF")
	txt.text = seed_text
	txt.max_length = 120
	body.add_child(txt)
	tstyle_btn = UI.button("", func():
		tstyle = (tstyle + 1) % TSTYLES.size()
		_refresh(), "soft", "settings")
	body.add_child(tstyle_btn)
	body.add_child(UI.button("توليد GIF من النص ✍️", _from_text, "gold", "sparkles"))
	aibtn = UI.button("", func():
		astyle = (astyle + 1) % AFX.size()
		_refresh(), "soft", "settings")
	body.add_child(aibtn)
	body.add_child(UI.button("توليد GIF بالذكاء الاصطناعي 🤖 (من الوصف أعلاه)", _from_ai, "gold", "sparkles"))
	body.add_child(UI.button("أو: إضافة صور من الجهاز", _add, "soft", "image"))
	thumbs = GridContainer.new()
	thumbs.columns = 4
	thumbs.add_theme_constant_override("h_separation", 8)
	thumbs.add_theme_constant_override("v_separation", 8)
	body.add_child(thumbs)
	spd_btn = UI.button("", func():
		speed = (speed + 1) % SPEEDS.size()
		_refresh(), "soft", "settings")
	body.add_child(spd_btn)
	pp_btn = UI.button("", func():
		pingpong = not pingpong
		_refresh(), "soft", "refresh-cw")
	body.add_child(pp_btn)
	body.add_child(UI.button("إنشاء الـ GIF", _make, "gold", "sparkles"))
	body.add_child(UI.button("مسح الكل", func():
		frames.clear()
		tex.clear()
		_refresh(), "ghost"))
	_refresh()

func _refresh() -> void:
	tstyle_btn.text = "نمط النص: " + TSTYLES[tstyle]
	aibtn.text = AFX[astyle]
	spd_btn.text = "السرعة: " + str(SPEEDS[speed][1])
	pp_btn.text = "ذهاب وإياب: " + ("مفعّل" if pingpong else "متوقف")
	for ch in thumbs.get_children():
		ch.queue_free()
	for i in tex.size():
		var b := TextureButton.new()
		b.texture_normal = tex[i]
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
		b.custom_minimum_size = Vector2(150, 150)
		var k := i
		b.pressed.connect(func():
			frames.remove_at(k)
			tex.remove_at(k)
			_refresh())
		thumbs.add_child(b)
	if tex.size() > 0:
		info.text = "%d صورة — اضغط على صورة لحذفها" % tex.size()
		prev.texture = tex[0]
	else:
		prev.texture = null
	_i = 0

func _process(d: float) -> void:
	if tex.size() < 2:
		return
	_t += d
	if _t >= float(SPEEDS[speed][0]):
		_t = 0.0
		if pingpong:
			if _i + _dir >= tex.size() or _i + _dir < 0:
				_dir = -_dir
			_i += _dir
		else:
			_i = (_i + 1) % tex.size()
		_i = clampi(_i, 0, tex.size() - 1)
		prev.texture = tex[_i]

func _add() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		UI.toast("غير مدعوم على هذا الجهاز")
		return
	DisplayServer.file_dialog_show("اختر صوراً", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILES,
		PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp;Images;image/*"]), func(ok: bool, paths: PackedStringArray, _f: int):
			if not ok:
				return
			for p in paths:
				if frames.size() >= 24:
					break
				var im := _load(FileAccess.get_file_as_bytes(p))
				if im != null:
					if maxi(im.get_width(), im.get_height()) > 512:
						var k := 512.0 / maxi(im.get_width(), im.get_height())
						im.resize(int(im.get_width() * k), int(im.get_height() * k), Image.INTERPOLATE_BILINEAR)
					frames.append(im)
					tex.append(ImageTexture.create_from_image(im))
			_refresh())

const PALETTE := [Color("#0b1020"), Color("#1b0f2e"), Color("#06241f"), Color("#2a1208")]

func _from_text() -> void:
	var t := txt.text.strip_edges()
	if t == "":
		UI.toast("اكتب نصاً أولاً")
		return
	if busy:
		return
	busy = true
	info.text = "جارٍ رسم الإطارات…"
	var vp := SubViewport.new()
	vp.size = Vector2i(256, 256)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bgc := ColorRect.new()
	bgc.color = PALETTE[randi() % PALETTE.size()]
	bgc.size = Vector2(256, 256)
	vp.add_child(bgc)
	var lb := Label.new()
	lb.theme = UI.theme
	lb.text = t
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.size = Vector2(232, 232)
	lb.position = Vector2(12, 12)
	var fs := clampi(int(70.0 - t.length() * 1.1), 28, 70)
	lb.add_theme_font_size_override("font_size", fs)
	lb.add_theme_color_override("font_color", Color.WHITE)
	vp.add_child(lb)
	frames.clear()
	tex.clear()
	var n := 14
	if tstyle == 0:
		n = clampi(t.length(), 6, 26) + 5
	elif tstyle == 3:
		var f: Font = lb.get_theme_font("font")
		lb.autowrap_mode = TextServer.AUTOWRAP_OFF
		lb.add_theme_font_size_override("font_size", 64)
		lb.size = Vector2(4000, 232)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		n = 22
	var tw := 0.0
	if tstyle == 3:
		tw = (lb.get_theme_font("font") as Font).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	for i in n:
		var k := float(i) / float(n)
		match tstyle:
			0:
				lb.visible_ratio = clampf(float(i + 1) / float(n - 4), 0.0, 1.0)
			1:
				lb.add_theme_color_override("font_color", Color.from_hsv(k, 0.55, 1.0))
				bgc.color = Color.from_hsv(fmod(k + 0.5, 1.0), 0.6, 0.18)
			2:
				lb.pivot_offset = lb.size / 2.0
				var sc := 0.85 + 0.25 * (0.5 + 0.5 * sin(k * TAU))
				lb.scale = Vector2(sc, sc)
			3:
				lb.position.x = 256.0 - k * (256.0 + tw)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		frames.append(vp.get_texture().get_image())
	vp.queue_free()
	for im in frames:
		tex.append(ImageTexture.create_from_image(im))
	busy = false
	speed = 1 if tstyle != 0 else 1
	_refresh()
	info.text = "تم توليد %d إطاراً — اضغط «إنشاء الـ GIF»" % frames.size()

func _from_ai() -> void:
	if busy:
		return
	var pr := txt.text.strip_edges()
	if pr.length() < 3:
		UI.toast("اكتب وصفاً للصورة أولاً (يفضّل بالإنجليزية)")
		return
	busy = true
	info.text = "الذكاء الاصطناعي يرسم… قد يستغرق حتى دقيقة 🎨"
	var r: Dictionary = await Api.call_api(HTTPClient.METHOD_POST, "/functions/v1/zeno-tools", {"action": "image", "text": pr})
	if not is_instance_valid(self):
		return
	busy = false
	if typeof(r.data) != TYPE_DICTIONARY or not r.data.has("b64"):
		info.text = str(r.data.get("text", "تعذّر توليد الصورة")) if typeof(r.data) == TYPE_DICTIONARY else "تعذّر توليد الصورة"
		return
	var im := _load(Marshalls.base64_to_raw(str(r.data.b64)))
	if im == null:
		info.text = "تعذّر قراءة الصورة"
		return
	var S := 256
	var W := 340
	im.convert(Image.FORMAT_RGBA8)
	var m: int = mini(im.get_width(), im.get_height())
	im = im.get_region(Rect2i((im.get_width() - m) / 2, (im.get_height() - m) / 2, m, m))
	im.resize(W, W, Image.INTERPOLATE_BILINEAR)
	frames.clear()
	tex.clear()
	var n := 14
	for i in n:
		var k := float(i) / float(n)
		var z := 1.0
		var ox := 0.0
		var oy := 0.0
		match astyle:
			0:
				z = 1.0 + 0.35 * sin(k * PI)
			1:
				z = 1.12
				ox = sin(k * TAU * 3.0) * 14.0
				oy = cos(k * TAU * 4.0) * 10.0
			2:
				z = 1.12 + 0.12 * sin(k * TAU)
			3:
				z = 1.3
				ox = (k - 0.5) * 2.0 * 0.3 * float(W) * 0.5
		var cs: int = int(float(W) / z)
		var x: int = clampi(int((W - cs) / 2.0 + ox), 0, W - cs)
		var y: int = clampi(int((W - cs) / 2.0 + oy), 0, W - cs)
		var f := im.get_region(Rect2i(x, y, cs, cs))
		f.resize(S, S, Image.INTERPOLATE_BILINEAR)
		frames.append(f)
		tex.append(ImageTexture.create_from_image(f))
	speed = 0
	pingpong = astyle != 1 and astyle != 2
	_refresh()
	info.text = "تم! اضغط «إنشاء الـ GIF» أو غيّر نوع الحركة وأعد التوليد"

func _load(b: PackedByteArray) -> Image:
	if b.size() < 8:
		return null
	var im := Image.new()
	var e := ERR_FILE_UNRECOGNIZED
	if b[0] == 0x89:
		e = im.load_png_from_buffer(b)
	elif b[0] == 0xFF:
		e = im.load_jpg_from_buffer(b)
	elif b.slice(0, 4).get_string_from_ascii() == "RIFF":
		e = im.load_webp_from_buffer(b)
	return im if e == OK else null

func _make() -> void:
	if busy:
		return
	if frames.size() < 2:
		UI.toast("أضف صورتين على الأقل")
		return
	busy = true
	info.text = "جارٍ الإنشاء… قد يستغرق بضع ثوانٍ"
	var src: Array = frames.duplicate()
	if pingpong and src.size() > 2:
		for i in range(src.size() - 2, 0, -1):
			src.append(frames[i])
	var delay := int(float(SPEEDS[speed][0]) * 100.0)
	var out := [PackedByteArray()]
	var th := Thread.new()
	th.start(func(): out[0] = GifEnc.encode(src, delay, true, 256))
	while th.is_alive():
		await get_tree().process_frame
		if not is_instance_valid(self):
			th.wait_to_finish()
			return
	th.wait_to_finish()
	busy = false
	var gif: PackedByteArray = out[0]
	if gif.is_empty():
		UI.toast("تعذر الإنشاء")
		return
	info.text = "تم! حجم الملف %d كيلوبايت" % (gif.size() / 1024)
	var opts := []
	if can_send:
		opts.append({"text": "إرسال في هذه المحادثة", "icon": "send", "cb": func():
			send_gif.emit(gif)
			queue_free()})
	opts.append_array([
		{"text": "حفظ في المعرض", "icon": "download", "cb": func(): _save(gif)},
		{"text": "اجعله شاشة التحميل", "icon": "sparkles", "cb": func():
			_write("user://loader.gif", gif)
			UI.loader_reset()
			UI.toast("تم تعيينه كشاشة تحميل")},
		{"text": "اجعله حركة شاشة الدخول", "icon": "image", "cb": func():
			_write("user://login.gif", gif)
			UI.toast("تم تعيينه لشاشة الدخول")}])
	UI.sheet("GIF جاهز ✨", opts)

func _write(path: String, b: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(b)
		f.close()

func _save(b: PackedByteArray) -> void:
	var base := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if base == "":
		base = "user://"
	var dir := base.path_join("ZenoChat")
	DirAccess.make_dir_recursive_absolute(dir)
	var file := dir.path_join("ZenoChat_%d.gif" % int(Time.get_unix_time_from_system()))
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f == null:
		UI.toast("تعذر الحفظ، تحقق من إذن التخزين")
		return
	f.store_buffer(b)
	f.close()
	UI.toast("تم الحفظ في المعرض (Pictures/ZenoChat)")
