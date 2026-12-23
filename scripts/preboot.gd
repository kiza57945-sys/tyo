extends Node
## أول Autoload: يطبّق التحديث قبل تحميل UI وApi كي يشمل التحديث كل شيء.
## (سابقاً: نقطة الإقلاع: يطبّق ملف التحديث (update.pck) إن وُجد وسليم، ثم يفتح التطبيق الفعلي.
## حماية: إن لم ينجح الإقلاع السابق بعد تطبيق التحديث نتجاهله ونحذفه (يعود التطبيق لنسخة الـ APK).

const PACK := "user://update.pck"
const STATE := "user://update_state.cfg"

func _init() -> void:
	# رمز الـ APK الأصلي (قبل أن يغيّر update.pck ملف version.txt)
	var vf := FileAccess.open("res://version.txt", FileAccess.READ)
	ProjectSettings.set_setting("zeno/apk_code", int(vf.get_as_text().strip_edges()) if vf != null else 0)
	var cf := ConfigFile.new()
	cf.load(STATE)
	if FileAccess.file_exists(PACK):
		var pending := bool(cf.get_value("s", "pending", false))
		var want := str(cf.get_value("s", "sha256", ""))
		var ok := false
		if not pending and want != "" and FileAccess.get_sha256(PACK) == want:
			cf.set_value("s", "pending", true)
			cf.save(STATE)
			ok = ProjectSettings.load_resource_pack(PACK, true)
		if not ok:
			# حزمة فشل إقلاعها: نتذكرها كي لا يعيد تنزيلها في حلقة
			if pending and want != "":
				cf.set_value("s", "bad_sha", want)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PACK))
			cf.set_value("s", "pending", false)
			cf.set_value("s", "sha256", "")
			cf.save(STATE)
	# أداء: لا يعيد الرسم إلا عند تغيّر الشاشة، ويحدّ الإطارات (يوفر المعالج والبطارية)
	OS.low_processor_usage_mode = true
	Engine.max_fps = 60
	_apply_runtime_settings()

## إعدادات المحرك القابلة للتغيير وقت التشغيل: تُقرأ من res://runtime_settings.cfg
## (يمكن تحديث هذا الملف عبر update.pck). كل مفتاح في القسم [settings] يُطبَّق كما هو.
func _apply_runtime_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load("res://runtime_settings.cfg") != OK:
		return
	if not cf.has_section("settings"):
		return
	for k in cf.get_section_keys("settings"):
		ProjectSettings.set_setting(k, cf.get_value("settings", k))
