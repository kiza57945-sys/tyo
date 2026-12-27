extends Node
## التصميم الموحد لتطبيق ZenoChat: أزرق ليلي مع تدرجات سماوية، أيقونات Lucide
## ملاحظة: الثابت GOLD هو لون التمييز الأساسي (أزرق الآن) وبقي اسمه القديم حتى لا تتغير بقية الشاشات.

var BG := Color("0a1428")
var BG2 := Color("0d2457")
var PANEL := Color("0f1c36")
var CARD := Color("142547")
var CARD2 := Color("1b3260")
var LINE := Color("21386a")
var GOLD := Color("2f8cff")
var GOLD_DARK := Color("1d6fd6")
var CYAN := Color("27c4f5")
const DEV := Color("f0b840")
const INK := Color("ffffff")
const TEXT := Color("eef3ff")
const MUTED := Color("8da2c8")
const DANGER := Color("ff5d6c")

# ألوان الحروف الأولى عند غياب الصورة (تُختار بثبات من اسم المستخدم)
const TONES := ["2f8cff", "27c4f5", "7c6cf0", "e0607e", "3aa981", "f0883e", "b05fd6", "4f8ea8"]

var theme: Theme
var font: Font = preload("res://fonts/ui.ttf")
var font_black: Font = preload("res://fonts/ui_black.ttf")
var _tj0: FontFile
var _tjb0: FontFile
var font_italic: Font
var font_mono: Font
var symbols: FontFile = preload("res://fonts/main.ttf")
var _flipped := {}

const THEMES := {
	"ocean": {"BG": "0a1428", "BG2": "0d2457", "PANEL": "0f1c36", "CARD": "142547", "CARD2": "1b3260", "LINE": "21386a", "GOLD": "2f8cff", "GOLD_DARK": "1d6fd6", "CYAN": "27c4f5"},
	"violet": {"BG": "140a28", "BG2": "2a1457", "PANEL": "1c0f36", "CARD": "281447", "CARD2": "3a1b60", "LINE": "4a216a", "GOLD": "9b5cff", "GOLD_DARK": "7a3fe0", "CYAN": "d46cf5"},
	"emerald": {"BG": "07180f", "BG2": "0b3a24", "PANEL": "0e2418", "CARD": "12331f", "CARD2": "1a4a2e", "LINE": "1f5a38", "GOLD": "22c55e", "GOLD_DARK": "15a047", "CYAN": "2dd4bf"},
	"sunset": {"BG": "1c0d08", "BG2": "4a1d0c", "PANEL": "2a140c", "CARD": "3a1c10", "CARD2": "522917", "LINE": "663219", "GOLD": "ff7a2f", "GOLD_DARK": "e05f16", "CYAN": "ffb020"},
	"rose": {"BG": "1c0a14", "BG2": "4a0f2e", "PANEL": "2a0f1f", "CARD": "3a1429", "CARD2": "521c3a", "LINE": "6a2548", "GOLD": "f0508c", "GOLD_DARK": "d03070", "CYAN": "ff8fb8"},
	"amoled": {"BG": "000000", "BG2": "0a0a12", "PANEL": "0b0b10", "CARD": "14141c", "CARD2": "1e1e2a", "LINE": "2a2a3a", "GOLD": "2f8cff", "GOLD_DARK": "1d6fd6", "CYAN": "27c4f5"}}
const THEME_NAMES := {"ocean": "أزرق المحيط", "violet": "بنفسجي", "emerald": "زمردي", "sunset": "غروب", "rose": "وردي", "amoled": "أسود AMOLED"}
const PREFS := "user://prefs.cfg"

func pref(key: String, default = null):
	var cf := ConfigFile.new()
	if cf.load(PREFS) != OK:
		return default
	return cf.get_value("p", key, default)

func set_pref(key: String, value) -> void:
	var cf := ConfigFile.new()
	cf.load(PREFS)
	cf.set_value("p", key, value)
	cf.save(PREFS)

func _apply_colors(name: String) -> void:
	var t: Dictionary = THEMES.get(name, THEMES.ocean)
	BG = Color(t.BG)
	BG2 = Color(t.BG2)
	PANEL = Color(t.PANEL)
	CARD = Color(t.CARD)
	CARD2 = Color(t.CARD2)
	LINE = Color(t.LINE)
	GOLD = Color(t.GOLD)
	GOLD_DARK = Color(t.GOLD_DARK)
	CYAN = Color(t.CYAN)

