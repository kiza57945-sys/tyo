class_name GalleryPicker
extends Control
## معرض صور داخل التطبيق (بدل مدير الملفات): يقرأ مجلدات الكاميرا والصور ويعرضها شبكة مصغّرة

signal picked(path: String)
signal cancelled
signal open_files

const DIRS := ["/storage/emulated/0/DCIM/Camera", "/storage/emulated/0/DCIM", "/storage/emulated/0/Pictures", "/storage/emulated/0/Pictures/Screenshots",
	"/storage/emulated/0/DCIM/Screenshots", "/storage/emulated/0/Download", "/storage/emulated/0/WhatsApp/Media/WhatsApp Images"]
const THUMB := 230
const Photo := preload("res://scripts/photo.gd")
const KScroll := preload("res://scripts/kscroll.gd")

var files: Array = []   # {path, time}
var grid: GridContainer
var scroll: ScrollContainer
var loaded := 0
var empty_label: Label
var view: Array = []   # الملفات المعروضة حسب الألبوم المختار
var albums: Dictionary = {}
var chips: HBoxContainer
var album := ""

func _ready() -> void:
	theme = UI.theme
	z_index = 210
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	var hb := UI.header_bar()
	col.add_child(hb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	hb.add_child(head)
	head.add_child(UI.icon_button("x", func(): cancelled.emit(); queue_free()))
	var t := UI.label("المعرض", 30, UI.TEXT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UI.icon_button("folder", func(): open_files.emit(); queue_free()))
	var chip_scroll := ScrollContainer.new()
	chip_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chip_scroll.custom_minimum_size.y = 84
	col.add_child(chip_scroll)
	chips = HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	chip_scroll.add_child(chips)
	scroll = KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)
	empty_label = UI.label("جارٍ تحميل الصور…", 26, UI.MUTED)
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_label.set_anchors_preset(Control.PRESET_CENTER)
	add_child(empty_label)
	_scan()
	scroll.get_v_scroll_bar().value_changed.connect(func(_v): _more())

func _scan() -> void:
	var seen := {}
	var dirs: Array = DIRS.duplicate()
	for root in ["/storage/emulated/0/DCIM", "/storage/emulated/0/Pictures", "/storage/emulated/0/Download", "/sdcard/DCIM", "/sdcard/Pictures"]:
		var rd := DirAccess.open(root)
		if rd != null:
			for sub_dir in rd.get_directories():
				dirs.append(root + "/" + sub_dir)
	for d in dirs:
		var da := DirAccess.open(d)
		if da == null:
			continue
		for f in da.get_files():
			var ext := f.get_extension().to_lower()
			if ext in ["jpg", "jpeg", "png", "webp"] and not f.begins_with("."):
				var p: String = d + "/" + f
				if not seen.has(p):
					seen[p] = true
					files.append({"path": p, "time": FileAccess.get_modified_time(p), "dir": d.get_file()})
					albums[d.get_file()] = int(albums.get(d.get_file(), 0)) + 1
	files.sort_custom(func(a, b): return a.time > b.time)
	if files.is_empty():
		# لا نترك المستخدم أمام شاشة فارغة: ننتقل مباشرة لمنتقي الملفات في النظام
		open_files.emit()
		queue_free()
		return
	empty_label.queue_free()
	_build_chips()
	_apply_album("")

func _build_chips() -> void:
	var names: Array = [""]
	var keys: Array = albums.keys()
	keys.sort_custom(func(a, b): return int(albums[a]) > int(albums[b]))
	names.append_array(keys)
	for n in names:
		var nm: String = n
		var b := UI.button("الكل (%d)" % files.size() if nm == "" else "%s (%d)" % [nm, int(albums[nm])], func(): _apply_album(nm), "soft")
		b.set_meta("album", nm)
		chips.add_child(b)

func _apply_album(a: String) -> void:
	album = a
	for b in chips.get_children():
		var on: bool = str(b.get_meta("album")) == a
		var sb := UI.box(UI.GOLD if on else UI.CARD, 22)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
	view = files if a == "" else files.filter(func(f): return f.dir == a)
	for c in grid.get_children():
		c.queue_free()
	loaded = 0
	scroll.scroll_vertical = 0
	_more()

func _more() -> void:
	if loaded >= view.size():
		return
	var bar := scroll.get_v_scroll_bar()
	if loaded > 0 and bar.value < bar.max_value - scroll.size.y - 600:
		return
	var end := mini(loaded + 24, view.size())
	var start := loaded
	loaded = end
	for i in range(start, end):
		var cell := Button.new()
		cell.custom_minimum_size = Vector2(THUMB, THUMB)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.clip_contents = true
		for st in ["normal", "hover", "pressed", "focus"]:
			cell.add_theme_stylebox_override(st, UI.box(UI.CARD, 6))
		var p: String = view[i].path
		cell.pressed.connect(func(): picked.emit(p); queue_free())
		grid.add_child(cell)
		_thumb(cell, p)

func _thumb(cell: Button, path: String) -> void:
	await get_tree().process_frame
	if not is_instance_valid(cell):
		return
	var img: Image = Photo._decode(FileAccess.get_file_as_bytes(path))
	if img == null or img.is_empty():
		cell.text = "🖼"
		return
	var s := float(THUMB) / float(mini(img.get_width(), img.get_height()))
	img.resize(maxi(1, int(img.get_width() * s)), maxi(1, int(img.get_height() * s)), Image.INTERPOLATE_BILINEAR)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(tr)
