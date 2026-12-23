extends Control
## تحكم المالك الكامل بـ Zeno AI: الشخصية، الأسلوب، القواعد، الحرارة، الطول، الصوت، الرسم، الحدود، التعليمات المحفوظة
const KScroll := preload("res://scripts/kscroll.gd")

var cfg := {}
var body: VBoxContainer
var persona: TextEdit
var style: LineEdit
var rules: TextEdit

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	var head_bg := UI.header_bar()
	col.add_child(head_bg)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head_bg.add_child(head)
	head.add_child(UI.icon_button("arrow-left", func(): queue_free()))
	var t := UI.label("تحكم Zeno AI 👁️", 30, UI.TEXT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sd in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + sd, 18)
	scroll.add_child(pad)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	pad.add_child(body)
	body.add_child(UI.label("جارٍ التحميل…", 22, UI.MUTED))
	var d = await Api.rpc_data("zune_config_get")
	cfg = d if typeof(d) == TYPE_DICTIONARY else {}
	_render()

func _lab(text: String) -> Label:
	var l := UI.label(text, 22, UI.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _put(key: String, val) -> void:
	if await Api.rpc_ok("zune_config_set", {"p_key": key, "p_val": val}):
		cfg[key] = val
		_render()
	else:
		UI.toast("تعذر الحفظ")

func _cycle(key: String, opts: Array, def) -> void:
	var cur = cfg.get(key, def)
	var i := opts.find(cur)
	_put(key, opts[(i + 1) % opts.size()])

func _render() -> void:
	for c in body.get_children():
		c.queue_free()
	var on: bool = cfg.get("enabled", true) != false
	body.add_child(UI.button("الحالة: " + ("يعمل ✅" if on else "متوقف ⛔"), func(): _put("enabled", not on), "gold" if on else "soft"))
	var vm := str(cfg.get("voice_mode", "auto"))
	body.add_child(UI.button("الرد الصوتي: " + {"auto": "عند الطلب/تفعيل المستخدم", "always": "دائماً 🔊", "off": "مقفل"}[vm], func(): _cycle("voice_mode", ["auto", "always", "off"], "auto"), "soft", "mic"))
	body.add_child(UI.button("لغة الصوت: " + {"ar": "العربية", "en": "English", "fr": "Français"}.get(str(cfg.get("voice_lang", "ar")), "ar"), func(): _cycle("voice_lang", ["ar", "en", "fr"], "ar"), "soft", "globe"))
	var im: bool = cfg.get("images", true) != false
	body.add_child(UI.button("الرسم وتوليد الصور: " + ("مفعّل" if im else "مقفل"), func(): _put("images", not im), "soft", "sparkles"))
	body.add_child(UI.button("الحرارة (الإبداع): %s" % str(cfg.get("temperature", 0.8)), func(): _cycle("temperature", [0.2, 0.5, 0.8, 1.1, 1.4], 0.8), "soft", "settings"))
	body.add_child(UI.button("أقصى طول للرد: %s" % str(cfg.get("max_tokens", 500)), func(): _cycle("max_tokens", [120, 250, 500, 900, 1400], 500), "soft", "settings"))
	body.add_child(UI.button("حد الرسائل لكل مستخدم/ساعة: %s" % str(cfg.get("limit_text", 40)), func(): _cycle("limit_text", [10, 20, 40, 100, 300], 40), "soft", "shield"))
	body.add_child(UI.button("حد الصور لكل مستخدم/ساعة: %s" % str(cfg.get("limit_image", 10)), func(): _cycle("limit_image", [2, 5, 10, 30], 10), "soft", "shield"))

	body.add_child(_lab("الشخصية الكاملة (تستبدل الافتراضية؛ اتركها فارغة للافتراضية)"))
	persona = TextEdit.new()
	persona.custom_minimum_size = Vector2(0, 260)
	persona.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	persona.text = str(cfg.get("persona", ""))
	persona.placeholder_text = "مثال: أنت Zeno AI، مساعد ودود يتكلم مصري ويختصر…"
	body.add_child(persona)
	body.add_child(UI.button("حفظ الشخصية", func(): _put("persona", persona.text.strip_edges()), "gold", "check"))

	body.add_child(_lab("الأسلوب (سطر واحد، مثال: رسمي ومختصر / مرح وبالمصري)"))
	style = UI.field("الأسلوب")
	style.text = str(cfg.get("style", ""))
	body.add_child(style)
	body.add_child(UI.button("حفظ الأسلوب", func(): _put("style", style.text.strip_edges()), "soft", "check"))

	body.add_child(_lab("قواعد إضافية (ما يفعله وما يتجنبه، سطر لكل قاعدة)"))
	rules = TextEdit.new()
	rules.custom_minimum_size = Vector2(0, 200)
	rules.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	rules.text = str(cfg.get("rules", ""))
	body.add_child(rules)
	body.add_child(UI.button("حفظ القواعد", func(): _put("rules", rules.text.strip_edges()), "soft", "check"))

	var h := UI.label("التعليمات المحفوظة (من «نصيحة: …»)", 26, UI.TEXT)
	body.add_child(h)
	_load_notes()

func _load_notes() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	body.add_child(box)
	var d = await Api.rpc_data("zune_notes_list")
	if not is_instance_valid(box):
		return
	if typeof(d) != TYPE_ARRAY or d.is_empty():
		box.add_child(_lab("لا توجد تعليمات محفوظة"))
		return
	for n in d:
		var nid := int(n.id)
		var b := UI.button("🗑 " + str(n.note).left(70), func():
			if await Api.rpc_ok("zune_note_delete", {"p_id": nid}):
				_render(), "ghost")
		box.add_child(b)