## يغيّر الثيم ويحفظه. على المستدعي إعادة تحميل المشهد بعدها
func apply_theme(name: String) -> void:
	set_pref("theme", name)
	_apply_colors(name)
	_build_theme()

const FONT_NAMES := {"wa": "عادي", "cairo": "القاهرة", "almarai": "المراعي", "readex": "ريدكس", "naskh": "نسخ كلاسيكي", "amiri": "مخطوطة", "tajawal": "تجوال (القديم)"}
const FONT_ORDER := ["wa", "cairo", "almarai", "readex", "naskh", "amiri", "tajawal"]
var F_NOTO_R: FontFile = _fl("res://fonts/f/noto_r.ttf")
var F_NOTO_B: FontFile = _fl("res://fonts/f/noto_b.ttf")
var F_ROBOTO_R: FontFile = _fl("res://fonts/f/roboto_r.ttf")
var F_ROBOTO_B: FontFile = _fl("res://fonts/f/roboto_b.ttf")
var F_CAIRO_R: FontFile = _fl("res://fonts/f/cairo_r.ttf")
var F_CAIRO_B: FontFile = _fl("res://fonts/f/cairo_b.ttf")
var F_ALMARAI_R: FontFile = _fl("res://fonts/f/almarai_r.ttf")
var F_ALMARAI_B: FontFile = _fl("res://fonts/f/almarai_b.ttf")
var F_READEX_R: FontFile = _fl("res://fonts/f/readex_r.ttf")
var F_READEX_B: FontFile = _fl("res://fonts/f/readex_b.ttf")
var F_AMIRI_R: FontFile = _fl("res://fonts/f/amiri_r.ttf")
var F_NASKH_R: FontFile = _fl("res://fonts/f/naskh_r.ttf")
var F_NASKH_B: FontFile = _fl("res://fonts/f/naskh_b.ttf")

func _fl(path: String) -> FontFile:
	if ResourceLoader.exists(path):
		return load(path) as FontFile
	return null

func font_pair(name: String) -> Array:
	var tj := _tj0
	var tjb := _tjb0
	if tj == null:
		return [font, font_black]
	var r: Font = tj
	var b: Font = tjb
	match name:
		"wa":
			r = _chain(F_ROBOTO_R, [F_NOTO_R, tj])
			b = _chain(F_ROBOTO_B, [F_NOTO_B, tjb])
		"cairo":
			r = _chain(F_CAIRO_R, [tj])
			b = _chain(F_CAIRO_B, [tjb])
		"almarai":
			r = _chain(F_ALMARAI_R, [F_ROBOTO_R, tj])
			b = _chain(F_ALMARAI_B, [F_ROBOTO_B, tjb])
		"readex":
			r = _chain(F_READEX_R, [F_ROBOTO_R, tj])
			b = _chain(F_READEX_B, [F_ROBOTO_B, tjb])
		"amiri":
			r = _chain(F_ROBOTO_R, [F_AMIRI_R, tj])
			var bf := FontVariation.new()
			bf.base_font = _chain(F_ROBOTO_B, [F_AMIRI_R, tjb])
			bf.variation_embolden = 0.5
			b = bf
		"naskh":
			r = _chain(F_ROBOTO_R, [F_NASKH_R, tj])
			b = _chain(F_ROBOTO_B, [F_NASKH_B, tjb])
	return [r, b]

func _build_fonts(name: String) -> void:
	if _tj0 == null:
		_tj0 = font as FontFile
		_tjb0 = font_black as FontFile
	var tj := _tj0
	var tjb := _tjb0
	if tj == null:
		return
	tj.fallbacks = [symbols]
	tjb.fallbacks = [symbols]
	var pr := font_pair(name)
	var r: Font = pr[0]
	var b: Font = pr[1]
	font = r
	font_black = b
	var fi := FontVariation.new()
	fi.base_font = r
	fi.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	font_italic = fi
	var sm := SystemFont.new()
	sm.font_names = PackedStringArray(["monospace", "Roboto Mono", "Droid Sans Mono"])
	sm.fallbacks = [r]
	font_mono = sm

