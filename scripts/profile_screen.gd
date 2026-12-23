extends Control
const KScroll := preload("res://scripts/kscroll.gd")
## ملفي الشخصي: صورتي واسمي وتسجيل الخروج

const Photo := preload("res://scripts/photo.gd")

signal closed
signal logged_out
signal open_bots
signal open_dev

var name_edit: LineEdit
var bio_edit: LineEdit
var avatar: UI.Avatar
var save_btn: Button
var photo: Node
var new_jpg := PackedByteArray()
var busy := false

func _ready() -> void:
	photo = Photo.new()
	add_child(photo)
	photo.picked.connect(_on_picked)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)

	var head_bg := UI.header_bar()
	col.add_child(head_bg)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head_bg.add_child(head)
	head.add_child(UI.icon_button("arrow-left", back))
	var t := UI.label("الإعدادات", 30, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)

	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 36)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 40)
	scroll.add_child(pad)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 20)
	pad.add_child(inner)

	# الصورة الكبيرة: اضغط عليها لاختيار صورة من الجهاز
	var center := CenterContainer.new()
	inner.add_child(center)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(220, 220)
	center.add_child(holder)
	avatar = UI.avatar(Api.me, 220)
	holder.add_child(avatar)
	var tap := Button.new()
	tap.size = Vector2(220, 220)
	for s in ["normal", "hover", "pressed", "focus"]:
		tap.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	tap.pressed.connect(photo.pick)
	holder.add_child(tap)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UI.box(UI.GOLD, 36, UI.BG, 5))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cam := TextureRect.new()
	cam.texture = UI.icon("camera")
	cam.custom_minimum_size = Vector2(40, 40)
	cam.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cam.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cam.modulate = UI.INK
	cam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(cam)
	badge.position = Vector2(2, 150)
	holder.add_child(badge)

	var hint := UI.label("اضغط على الصورة لاختيار صورتك من الجهاز", 21, UI.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(hint)

	var badge_row := UI.name_row(str(Api.me.get("display_name", "")), 34, bool(Api.me.get("verified", false)), Api.is_dev(), UI.TEXT, true)
	badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_child(badge_row)
	var user := UI.label("@" + str(Api.me.get("username", "")) + ("  ·  مطوّر" if Api.is_dev() else ""), 24, UI.MUTED)
	user.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(user)

	name_edit = UI.field("اسمك")
	name_edit.text = str(Api.me.get("display_name", ""))
	name_edit.max_length = 30
	inner.add_child(name_edit)

	bio_edit = UI.field("نبذة عنك (اختياري)")
	bio_edit.text = str(Api.me.get("bio", "")) if Api.me.get("bio") != null else ""
	bio_edit.max_length = 200
	inner.add_child(bio_edit)

	save_btn = UI.button("حفظ التغييرات", _save, "gold", "check")
	save_btn.custom_minimum_size.y = 84
	inner.add_child(save_btn)
	if Api.is_dev():
		var d := UI.button("لوحة المطوّر", func(): open_dev.emit(), "soft", "shield-check")
		for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			d.add_theme_color_override(k, UI.DEV)
		inner.add_child(d)
	if not bool(Api.me.get("is_bot", false)):
		inner.add_child(UI.button("بوتاتي", func(): open_bots.emit(), "soft", "bot"))
	inner.add_child(UI.button("رمز استرداد الحساب", func(): AccountFlow.make_code(self), "soft", "shield-check"))
	inner.add_child(UI.button("البريد الإلكتروني واستعادة الحساب", func(): AccountFlow.link_email(self), "soft", "link"))
	inner.add_child(UI.button("المظهر والإشعارات", _look_menu, "soft", "settings"))
	inner.add_child(UI.button("تسجيل الخروج", _logout, "soft", "log-out"))

func back() -> void:
	closed.emit()

func _on_picked(jpg: PackedByteArray, preview: Image) -> void:
	new_jpg = jpg
	avatar.set_texture(ImageTexture.create_from_image(preview))

func _save() -> void:
	if busy:
		return
	var nm := name_edit.text.strip_edges()
	if nm == "":
		UI.toast("اكتب اسمك")
		return
	busy = true
	save_btn.disabled = true
	save_btn.text = "جارٍ الحفظ..."
	var err := ""
	if nm != str(Api.me.get("display_name", "")):
		if not await Api.update_name(nm):
			err = "تعذر حفظ الاسم"
	var bio := bio_edit.text.strip_edges()
	if err == "" and bio != (str(Api.me.get("bio", "")) if Api.me.get("bio") != null else ""):
		if not await Api.update_bio(bio):
			err = "تعذر حفظ النبذة"
	if err == "" and not new_jpg.is_empty():
		err = await Api.upload_avatar(new_jpg)
	busy = false
	if not is_inside_tree():
		return
	save_btn.disabled = false
	save_btn.text = "حفظ التغييرات"
	if err == "":
		closed.emit()
	else:
		UI.toast(err)

var bg_photo: Node

func _look_menu() -> void:
	var snd := bool(UI.pref("sound", true))
	var vib := bool(UI.pref("vibrate", true))
	UI.sheet("المظهر والإشعارات", [
		{"text": "الثيم (الألوان)", "icon": "settings", "cb": _theme_menu},
		{"text": "خلفية من المعرض", "icon": "image", "cb": _pick_bg},
		{"text": "إزالة الخلفية المخصصة", "icon": "trash-2", "cb": func():
			get_tree().current_scene.clear_bg()
			UI.toast("تمت إزالة الخلفية")},
		{"text": "صوت الإشعارات: " + ("مفعّل" if snd else "معطّل"), "icon": "bell", "cb": func():
			UI.set_pref("sound", not snd)
			_look_menu()},
		{"text": "الاهتزاز: " + ("مفعّل" if vib else "معطّل"), "icon": "bell", "cb": func():
			UI.set_pref("vibrate", not vib)
			_look_menu()}])

func _theme_menu() -> void:
	var items := []
	var cur := str(UI.pref("theme", "ocean"))
	for k in UI.THEME_NAMES.keys():
		var key: String = k
		items.append({"text": UI.THEME_NAMES[k] + ("  ✓" if key == cur else ""), "icon": "palette", "cb": func():
			UI.apply_theme(key)
			get_tree().reload_current_scene()})
	UI.sheet("اختر الثيم", items)

func _pick_bg() -> void:
	if bg_photo == null:
		bg_photo = Photo.new()
		bg_photo.mode = "media"
		add_child(bg_photo)
		bg_photo.picked.connect(func(_jpg: PackedByteArray, img: Image):
			get_tree().current_scene.set_bg_image(img)
			UI.toast("تم تغيير الخلفية"))
	bg_photo.pick()

func _logout() -> void:
	Api.logout()
	logged_out.emit()
