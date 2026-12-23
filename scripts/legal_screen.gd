class_name LegalScreen
extends Control
const KScroll := preload("res://scripts/kscroll.gd")
## الشروط والخصوصية والحقوق والحقوق

signal closed

const CONTACT := "h74211920@gmail.com"

const DOCS := [
	["شروط الاستخدام", "باستخدامك ZenoChat فإنك توافق على هذه الشروط.\n\n• يجب ألا تقل سنك عن 13 عاماً.\n• أنت مسؤول عن محتوى ما ترسله وعن حفظ كلمة مرورك ورمز الاسترداد.\n• يُمنع: الاحتيال، التحرش، التهديد، المحتوى الذي يستغل الأطفال، الترويج للعنف أو الإرهاب، البرمجيات الخبيثة، السبام، وانتحال هوية الآخرين.\n• يحق لنا حظر أي حساب أو حذف أي محتوى يخالف الشروط، ويمكنك تقديم اعتراض من شاشة الحظر.\n• الخدمة مقدّمة «كما هي» دون ضمان استمرارها دون انقطاع، وقد تتغير الميزات.\n• استخدام الموسيقى والصور والملفات المرفوعة على مسؤوليتك الشخصية، ولا تتحمل الخدمة مسؤولية ما ينشره المستخدمون."],
	["سياسة الخصوصية", "ما نحفظه: اسم المستخدم، الاسم الظاهر، الصورة، البريد الإلكتروني (للتحقق والاسترداد)، الرسائل والملفات التي ترسلها، ومعرّف مشفّر للجهاز لمنع التحايل على الحظر.\n\n• لا نبيع بياناتك ولا نعرض إعلانات.\n• البريد الإلكتروني يُستخدم لإرسال رموز التحقق والاسترداد فقط.\n• المحادثات محفوظة على خوادمنا ويصل إليها فقط أطراف المحادثة، وقد يطّلع عليها فريق الإدارة عند وجود بلاغ.\n• يمكنك حذف رسائلك ومحادثاتك في أي وقت. لحذف حسابك بالكامل راسلنا.\n• التطبيق يطلب الأذونات (الميكروفون، الكاميرا، الصور، الإشعارات) لأداء ميزاته فقط."],
	["الحقوق", "• اسم ZenoChat وشعاره وتصميم التطبيق وشيفرته ملك لمطوّره، ولا يجوز نسخها أو إعادة نشرها أو بيعها دون إذن كتابي.\n• تبقى حقوق المحتوى الذي ترفعه (نصوص، صور، ملفات، صوتيات) لك. وبنشره تمنح ZenoChat ترخيصاً محدوداً لتخزينه ونقله وعرضه للمستلمين الذين اخترتهم فقط.\n• لا ترفع محتوى لا تملك حق نشره، كالموسيقى والأفلام والكتب المحمية، دون إذن صاحبه.\n• الأيقونات المستخدمة من مكتبة Lucide مرخّصة بترخيص ISC المفتوح، والخطوط والمكوّنات المفتوحة تحتفظ بتراخيصها الأصلية.\n• المحرك المستخدم Godot Engine مرخّص بترخيص MIT."],
	["الإبلاغ عن انتهاك حقوق", "إذا رأيت محتوى ينتهك حقوقك (حقوق نشر أو علامة تجارية أو خصوصية):\n\n1. اضغط مطولاً على الرسالة ثم اختر «إبلاغ»، أو أبلغ عن القناة أو المجموعة.\n2. أو راسلنا على البريد أدناه مع: رابط أو وصف المحتوى، وما يثبت ملكيتك، ومعلومات التواصل معك.\n\nنراجع البلاغات ونزيل المحتوى المخالف، ونحظر المكرِّرين للمخالفة."],
]

func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	var head_bg := UI.header_bar()
	col.add_child(head_bg)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head_bg.add_child(head)
	head.add_child(UI.icon_button("arrow-left", func(): closed.emit()))
	var t := UI.label("الحقوق", 32, UI.TEXT)
	t.add_theme_font_override("font", UI.font_black)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var scroll := KScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 18)
	scroll.add_child(list)
	for d in DOCS:
		var h := UI.label(d[0], 30, UI.GOLD)
		h.add_theme_font_override("font", UI.font_black)
		list.add_child(h)
		var b := UI.label(d[1], 24, UI.TEXT)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(b)
	var c := UI.label("للتواصل: " + CONTACT, 24, UI.MUTED)
	list.add_child(c)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 60)
	list.add_child(sp)