func _chain(first: FontFile, rest: Array) -> Font:
	if first == null:
		return font
	var f := first.duplicate() as FontFile
	var fb: Array[Font] = []
	for x in rest:
		if x != null:
			fb.append(x)
	fb.append(symbols)
	f.fallbacks = fb
	return f

func set_font_choice(name: String) -> void:
	set_pref("font", name)
	_build_fonts(name)
	_build_theme()

var touching := false  ## الإصبع على الشاشة الآن (لتأجيل الأعمال الثقيلة)

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		touching = e.pressed
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		touching = e.pressed

func _ready() -> void:
	Sfx.prewarm.call_deferred()
	_build_fonts(str(pref("font", "wa")))
	_apply_colors(str(pref("theme", "ocean")))
	_build_theme()

func _build_theme() -> void:
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 24
	theme.set_stylebox("normal", "Button", box(CARD, 16))
	theme.set_stylebox("hover", "Button", box(CARD2, 16))
	theme.set_stylebox("pressed", "Button", box(CARD2, 16))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_color", "Label", TEXT)
	theme.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	for g in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(g, "VScrollBar", box(Color(0, 0, 0, 0), 4))

func box(c: Color, radius := 16, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(14)
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	return s

func icon(n: String) -> Texture2D:
	return load("res://icons/%s.svg" % n)

## نسخة مقلوبة أفقياً (لسهم الإرسال في واجهة من اليمين إلى اليسار)
func icon_flipped(n: String) -> Texture2D:
	if _flipped.has(n):
		return _flipped[n]
	var img: Image = icon(n).get_image()
	img.flip_x()
	_flipped[n] = ImageTexture.create_from_image(img)
	return _flipped[n]

func label(text: String, size := 24, color := TEXT) -> Label:
	var l := Label.new()
	l.text = I18n.t(text)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func tone(seed_text: String) -> Color:
	return Color(TONES[absi(seed_text.hash()) % TONES.size()])

## نمط الزر: "gold" ذهبي، "soft" رمادي مائل للأزرق، "ghost" بلا خلفية
func button(text: String, cb: Callable, kind := "soft", icon_name := "") -> Button:
	var b := Button.new()
	b.text = I18n.t(text)
	b.custom_minimum_size = Vector2(76 if text == "" else 140, 76)
	var normal: StyleBox
	var hover: StyleBox
	var pressed: StyleBox
	match kind:
		"gold":
			normal = box(GOLD, 18)
			hover = box(GOLD.lightened(0.08), 18)
			pressed = box(GOLD_DARK, 18)
		"ghost":
			normal = box(Color(0, 0, 0, 0), 38 if text == "" else 18)
			hover = box(CARD, 38 if text == "" else 18)
			pressed = box(CARD2, 38 if text == "" else 18)
		_:
			normal = box(CARD, 18, LINE, 1)
			hover = box(CARD2, 18, LINE, 1)
			pressed = box(CARD2, 18, GOLD, 1)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", box(CARD, 18))
	b.add_theme_font_size_override("font_size", 26)
	var keys := ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]
	var fkeys := ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]
	if kind == "gold":
		for k in fkeys + keys:
			b.add_theme_color_override(k, INK)
	else:
		for k in keys:
			b.add_theme_color_override(k, GOLD if kind == "soft" else TEXT)
	b.add_theme_color_override("font_disabled_color", MUTED)
	b.add_theme_color_override("icon_disabled_color", MUTED)
	if icon_name != "":
		b.icon = icon(icon_name)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if text == "" else HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("icon_max_width", 34)
		b.add_theme_constant_override("h_separation", 12)
	b.pressed.connect(cb)
	Fx.press(b)
	return b

func icon_button(icon_name: String, cb: Callable, kind := "ghost") -> Button:
	return button("", cb, kind, icon_name)

