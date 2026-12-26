extends Control
## عارض ملفات ZenoChat: نصوص/أكواد، صور، وأرشيفات zip — بلا تطبيق خارجي
const TEXT_EXT := ["txt", "md", "json", "csv", "gd", "tscn", "godot", "js", "mjs", "ts", "py", "html", "css", "xml", "yml", "yaml", "cfg", "ini", "log", "sh", "tres", "gdshader"]
const IMG_EXT := ["png", "jpg", "jpeg", "webp", "bmp"]

var path := ""            # مسار على القرص
var title_text := ""
var mem_bytes := PackedByteArray()  # محتوى من داخل zip
var box: VBoxContainer
var body: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color("0a1428")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 18)
	m.add_theme_constant_override("margin_top", 56)
	add_child(m)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	m.add_child(box)
	var name := title_text if title_text != "" else path.get_file()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	var back := UI.button("", queue_free, "ghost", "x")
	hb.add_child(back)
	var t := UI.label(name, 24, UI.TEXT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hb.add_child(t)
	box.add_child(hb)
	var bytes := mem_bytes if not mem_bytes.is_empty() else FileAccess.get_file_as_bytes(path)
	var ext := name.get_extension().to_lower()
	if ext == "zip":
		_zip(bytes, name)
	elif ext in IMG_EXT:
		_image(bytes, ext)
	elif ext in TEXT_EXT or _looks_text(bytes):
		_text(bytes.get_string_from_utf8())
	else:
		_info("نوع غير معروف — %d بايت" % bytes.size())

func _looks_text(b: PackedByteArray) -> bool:
	for i in mini(b.size(), 400):
		if b[i] == 0:
			return false
	return b.size() > 0

func _scroll() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 6
	box.add_child(sc)
	return sc

func _info(t: String) -> void:
	var l := UI.label(t, 24, UI.MUTED)
	box.add_child(l)

func _text(t: String) -> void:
	var tb := UI.button("نسخ", func(): pass, "soft", "copy")
	tb.pressed.connect(func():
		DisplayServer.clipboard_set(t)
		UI.toast("تم النسخ"))
	box.add_child(tb)
	var sc := _scroll()
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("0d1117")
	sb.border_color = Color(1, 1, 1, 0.18)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(14)
	pc.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = t.substr(0, 60000)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text_direction = Control.TEXT_DIRECTION_LTR
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_font_override("font", UI.font_mono)
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color("e6edf3"))
	pc.add_child(l)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.scroll_deadzone = 6
	sc.add_child(pc)

func _image(bytes: PackedByteArray, ext: String) -> void:
	var img := Image.new()
	var err := OK
	match ext:
		"png": err = img.load_png_from_buffer(bytes)
		"webp": err = img.load_webp_from_buffer(bytes)
		"bmp": err = img.load_bmp_from_buffer(bytes)
		_: err = img.load_jpg_from_buffer(bytes)
	if err != OK:
		_info("تعذر عرض الصورة")
		return
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tr)

func _zip(bytes: PackedByteArray, name: String) -> void:
	var tmp := "user://_view.zip"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	var zr := ZIPReader.new()
	if zr.open(tmp) != OK:
		_info("تعذر فتح الأرشيف")
		return
	var files: PackedStringArray = zr.get_files()
	_info("%d ملف — اضغط ملفاً لعرضه" % files.size())
	var ex := UI.button("استخراج الكل", func(): pass, "gold", "folder")
	box.add_child(ex)
	var st := UI.label("", 22, UI.GOLD)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(st)
	ex.pressed.connect(func():
		st.text = "جارٍ الاستخراج…"
		await get_tree().process_frame
		var cnt := _extract(zr, files, name.get_basename())
		st.text = ("✓ تم استخراج %d ملف إلى مجلد ZenoChat — افتحها من «التنزيلات» في القائمة" % cnt) if cnt > 0 else "✗ تعذر الاستخراج")
	var sc := _scroll()
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	for fp in files:
		if fp.ends_with("/"):
			continue
		var p: String = fp
		var b := Button.new()
		b.text = p
		b.icon = UI.icon("file-text")
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 34)
		b.add_theme_constant_override("h_separation", 12)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size = Vector2(0, 76)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(func():
			var s: Control = (load("res://scripts/file_viewer_screen.gd") as GDScript).new()
			s.title_text = p
			s.mem_bytes = zr.read_file(p)
			s.set_anchors_preset(Control.PRESET_FULL_RECT)
			get_parent().add_child(s))
		list.add_child(b)

func _extract(zr: ZIPReader, files: PackedStringArray, folder: String) -> int:
	folder = folder.replace("/", "_")
	for d in Api.downloads_dirs():
		var root: String = str(d).path_join(folder)
		var n := 0
		var ok := true
		for fp in files:
			if fp.ends_with("/") or ".." in fp:
				continue
			var dst: String = root.path_join(fp)
			DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
			var f := FileAccess.open(dst, FileAccess.WRITE)
			if f == null:
				ok = false
				break
			f.store_buffer(zr.read_file(fp))
			f.close()
			n += 1
		if ok and n > 0:
			return n
	return 0
