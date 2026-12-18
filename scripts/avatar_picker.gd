extends VBoxContainer
## اختيار الصورة الرمزية: حيوانات وأشكال بأيقونات Lucide مع ألوان

signal changed

var icon_name := "cat"
var color_hex := "f4c04a"
var preview
var buttons := {}
var swatch_buttons := {}

func _ready() -> void:
	add_theme_constant_override("separation", 14)
	var top := CenterContainer.new()
	preview = UI.avatar(icon_name, color_hex, 150)
	top.add_child(preview)
	add_child(top)

	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	for n in UI.AVATAR_ICONS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(80, 80)
		b.icon = UI.icon(n)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", 44)
		for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			b.add_theme_color_override(k, UI.TEXT)
		b.pressed.connect(_pick_icon.bind(n))
		grid.add_child(b)
		buttons[n] = b

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	for c in UI.AVATAR_COLORS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(66, 66)
		b.pressed.connect(_pick_color.bind(c))
		row.add_child(b)
		swatch_buttons[c] = b
	_refresh()

func set_values(i: String, c: String) -> void:
	icon_name = i if UI.AVATAR_ICONS.has(i) else "cat"
	color_hex = c
	if preview:
		_refresh()

func _pick_icon(n: String) -> void:
	icon_name = n
	_refresh()
	changed.emit()

func _pick_color(c: String) -> void:
	color_hex = c
	_refresh()
	changed.emit()

func _refresh() -> void:
	preview.set_icon(icon_name, color_hex)
	for n in buttons:
		var on: bool = n == icon_name
		var st := UI.box(Color(color_hex).darkened(0.5) if on else UI.CARD, 22, Color(color_hex) if on else Color(0, 0, 0, 0), 3 if on else 0)
		st.set_content_margin_all(4)
		for s in ["normal", "hover", "pressed"]:
			buttons[n].add_theme_stylebox_override(s, st)
	for c in swatch_buttons:
		var on: bool = c == color_hex
		var st := UI.box(Color(c), 33, UI.TEXT, 4 if on else 0)
		for s in ["normal", "hover", "pressed"]:
			swatch_buttons[c].add_theme_stylebox_override(s, st)