func field(placeholder: String, secret := false) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = I18n.t(placeholder)
	e.secret = secret
	e.custom_minimum_size.y = 80
	e.context_menu_enabled = false
	e.add_theme_stylebox_override("normal", box(CARD, 18, LINE, 1))
	e.add_theme_stylebox_override("focus", box(CARD, 18, GOLD, 1))
	e.add_theme_stylebox_override("read_only", box(CARD, 18, LINE, 1))
	e.add_theme_color_override("font_color", TEXT)
	e.add_theme_color_override("font_placeholder_color", MUTED)
	e.add_theme_color_override("caret_color", GOLD)
	e.add_theme_font_size_override("font_size", 26)
	e.add_theme_font_override("font", font)
	return e

## شريط علوي موحد
func header_bar() -> PanelContainer:
	var p := PanelContainer.new()
	var st := box(PANEL, 0)
	st.border_width_bottom = 1
	st.border_color = LINE
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", st)
	return p

func divider() -> ColorRect:
	var r := ColorRect.new()
	r.color = LINE
	r.custom_minimum_size.y = 1
	return r

## صورة شخصية: صورة المستخدم أو حرفه الأول. p فيه display_name وusername وavatar_url، أو is_group
func avatar(p: Dictionary, size := 72) -> Avatar:
	var a := Avatar.new()
	a.custom_minimum_size = Vector2(size, size)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.set_profile(p)
	return a

func toast(text: String) -> void:
	text = I18n.t(text)
	var l := label(text, 24)
	l.theme = theme
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override("normal", box(Color(0.05, 0.06, 0.08, 0.96), 18, GOLD, 1))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.z_index = 200
	var vp := get_viewport().get_visible_rect().size
	l.custom_minimum_size.x = vp.x - 80
	get_tree().root.add_child(l)
	l.size = Vector2(vp.x - 80, 0)
	l.position = Vector2(40, vp.y * 0.1)
	var tw := l.create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)

## أيقونة صغيرة ملونة
func icon_rect(n: String, size := 32, color := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = icon(n)
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t

## الشعار (أيقونة التطبيق)
func logo(size: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://icon.svg")
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## اسم مع شارات: التوثيق (أزرق) والمطوّر (ذهبي)
func name_row(text: String, size := 28, verified := false, developer := false, color := TEXT, center := false) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(text, size, color)
	l.add_theme_font_override("font", font_black)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	if developer:
		h.add_child(icon_rect("shield-check", int(size * 0.85), DEV))
	elif verified:
		h.add_child(icon_rect("badge-check", int(size * 0.85), CYAN))
	return h

## زر شريحة للتصفية: مفعّل = أزرق ممتلئ
func chip(text: String, on: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.add_theme_font_size_override("font_size", 24)
	var n := box(GOLD if on else CARD, 32, Color(0, 0, 0, 0) if on else LINE, 0 if on else 1)
	n.content_margin_left = 30
	n.content_margin_right = 30
	n.content_margin_top = 8
	n.content_margin_bottom = 8
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, n)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, INK if on else MUTED)
	b.pressed.connect(cb)
	return b

## نافذة سفلية بخيارات: items = [{text, icon, cb, danger}]
func sheet(title: String, items: Array) -> void:
	title = I18n.t(title)
	items = items.map(func(it): return it.merged({"text": I18n.t(str(it.get("text", "")))}))
	var layer := Control.new()
	layer.theme = theme
	layer.z_index = 150
	layer.layout_direction = Control.LAYOUT_DIRECTION_LTR
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			layer.queue_free())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	var st := box(PANEL, 34, LINE, 1)
	st.corner_radius_bottom_left = 0
	st.corner_radius_bottom_right = 0
	st.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", st)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	if title != "":
		var t := label(title, 24, MUTED)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(t)
	for it in items:
		var danger: bool = it.get("danger", false)
		var b := button(str(it.text), func():
			layer.queue_free()
			it.cb.call(), "soft", str(it.get("icon", "")))
		b.custom_minimum_size.y = 80
		if danger:
			for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
				b.add_theme_color_override(k, DANGER)
		col.add_child(b)
	var cancel := button("إلغاء", func(): layer.queue_free(), "ghost")
	cancel.custom_minimum_size.y = 72
	col.add_child(cancel)
	layer.add_child(panel)
	get_tree().root.add_child(layer)

func confirm(text: String, ok_text: String, cb: Callable, danger := true) -> void:
	sheet(text, [{"text": ok_text, "icon": "check", "cb": cb, "danger": danger}])

