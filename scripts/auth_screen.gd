extends Control
## شاشة الدخول وإنشاء الحساب: اسم مستخدم وكلمة مرور فقط (بلا بريد، مناسبة للصغار)

const AvatarPicker := preload("res://scripts/avatar_picker.gd")

signal done

var signup_mode := false
var busy := false
var user_edit: LineEdit
var name_edit: LineEdit
var pass_edit: LineEdit
var picker
var signup_box: VBoxContainer
var error_label: Label
var submit: Button
var tab_login: Button
var tab_signup: Button
var title_label: Label

func _ready() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 18)
	scroll.add_child(col)

	var logo_box := CenterContainer.new()
	var logo := TextureRect.new()
	logo.texture = UI.icon("crown")
	logo.custom_minimum_size = Vector2(120, 120)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.modulate = UI.GOLD
	logo_box.add_child(logo)
	col.add_child(logo_box)

	title_label = UI.label("مجلس", 72, UI.GOLD)
	title_label.add_theme_font_override("font", UI.font_black)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title_label)
	var sub := UI.label("مكان للحديث واللقاء", 26, UI.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	tab_login = UI.button("دخول", func(): _set_mode(false), UI.CARD)
	tab_signup = UI.button("حساب جديد", func(): _set_mode(true), UI.CARD)
	for t in [tab_login, tab_signup]:
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(t)
	col.add_child(tabs)

	user_edit = UI.field("اسم المستخدم (إنجليزي)")
	user_edit.max_length = 20
	user_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	col.add_child(user_edit)

	signup_box = VBoxContainer.new()
	signup_box.add_theme_constant_override("separation", 18)
	name_edit = UI.field("اسمك الذي يظهر للناس")
	name_edit.max_length = 30
	signup_box.add_child(name_edit)
	var pick_title := UI.label("اختر صورتك", 28, UI.GOLD)
	pick_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	signup_box.add_child(pick_title)
	picker = AvatarPicker.new()
	signup_box.add_child(picker)

	pass_edit = UI.field("كلمة المرور", true)
	pass_edit.max_length = 64
	pass_edit.text_submitted.connect(func(_t): _submit())

	col.add_child(signup_box)
	col.add_child(pass_edit)

	error_label = UI.label("", 24, UI.DANGER)
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(error_label)

	submit = UI.button("ادخل", _submit, UI.GOLD, "log-in")
	submit.custom_minimum_size.y = 96
	col.add_child(submit)

	var note := UI.label("لا نطلب بريداً ولا رقم هاتف.", 22, UI.MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)

	_set_mode(false)

func _set_mode(signup: bool) -> void:
	signup_mode = signup
	signup_box.visible = signup
	error_label.text = ""
	submit.text = "أنشئ حسابي" if signup else "ادخل"
	submit.icon = UI.icon("sparkles" if signup else "log-in")
	_style_tab(tab_login, not signup)
	_style_tab(tab_signup, signup)

func _style_tab(b: Button, on: bool) -> void:
	var st := UI.box(Color(UI.GOLD, 0.16), 26, UI.GOLD, 2) if on else UI.box(UI.CARD, 26)
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, st)
	b.add_theme_color_override("font_color", UI.GOLD if on else UI.MUTED)

func _submit() -> void:
	if busy:
		return
	var u := user_edit.text.strip_edges().to_lower()
	var p := pass_edit.text
	if u == "" or p == "":
		error_label.text = "اكتب اسم المستخدم وكلمة المرور"
		return
	busy = true
	submit.disabled = true
	error_label.text = ""
	var err := ""
	if signup_mode:
		err = await Api.signup(u, p, name_edit.text, picker.icon_name, picker.color_hex)
	else:
		err = await Api.login(u, p)
	busy = false
	if not is_instance_valid(submit):
		return
	submit.disabled = false
	if err != "":
		error_label.text = err
	else:
		done.emit()
