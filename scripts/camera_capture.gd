class_name CameraCapture
extends Control
## كاميرا داخل التطبيق: معاينة، التقاط، ثم إرسال أو إعادة

signal captured(img: Image)
signal cancelled

var feed: CameraFeed
var tex: CameraTexture
var view: TextureRect
var shot: Image
var status: Label
var bar: HBoxContainer
var front := false
var waited := 0.0

func _ready() -> void:
	theme = UI.theme
	z_index = 210
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	view = TextureRect.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.offset_top = 120
	view.offset_bottom = -300
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(view)
	status = UI.label("جارٍ تشغيل الكاميرا…", 26, UI.MUTED)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.set_anchors_preset(Control.PRESET_CENTER)
	add_child(status)
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 40
	top.offset_left = 24
	top.offset_right = -24
	top.add_child(UI.icon_button("x", func(): _close()))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(UI.icon_button("refresh-cw", func(): front = not front; _start()))
	add_child(top)
	bar = HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -260
	bar.offset_bottom = -80
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 40)
	add_child(bar)
	_shutter_ui()
	if OS.get_name() == "Android" and not "android.permission.CAMERA" in OS.get_granted_permissions():
		OS.request_permissions()
		await get_tree().on_request_permissions_result
	CameraServer.monitoring_feeds = true
	_start()

func _shutter_ui() -> void:
	for c in bar.get_children():
		c.queue_free()
	var b := Button.new()
	b.custom_minimum_size = Vector2(150, 150)
	for s in ["normal", "hover", "pressed", "focus"]:
		var st := UI.box(Color.WHITE, 75, Color(1, 1, 1, 0.35), 10)
		b.add_theme_stylebox_override(s, st)
	b.pressed.connect(_shoot)
	bar.add_child(b)

func _confirm_ui() -> void:
	for c in bar.get_children():
		c.queue_free()
	bar.add_child(UI.button("إعادة", func(): shot = null; view.texture = tex; _shutter_ui(), "soft", "refresh-cw"))
	bar.add_child(UI.button("إرسال", func(): captured.emit(shot); queue_free(), "gold", "check"))

func _start() -> void:
	if feed != null:
		feed.feed_is_active = false
	feed = null
	var want := CameraFeed.FEED_FRONT if front else CameraFeed.FEED_BACK
	var t := 0.0
	while t < 4.0:
		for f in CameraServer.feeds():
			if f.get_position() == want:
				feed = f
		if feed == null and not CameraServer.feeds().is_empty() and t > 1.5:
			feed = CameraServer.feeds()[0]
		if feed != null:
			break
		await get_tree().create_timer(0.25).timeout
		t += 0.25
		if not is_inside_tree():
			return
	if feed == null:
		status.text = "لا توجد كاميرا متاحة أو لم يُسمح بالوصول"
		return
	feed.feed_is_active = true
	tex = CameraTexture.new()
	tex.camera_feed_id = feed.get_id()
	tex.which_feed = CameraServer.FEED_RGBA_IMAGE
	view.texture = tex
	status.text = ""

func _shoot() -> void:
	if tex == null:
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		UI.toast("تعذر التقاط الصورة")
		return
	img.convert(Image.FORMAT_RGB8)
	# مستشعر الكاميرا أفقي عادةً بينما الشاشة عمودية
	if img.get_width() > img.get_height():
		img.rotate_90(COUNTERCLOCKWISE if front else CLOCKWISE)
	if front:
		img.flip_x()
	shot = img
	view.texture = ImageTexture.create_from_image(img)
	_confirm_ui()

func _close() -> void:
	cancelled.emit()
	queue_free()

func _exit_tree() -> void:
	if feed != null:
		feed.feed_is_active = false