## الوقت المحلي HH:MM من نص ISO بتوقيت UTC
func local_hm(iso: String) -> String:
	if iso.length() < 19:
		return ""
	var unix := Time.get_unix_time_from_datetime_string(iso.substr(0, 19))
	unix += int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(int(unix))
	return "%02d:%02d" % [d.hour, d.minute]

## وقت مختصر لقائمة المحادثات: اليوم الساعة، وإلا "أمس" أو التاريخ
func short_time(iso: String) -> String:
	if iso.length() < 19:
		return ""
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var t := int(Time.get_unix_time_from_datetime_string(iso.substr(0, 19))) + bias
	var now := int(Time.get_unix_time_from_system()) + bias
	var d := t / 86400
	var nd := now / 86400
	if d == nd:
		return local_hm(iso)
	if d == nd - 1:
		return "أمس"
	var dt := Time.get_datetime_dict_from_unix_time(t)
	return "%d/%d" % [dt.day, dt.month]

## مؤشر التحميل: طائرة ورقية تحلّق بين سحب ونجوم متلألئة، خلفها أثر متوهّج، مع نصائح متغيّرة ونقاط تقدّم
class PlaneLoader extends Control:
	const TIPS := ["رسائلك محفوظة وتعمل دون إنترنت ✨", "اضغط مطولاً على الرسالة للتفاعل أو الرد", "أنشئ قناة أو مجموعة وادعُ أصدقاءك برابط", "Zeno AI يجيب ويرسم ويقرأ صورك", "يمكنك تغيير الثيم واللغة من الإعدادات"]
	var t := 0.0
	var caption := ""
	var stars: Array = []
	var clouds: Array = []
	var tip_i := randi() % 5

	func _init() -> void:
		custom_minimum_size = Vector2(360, 230)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 26:
			stars.append([rng.randf(), rng.randf() * 0.8, rng.randf_range(0.8, 2.2), rng.randf() * TAU])
		for i in 4:
			clouds.append([rng.randf(), 0.15 + rng.randf() * 0.6, rng.randf_range(0.6, 1.3), rng.randf_range(0.02, 0.05)])

	func _process(d: float) -> void:
		t += d
		queue_redraw()

	func _pt(u: float) -> Vector2:
		var w := size.x
		var cy := size.y * 0.4
		var x := lerpf(-0.08, 1.08, u) * w
		var y := cy + sin(u * TAU * 1.6) * size.y * 0.2 - sin(u * PI) * size.y * 0.1
		return Vector2(x, y)

	func _cloud(c: Vector2, sc: float, a: float) -> void:
		var col := Color(UI.CARD2, a)
		draw_circle(c, 16.0 * sc, col)
		draw_circle(c + Vector2(18, 4) * sc, 12.0 * sc, col)
		draw_circle(c + Vector2(-17, 5) * sc, 11.0 * sc, col)
		draw_rect(Rect2(c + Vector2(-26, 4) * sc, Vector2(52, 12) * sc), col)

	func _draw() -> void:
		var w := size.x
		var sky_h := size.y * 0.82
		# نجوم متلألئة
		for st in stars:
			var tw := 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 2.2 + st[3]))
			draw_circle(Vector2(st[0] * w, st[1] * sky_h), st[2], Color(Color.WHITE, 0.55 * tw))
		# قمر بهالة ناعمة
		var mp := Vector2(w * 0.84, sky_h * 0.2)
		for i in 4:
			draw_circle(mp, 30.0 + i * 11.0, Color(1, 0.97, 0.85, 0.05 - i * 0.01))
		draw_circle(mp, 20.0, Color("f6f0dc"))
		draw_circle(mp + Vector2(-6, -4), 4.0, Color("e2dac0"))
		draw_circle(mp + Vector2(7, 5), 3.0, Color("e2dac0"))
		draw_circle(mp + Vector2(5, -8), 2.2, Color("e9e2c8"))
		# تلال بعيدة وقريبة تتحرك ببطء
		for layer in 2:
			var pts := PackedVector2Array()
			var base := sky_h + (6.0 if layer == 0 else 20.0)
			var amp := 14.0 if layer == 0 else 9.0
			var x := 0.0
			while x <= w + 24.0:
				pts.append(Vector2(x, base - amp - sin(x * 0.018 * (1.0 + layer) + t * 0.15 * (layer + 1)) * amp))
				x += 24.0
			pts.append(Vector2(w, size.y))
			pts.append(Vector2(0, size.y))
			draw_colored_polygon(pts, Color(UI.CARD2 if layer == 0 else UI.CARD, 0.5 + 0.3 * layer))
		# طيور بعيدة ترفرف
		for bi in 3:
			var bx := (fposmod(0.15 + bi * 0.33 + t * 0.018, 1.2) - 0.1) * w
			var by := sky_h * (0.25 + 0.12 * bi) + sin(t * 0.9 + bi) * 6.0
			var fl := sin(t * 7.0 + bi * 1.7) * 4.0
			draw_polyline(PackedVector2Array([Vector2(bx - 8, by - fl), Vector2(bx, by), Vector2(bx + 8, by - fl)]), Color(Color.WHITE, 0.45), 1.6, true)
		# خطوط ريح سريعة
		for wi in 7:
			var wy := sky_h * (0.1 + 0.8 * fposmod(wi * 0.37, 1.0))
			var wx := (1.1 - fposmod(wi * 0.29 + t * (0.35 + 0.05 * wi), 1.2)) * w
			var wl := 34.0 + 14.0 * (wi % 3)
			draw_line(Vector2(wx, wy), Vector2(wx + wl, wy), Color(Color.WHITE, 0.07 + 0.03 * (wi % 2)), 1.5, true)
		# سحب بطيئة بتأثير عمق
		for c in clouds:
			var cx := fposmod(c[0] + t * c[3], 1.2) - 0.1
			_cloud(Vector2(cx * w, c[1] * sky_h), c[2], 0.35 * c[2])
		var u := fposmod(t * 0.4, 1.0)
		var p := _pt(u)
		var dir := (_pt(minf(u + 0.01, 1.2)) - _pt(u - 0.01)).normalized()
		var ang := dir.angle() + sin(t * 6.0) * 0.07
		var bob := Vector2(0, sin(t * 5.0) * 2.5)
		# ظل على الأرض
		draw_set_transform(Vector2(p.x, size.y * 0.86), 0.0, Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, 26.0, Color(0, 0, 0, 0.22))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var xf := Transform2D(ang, p + bob)
		var sc := 1.3
		var flap := 1.0 + sin(t * 9.0) * 0.06
		var nose := xf * (Vector2(34, 0) * sc)
		var top := xf * (Vector2(-24, -19 * flap) * sc)
		var fold := xf * (Vector2(-8, 1) * sc)
		var bot := xf * (Vector2(-24, 15) * sc)
		var belly := xf * (Vector2(-14, 7) * sc)
		# هالة
		draw_circle(xf * Vector2(4, 0), 34.0, Color(UI.GOLD, 0.10 + 0.04 * sin(t * 3.0)))
		draw_colored_polygon(PackedVector2Array([nose, top, fold]), Color("e6f3ff"))
		draw_colored_polygon(PackedVector2Array([nose, fold, bot]), UI.GOLD)
		draw_colored_polygon(PackedVector2Array([fold, belly, bot]), UI.GOLD_DARK)
		draw_polyline(PackedVector2Array([nose, top, fold, bot, nose]), Color(Color.WHITE, 0.9), 2.0, true)
		draw_line(nose, fold, Color(Color.WHITE, 0.55), 1.5, true)
		# لمعة الورق وتجاعيد الطيّ
		draw_colored_polygon(PackedVector2Array([nose, top, xf * (Vector2(8, -9) * sc)]), Color(Color.WHITE, 0.35))
		draw_line(xf * (Vector2(20, -6) * sc), xf * (Vector2(-14, -13 * flap) * sc), Color(0, 0, 0, 0.10), 1.2, true)
		draw_line(xf * (Vector2(18, 4) * sc), xf * (Vector2(-16, 11) * sc), Color(0, 0, 0, 0.14), 1.2, true)
		draw_line(fold, xf * (Vector2(-24, -2) * sc), Color(0, 0, 0, 0.18), 1.4, true)
		# بريق متطاير حول الطائرة
		for si in 4:
			var sa := t * (1.6 + si * 0.4) + si * 1.7
			var sp := p + Vector2(cos(sa), sin(sa * 1.3)) * (34.0 + si * 5.0)
			var sk := 0.5 + 0.5 * sin(t * 5.0 + si * 2.0)
			draw_line(sp + Vector2(-3, 0) * sk, sp + Vector2(3, 0) * sk, Color(Color.WHITE, 0.8 * sk), 1.3)
			draw_line(sp + Vector2(0, -3) * sk, sp + Vector2(0, 3) * sk, Color(Color.WHITE, 0.8 * sk), 1.3)
		# نصّ وتلميح ونقاط تقدّم
		var f: Font = UI.font
		var y := size.y - 34
		if caption != "":
			var sz := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
			draw_string(f, Vector2((w - sz.x) / 2.0, y), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(UI.TEXT, 0.75 + 0.25 * sin(t * 3.0)))
		var ph := int(t / 3.2) % TIPS.size()
		var fade := clampf(minf(fposmod(t, 3.2), 3.2 - fposmod(t, 3.2)) * 2.5, 0.0, 1.0)
		var tip: String = TIPS[(tip_i + ph) % TIPS.size()]
		var ts := f.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 21)
		draw_string(f, Vector2((w - ts.x) / 2.0, y + 30), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(UI.MUTED, 0.9 * fade))
		for i in 3:
			var on := int(t * 2.5) % 3 == i
			draw_circle(Vector2(w / 2.0 + (i - 1) * 18.0, y + 52), 4.5 if on else 3.0, Color(UI.CYAN, 1.0 if on else 0.35))

