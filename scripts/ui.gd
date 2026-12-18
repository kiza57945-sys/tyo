extends Node
## التصميم الموحد لتطبيق ZenoChat: كحلي داكن وأزرق مضيء، خطوط فاصلة رفيعة، أيقونات Lucide
## (الثابت GOLD هو لون التمييز الأزرق، أبقينا اسمه حتى لا تتغير بقية الشاشات)

const BG := Color("0a1428")
const PANEL := Color("0f1d3a")
const CARD := Color("13254a")
const CARD2 := Color("1a3262")
const LINE := Color("1f3566")
const GOLD := Color("2f8bff")
const CYAN := Color("29c7ff")
const GOLD_DARK := Color("1d6fe0")
const INK := Color("ffffff")
const TEXT := Color("f1f6ff")
const MUTED := Color("8fa3c7")
const DANGER := Color("e5645f")

# ألوان الحروف الأولى عند غياب الصورة (تُختار بثبات من اسم المستخدم)
const TONES := ["2f8bff", "29c7ff", "8e7cc3", "e0707a", "4fb3a5", "e0a64f", "b77f9e", "5f7fd6"]

var theme: Theme
var font: FontFile = preload("res://fonts/ui.ttf")
var font_black: FontFile = preload("res://fonts/ui_black.ttf")
var symbols: FontFile = preload("res://fonts/main.ttf")
var _flipped := {}

func _ready() -> void:
	font.fallbacks = [symbols]
	font_black.fallbacks = [symbols]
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
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func tone(seed_text: String) -> Color:
	return Color(TONES[absi(seed_text.hash()) % TONES.size()])

## نمط الزر: "gold" ذهبي، "soft" رمادي مائل للأزرق، "ghost" بلا خلفية
func button(text: String, cb: Callable, kind := "soft", icon_name := "") -> Button:
	var b := Button.new()
	b.text = text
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
	return b

func icon_button(icon_name: String, cb: Callable, kind := "ghost") -> Button:
	return button("", cb, kind, icon_name)

func field(placeholder: String, secret := false) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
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

## الوقت المحلي HH:MM من نص ISO بتوقيت UTC
func local_hm(iso: String) -> String:
	if iso.length() < 19:
		return ""
	var unix := Time.get_unix_time_from_datetime_string(iso.substr(0, 19))
	unix += int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(int(unix))
	return "%02d:%02d" % [d.hour, d.minute]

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

	func set_profile(p: Dictionary) -> void:
		is_group = bool(p.get("is_group", false))
		is_bot = bool(p.get("is_bot", false)) if p.get("is_bot", false) != null else false
		if is_bot and bot_tex == null:
			bot_tex = UI.icon("bot")
		var nm := str(p.get("display_name", p.get("title", p.get("username", ""))))
		initial = nm.substr(0, 1) if nm != "" else "؟"
		color = UI.tone(str(p.get("username", nm)))
		if is_group:
			color = Color("2a4a86")
			group_tex = UI.icon("users-round")
		photo = null
		url = str(p.get("avatar_url", "")) if p.get("avatar_url", "") != null else ""
		queue_redraw()
		if url != "" and not is_group:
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
		if is_group and group_tex != null:
			var s := r * 1.0
			draw_texture_rect(group_tex, Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), false, Color.WHITE)
		else:
			var f: Font = UI.font_black
			var fs := int(r * 1.0)
			var sz := f.get_string_size(initial, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
			draw_string(f, Vector2(c.x - sz.x / 2.0, c.y + f.get_ascent(fs) / 2.0 - fs * 0.08), initial,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
