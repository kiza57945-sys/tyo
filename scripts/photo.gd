extends Node
## اختيار صورة من الجهاز وتجهيزها: تصحيح الاتجاه، قص مربع من الوسط، تصغير، ضغط JPEG

signal picked(jpg: PackedByteArray, preview: Image)

const SIDE := 384
const MAX_BYTES := 15 * 1024 * 1024
const MEDIA_SIDE := 1280

## "avatar": قص مربع صغير. "media": صورة محادثة بنسبتها الأصلية (حتى 1280 بكسل)
var mode := "avatar"

func pick() -> void:
	# الأجهزة الضعيفة (ذاكرة أقل من 4GB): منتقي النظام مباشرة، فالمعرض المخصص يحمّل مصغّرات كثيرة وقد يُغلق التطبيق
	var mem_mb := int(OS.get_memory_info().get("physical", 0)) / 1048576
	var weak := mem_mb > 0 and mem_mb < 4096
	if OS.get_name() == "Android" and not weak and await _open_gallery():
		return
	_pick_dialog()

func _open_gallery() -> bool:
	var granted := OS.get_granted_permissions()
	if not ("android.permission.READ_MEDIA_IMAGES" in granted or "android.permission.READ_EXTERNAL_STORAGE" in granted):
		OS.request_permissions()
		var t := get_tree().create_timer(10.0)
		var fin := [false]
		get_tree().on_request_permissions_result.connect(func(_p, _g): fin[0] = true, CONNECT_ONE_SHOT)
		while not fin[0] and t.time_left > 0.0:
			await get_tree().process_frame
		granted = OS.get_granted_permissions()
		if not ("android.permission.READ_MEDIA_IMAGES" in granted or "android.permission.READ_EXTERNAL_STORAGE" in granted):
			UI.toast("لم يُمنح إذن الصور — سنفتح منتقي الملفات. (أو فعّل الإذن: إعدادات الهاتف ← التطبيقات ← ZenoChat ← الأذونات)")
			return false
	var g := GalleryPicker.new()
	g.picked.connect(func(path: String): _load.call_deferred(path))
	g.open_files.connect(_pick_dialog)
	get_tree().root.add_child(g)
	return true

func _pick_dialog() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		UI.toast("منتقي الصور غير مدعوم في هذه النسخة — ثبّت آخر APK من صفحة التحميل")
		return
	var err := DisplayServer.file_dialog_show("اختر صورتك" if mode == "avatar" else "اختر صورة للإرسال", "", "", false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		PackedStringArray(["*.jpg,*.jpeg,*.png,*.webp;صور;image/*"]), _on_dialog)
	if err != OK:
		UI.toast("تعذر فتح معرض الصور (رمز %d). ثبّت آخر APK وفعّل إذن الصور." % err)

func _on_dialog(ok: bool, paths: PackedStringArray, _filter: int) -> void:
	if ok and not paths.is_empty():
		_load.call_deferred(paths[0])