## يضع شاشة تحميل (طائرة ورقية) فوق parent. يرجع العقدة لتزيلها بـ queue_free
func loading(parent: Control, caption := "", dim := 0.0) -> Control:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	if dim > 0.0:
		var d := ColorRect.new()
		d.color = Color(BG, dim)
		d.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(d)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if FileAccess.file_exists(LOADER_GIF):
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 14)
		var gv := GifView.new()
		gv.custom_minimum_size = Vector2(260, 260)
		var cc := CenterContainer.new()
		cc.add_child(gv)
		v.add_child(cc)
		if caption != "":
			var cl := label(caption, 24, MUTED)
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(cl)
		c.add_child(v)
		_fill_loader_gif(gv)
	else:
		var pl := PlaneLoader.new()
		pl.caption = caption
		c.add_child(pl)
	layer.add_child(c)
	parent.add_child(layer)
	return layer

const LOADER_GIF := "user://loader.gif"
var _lg_frames: Array = []
var _lg_delays: Array = []

func loader_reset() -> void:
	_lg_frames = []
	_lg_delays = []

func _fill_loader_gif(gv: GifView) -> void:
	if _lg_frames.is_empty():
		await gv.load_bytes(FileAccess.get_file_as_bytes(LOADER_GIF), 260)
		if not gv.frames.is_empty():
			_lg_frames = gv.frames
			_lg_delays = gv.delays
	else:
		gv.frames = _lg_frames
		gv.delays = _lg_delays
		gv.texture = _lg_frames[0]
		gv.custom_minimum_size = Vector2(260, 260)
		gv.set_process(_lg_frames.size() > 1)

