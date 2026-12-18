extends Node
## التصميم الموحد لتطبيق مجلس: كحلي وذهبي، وأيقونات Lucide، وأزرار كبيرة تناسب الصغار والكبار

const BG := Color("0a1224")
const PANEL := Color("101a33")
const CARD := Color("17233f")
const CARD2 := Color("22345e")
const GOLD := Color("f4c04a")
const GOLD_DARK := Color("b98a1f")
const INK := Color("0a1224")
const TEXT := Color("f4f1ea")
const MUTED := Color("8f9bb8")
const DANGER := Color("ff6b6b")

const AVATAR_ICONS := ["cat", "dog", "rabbit", "fish", "bird", "turtle", "squirrel", "panda",
	"rat", "snail", "bug", "origami", "paw-print", "rocket", "bot", "ghost", "gem", "crown",
	"flame", "sun", "moon", "star", "heart", "flower-2", "sprout", "trophy", "swords", "castle"]
const AVATAR_COLORS := ["f4c04a", "ff6b6b", "4ecdc4", "5cc8ff", "b57cff", "ff8fd1", "7bd88f", "ffa94d"]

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
	theme.default_font_size = 26
	theme.set_stylebox("normal", "Button", box(CARD, 24))
	theme.set_stylebox("hover", "Button", box(CARD2, 24))
	theme.set_stylebox("pressed", "Button", box(GOLD_DARK, 24))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_stylebox("normal", "LineEdit", box(CARD, 24, Color(GOLD, 0.25), 2))
	theme.set_stylebox("focus", "LineEdit", box(CARD2, 24, GOLD, 2))
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_color("caret_color", "LineEdit", GOLD)
	theme.set_font_size("font_size", "LineEdit", 28)
	theme.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	for g in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(g, "VScrollBar", box(Color(0, 0, 0, 0), 4))

func box(c: Color, radius := 24, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(16)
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

func label(text: String, size := 26, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

## زر. اللون GOLD يعطي زراً ذهبياً بنص كحلي
func button(text: String, cb: Callable, color := CARD, icon_name := "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(88 if text == "" else 140, 84)
	var gold := color == GOLD
	b.add_theme_stylebox_override("normal", box(color, 26) if gold else box(color, 26, Color(GOLD, 0.2), 1))
	b.add_theme_stylebox_override("hover", box(color.lightened(0.08), 26))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.25), 26))
	b.add_theme_font_size_override("font_size", 28)
	var keys := ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]
	if gold:
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"] + keys:
			b.add_theme_color_override(k, INK)
	elif icon_name != "":
		for k in keys:
			b.add_theme_color_override(k, GOLD)
	if icon_name != "":
		b.icon = icon(icon_name)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if text == "" else HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("icon_max_width", 40)
		b.add_theme_constant_override("h_separation", 12)
	b.pressed.connect(cb)
	return b

func icon_button(icon_name: String, cb: Callable, color := CARD) -> Button:
	return button("", cb, color, icon_name)

func field(placeholder: String, secret := false) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.secret = secret
	e.custom_minimum_size.y = 88
	e.context_menu_enabled = false
	# أنماط مباشرة حتى لا يعتمد الشكل على وراثة السمة
	e.add_theme_stylebox_override("normal", box(CARD, 24, Color(GOLD, 0.25), 2))
	e.add_theme_stylebox_override("focus", box(CARD2, 24, GOLD, 2))
	e.add_theme_stylebox_override("read_only", box(CARD, 24, Color(GOLD, 0.25), 2))
	e.add_theme_color_override("font_color", TEXT)
	e.add_theme_color_override("font_placeholder_color", MUTED)
	e.add_theme_color_override("caret_color", GOLD)
	e.add_theme_font_size_override("font_size", 28)
	e.add_theme_font_override("font", font)
	return e

func avatar(icon_name: String, color_hex: String, size := 72) -> Avatar:
	var a := Avatar.new()
	a.setup(icon_name, color_hex, size)
	return a

func toast(text: String) -> void:
	var l := label(text, 26)
	l.theme = theme
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override("normal", box(Color(0, 0, 0, 0.92), 22, GOLD, 1))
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

## صورة رمزية: دائرة ملونة وأيقونة داخلها
class Avatar extends Control:
	var icon_name := "user"
	var color := Color("f4c04a")
	var tex: Texture2D

	func setup(i: String, c: String, s: int) -> void:
		set_icon(i, c)
		custom_minimum_size = Vector2(s, s)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_icon(i: String, c: String) -> void:
		icon_name = i if ResourceLoader.exists("res://icons/%s.svg" % i) else "user"
		color = Color(c) if c.is_valid_html_color() else Color("f4c04a")
		# التحميل هنا لا داخل _draw، وإلا ظهرت الأيقونة مربعاً أسود
		tex = UI.icon(icon_name)
		queue_redraw()

	func _draw() -> void:
		var r := minf(size.x, size.y) / 2.0
		draw_circle(size / 2.0, r, color)
		var s := r * 1.1
		draw_texture_rect(tex, Rect2(size / 2.0 - Vector2(s, s) / 2.0, Vector2(s, s)), false, UI.INK)
