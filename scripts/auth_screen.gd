extends Control
## شاشة الدخول وإنشاء الحساب: اسم مستخدم وكلمة مرور فقط (بلا بريد)

signal done

var signup_mode := false
var busy := false
var user_edit: LineEdit
var name_edit: LineEdit
var pass_edit: LineEdit
var error_label: Label
var submit: Button
var tab_login: Button
var tab_signup: Button

func _ready() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 44)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 16)
	scroll.add_child(col)

	var top_gap := Control.new()
	top_gap.custom_minimum_size.y = 70
	col.add_child(top_gap)

	var logo_box := CenterContainer.new()
	var ring := PanelContainer.new()
	ring.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 60, UI.GOLD, 2))
	var logo := TextureRect.new()
	logo.texture = UI.icon("crown")
	logo.custom_minimum_size = Vector2(64, 64)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.modulate = UI.GOLD
	ring.add_child(logo)
	logo_box.add_child(ring)
	col.add_child(logo_box)

	var title := UI.label("مجلس", 56, UI.TEXT)
	title.add_theme_font_override("font", UI.font_black)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var sub := UI.label("محادثات خاصة وهادئة", 22, UI.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)

	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	col.add_child(gap)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	tab_login = UI.button("دخول", func(): _set_mode(false), "ghost")
	tab_signup = UI.button("حساب جديد", func(): _set_mode(true), "ghost")
	for t in [tab_login, tab_signup]:
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.custom_minimum_size.y = 68
		tabs.add_child(t)
	col.add_child(tabs)

	user_edit = UI.field("اسم المستخدم (إنجليزي)")
	user_edit.max_length = 20
	col.add_child(user_edit)

	name_edit = UI.field("اسمك الذي يظهر للآخرين")
	name_edit.max_length = 30
	col.add_child(name_edit)

	pass_edit = UI.field("كلمة المرور", true)
	pass_edit.max_length = 64
	pass_edit.text_submitted.connect(func(_t): _submit())
	col.add_child(pass_edit)

	error_label = UI.label("", 22, UI.DANGER)
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(error_label)

	submit = UI.button("دخول", _submit, "gold", "log-in")
	submit.custom_minimum_size.y = 88
	col.add_child(submit)

	var note := UI.label("لا نطلب بريداً ولا رقم هاتف. يمكنك إضافة صورتك بعد الدخول.", 20, UI.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)

	_set_mode(false)

func _set_mode(signup: bool) -> void:
	signup_mode = signup
	name_edit.visible = signup
	error_label.text = ""
	submit.text = "أنشئ حسابي" if signup else "دخول"
	submit.icon = UI.icon("user-plus" if signup else "log-in")
	_style_tab(tab_login, not signup)
	_style_tab(tab_signup, signup)

func _style_tab(b: Button, on: bool) -> void:
	var st := UI.box(Color(0, 0, 0, 0), 0)
	st.border_width_bottom = 3
	st.border_color = UI.GOLD if on else UI.LINE
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, st)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, UI.GOLD if on else UI.MUTED)

func _submit() -> void:
	if busy:
		return
	var u := user_edit.text.strip_edges().to_lower()
	var p := pass_edit.text
	if u == "" or p == "":
		error_label.text = "اكتب اسم المستخدم وكلمة المرور"
		return
	if signup_mode and name_edit.text.strip_edges() == "":
		error_label.text = "اكتب الاسم الذي تريد أن يظهر للآخرين"
		return
	busy = true
	submit.disabled = true
	error_label.text = ""
	var err := ""
	if signup_mode:
		err = await Api.signup(u, p, name_edit.text)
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