## حركة زر الإرسال: ضغطة نابضة وطائرة صغيرة تنطلق للأعلى وتتلاشى
func send_anim(btn: Control) -> void:
	if not is_instance_valid(btn) or not btn.is_inside_tree():
		return
	btn.pivot_offset = btn.size / 2.0
	var tw := btn.create_tween()
	tw.tween_property(btn, "scale", Vector2(0.78, 0.78), 0.07).set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, "scale", Vector2(1.14, 1.14), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, "scale", Vector2.ONE, 0.1)
	var g := TextureRect.new()
	g.texture = icon("send")
	g.custom_minimum_size = Vector2(44, 44)
	g.size = Vector2(44, 44)
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.z_index = 200
	g.pivot_offset = Vector2(22, 22)
	get_tree().root.add_child(g)
	var c := btn.get_global_rect().get_center()
	g.global_position = c - Vector2(22, 22)
	var gt := g.create_tween().set_parallel(true)
	gt.tween_property(g, "global_position", c - Vector2(22, 22) + Vector2(70, -230), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	gt.tween_property(g, "rotation", -0.5, 0.55)
	gt.tween_property(g, "scale", Vector2(0.5, 0.5), 0.55)
	gt.tween_property(g, "modulate:a", 0.0, 0.55).set_delay(0.12)
	gt.chain().tween_callback(g.queue_free)

## صورة شخصية دائرية
class Avatar extends Control:
	var initial := "؟"
	var color := Color("c9a24a")
	var is_group := false
	var is_bot := false
	var bot_tex: Texture2D
	var photo: Texture2D
	var url := ""
	var group_tex: Texture2D
	var special: Texture2D

	func set_profile(p: Dictionary) -> void:
		var kind := str(p.get("kind", ""))
		is_group = bool(p.get("is_group", false)) or kind == "group" or kind == "channel"
		special = null
		if str(p.get("username", "")) == "zeno_ai":
			special = UI.icon("sparkles")
		elif str(p.get("username", "")) == "zune_ai":
			special = null
		is_bot = bool(p.get("is_bot", false)) if p.get("is_bot", false) != null else false
		if special != null:
			is_bot = false
		if is_bot and bot_tex == null:
			bot_tex = UI.icon("bot")
		var nm := str(p.get("display_name", p.get("title", p.get("username", ""))))
		initial = nm.substr(0, 1) if nm != "" else "؟"
		color = UI.tone(str(p.get("username", nm)))
		if is_group:
			color = UI.tone(nm)
			group_tex = UI.icon("megaphone" if kind == "channel" else "users-round")
		if special != null:
			color = UI.GOLD
		photo = null
		if str(p.get("username", "")) == "zune_ai":
			photo = load("res://icons/zune_avatar.png")
		url = str(p.get("avatar_url", "")) if p.get("avatar_url", "") != null else ""
		queue_redraw()
		if url != "":
			var my_url := url
			var tex: Texture2D = await Api.fetch_image(my_url)
			if is_instance_valid(self) and url == my_url and tex != null:
				photo = tex
				queue_redraw()

	func set_texture(t: Texture2D) -> void:
		photo = t
		queue_redraw()

	func _draw() -> void:
		var r := minf(size.x, size.y) / 2.0
		var c := size / 2.0
		_draw_body(r, c)
		if is_bot and bot_tex != null and r > 20.0:
			# شارة البوت أسفل الدائرة
			var br := r * 0.36
			var bc := c + Vector2(r * 0.68, r * 0.68)
			draw_circle(bc, br + 3.0, UI.BG)
			draw_circle(bc, br, UI.GOLD)
			var bs := br * 1.25
			draw_texture_rect(bot_tex, Rect2(bc - Vector2(bs, bs) / 2.0, Vector2(bs, bs)), false, UI.INK)

	func _draw_body(r: float, c: Vector2) -> void:
		if photo != null:
			# رسم الصورة داخل دائرة بمضلع من إحداثيات الأشعة
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			var n := 48
			for i in n:
				var a := TAU * i / n
				pts.append(c + Vector2(cos(a), sin(a)) * r)
				uvs.append(Vector2(0.5 + cos(a) * 0.5, 0.5 + sin(a) * 0.5))
			draw_colored_polygon(pts, Color.WHITE, uvs, photo)
			return
		draw_circle(c, r, color)
		if special != null:
			draw_arc(c, r - 2.0, 0, TAU, 48, UI.CYAN, maxf(2.0, r * 0.06), true)
			var ss := r * 1.1
			draw_texture_rect(special, Rect2(c - Vector2(ss, ss) / 2.0, Vector2(ss, ss)), false, Color.WHITE)
		elif is_group and group_tex != null:
			var s := r * 1.0
			draw_texture_rect(group_tex, Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), false, Color.WHITE)
		else:
			var f: Font = UI.font_black
			var fs := int(r * 1.0)
			var sz := f.get_string_size(initial, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
			draw_string(f, Vector2(c.x - sz.x / 2.0, c.y + f.get_ascent(fs) / 2.0 - fs * 0.08), initial,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
