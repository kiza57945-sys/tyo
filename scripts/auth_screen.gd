extends Control
## شاشة الدخول وإنشاء الحساب بتصميم ZenoChat: اسم مستخدم وكلمة مرور فقط (بلا بريد)

signal done

var signup_mode := false
var busy := false
var user_edit: LineEdit
var name_edit: LineEdit
var pass_edit: LineEdit
var error_label: Label
var submit: Button
var switch_btn: Button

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
	col.add_theme_constant_override("separation", 18)
	scroll.add_child(col)

	var top_gap := Control.new()
	top_gap.custom_minimum_size.y = 50
	col.add_child(top_gap)

	var logo_box := CenterContainer.new()
	var logo := TextureRect.new()
	logo.texture = UI.icon("logo")
	logo.custom_minimum_size = Vector2(190, 190)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo_box.add_child(logo)
	col.add_child(logo_box)

	var name_box := CenterContainer.new()
	var name_row := HBoxContainer.new()
	name_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	name_row.add_theme_constant_override("separation", 0)
	var zeno := UI.label("Zeno", 64, UI.TEXT)
	zeno.add_theme_font_override("font", UI.font_black)
	var chat := UI.label("Chat", 64, UI.CYAN)
	chat.add_theme_font_override("font", UI.font_black)
	name_row.add_child(zeno)
	name_row.add_child(chat)
	name_box.add_child(name_row)
	col.add_child(name_box)

	var sub := UI.label("تواصل بلا حدود", 28, UI.TEXT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	var underline := ColorRect.new()
	underline.color = UI.CYAN
	underline.custom_minimum_size = Vector2(150, 3)
	underline.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(underline)

	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	col.add_child(gap)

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

	submit = UI.button("تسجيل الدخول", _submit, "gold", "user")
	submit.custom_minimum_size.y = 92
	for s in ["normal", "hover", "pressed"]:
		var st := UI.box(UI.GOLD if s != "pressed" else UI.GOLD_DARK, 46)
		st.shadow_color = Color(UI.GOLD, 0.45)
		st.shadow_size = 14
		submit.add_theme_stylebox_override(s, st)
	col.add_child(submit)

	switch_btn = UI.button("إنشاء حساب جديد", func(): _set_mode(not signup_mode), "ghost", "user-plus")
	switch_btn.custom_minimum_size.y = 86
	for s in ["normal", "hover", "pressed"]:
		switch_btn.add_theme_stylebox_override(s, UI.box(Color(0.05, 0.1, 0.25, 0.5), 43, Color(UI.TEXT, 0.7), 2))
	col.add_child(switch_btn)

	var note := UI.label("بالدخول، أنت توافق على سياسة الخصوصية\nلا نطلب بريداً ولا رقم هاتف", 20, UI.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)

	_set_mode(false)

func _set_mode(signup: bool) -> void:
	signup_mode = signup
	name_edit.visible = signup
	error_label.text = ""
	submit.text = "أنشئ حسابي" if signup else "تسجيل الدخول"
	submit.icon = UI.icon("user-plus" if signup else "user")
	switch_btn.text = "لدي حساب، تسجيل الدخول" if signup else "إنشاء حساب جديد"
	switch_btn.icon = UI.icon("log-in" if signup else "user-plus")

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