func _load(path: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(path)
	var res := prepare(bytes) if mode == "avatar" else prepare_media(bytes)
	if res.is_empty():
		UI.toast("تعذر قراءة هذه الصورة، جرّب صورة أخرى")
		return
	picked.emit(res.jpg, res.image)

## يرجع {jpg, image} أو {} عند الفشل
static func prepare(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 12 or bytes.size() > MAX_BYTES:
		return {}
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	var orientation := 1
	if bytes[0] == 0xFF and bytes[1] == 0xD8:
		err = img.load_jpg_from_buffer(bytes)
		orientation = _exif_orientation(bytes)
	elif bytes[0] == 0x89 and bytes[1] == 0x50:
		err = img.load_png_from_buffer(bytes)
	elif bytes[0] == 0x52 and bytes[1] == 0x49:
		err = img.load_webp_from_buffer(bytes)
	if err != OK or img.is_empty():
		return {}
	_flatten(img)
	_apply_orientation(img, orientation)
	var side := mini(img.get_width(), img.get_height())
	img = img.get_region(Rect2i((img.get_width() - side) / 2, (img.get_height() - side) / 2, side, side))
	if side != SIDE:
		img.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)
	return {"jpg": img.save_jpg_to_buffer(0.85), "image": img}

## صورة للمحادثة: تصحيح الاتجاه وتصغير الضلع الأطول إلى 1280 ثم JPEG. يرجع {jpg, image} أو {}
static func prepare_media(bytes: PackedByteArray) -> Dictionary:
	var img := _decode(bytes)
	if img == null:
		return {}
	var longest := maxi(img.get_width(), img.get_height())
	var side := 900 if Api.slow() else MEDIA_SIDE
	if longest > side:
		var k := float(side) / float(longest)
		img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var q := 0.68 if Api.slow() else 0.85
	var jpg := img.save_jpg_to_buffer(q)
	while jpg.size() > 4_500_000 and q > 0.4:
		q -= 0.15
		jpg = img.save_jpg_to_buffer(q)
	if jpg.size() > 4_900_000:
		return {}
	return {"jpg": jpg, "image": img}

static func _decode(bytes: PackedByteArray) -> Image:
	if bytes.size() < 12 or bytes.size() > MAX_BYTES:
		return null
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	var orientation := 1
	if bytes[0] == 0xFF and bytes[1] == 0xD8:
		err = img.load_jpg_from_buffer(bytes)
		orientation = _exif_orientation(bytes)
	elif bytes[0] == 0x89 and bytes[1] == 0x50:
		err = img.load_png_from_buffer(bytes)
	elif bytes[0] == 0x52 and bytes[1] == 0x49:
		err = img.load_webp_from_buffer(bytes)
	if err != OK or img.is_empty():
		return null
	_flatten(img)
	_apply_orientation(img, orientation)
	return img

## الصور الشفافة (PNG/WebP): نضعها على خلفية بيضاء بدل أن تصير سوداء أو شفافة
static func _flatten(img: Image) -> void:
	if img.detect_alpha() != Image.ALPHA_NONE:
		img.convert(Image.FORMAT_RGBA8)
		var bg := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
		bg.fill(Color.WHITE)
		bg.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
		img.copy_from(bg)
	img.convert(Image.FORMAT_RGB8)

static func _apply_orientation(img: Image, o: int) -> void:
	match o:
		2: img.flip_x()
		3: img.rotate_180()
		4: img.flip_y()
		5:
			img.rotate_90(CLOCKWISE)
			img.flip_x()
		6: img.rotate_90(CLOCKWISE)
		7:
			img.rotate_90(COUNTERCLOCKWISE)
			img.flip_x()
		8: img.rotate_90(COUNTERCLOCKWISE)

## يقرأ وسم الاتجاه (EXIF) من صورة JPEG. يرجع 1 إن لم يوجد
static func _exif_orientation(b: PackedByteArray) -> int:
	var i := 2
	while i + 4 < b.size():
		if b[i] != 0xFF:
			return 1
		var marker := b[i + 1]
		if marker == 0xDA or marker == 0xD9:
			return 1
		var len := (b[i + 2] << 8) | b[i + 3]
		if marker == 0xE1 and i + 10 < b.size() and b[i + 4] == 0x45 and b[i + 5] == 0x78:
			var t := i + 10 # بداية ترويسة TIFF
			if t + 8 > b.size():
				return 1
			var little := b[t] == 0x49
			var rd16 := func(at: int) -> int:
				if at + 2 > b.size():
					return 0
				return (b[at] | (b[at + 1] << 8)) if little else ((b[at] << 8) | b[at + 1])
			var rd32 := func(at: int) -> int:
				if at + 4 > b.size():
					return 0
				if little:
					return b[at] | (b[at + 1] << 8) | (b[at + 2] << 16) | (b[at + 3] << 24)
				return (b[at] << 24) | (b[at + 1] << 16) | (b[at + 2] << 8) | b[at + 3]
			var ifd: int = t + rd32.call(t + 4)
			var count: int = rd16.call(ifd)
			for k in mini(count, 64):
				var e := ifd + 2 + k * 12
				if rd16.call(e) == 0x0112:
					var v: int = rd16.call(e + 8)
					return v if v >= 1 and v <= 8 else 1
			return 1
		i += 2 + len
	return 1
