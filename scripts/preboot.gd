extends Node
## أول Autoload: يطبّق التحديث قبل تحميل UI وApi كي يشمل التحديث كل شيء.
## (سابقاً: نقطة الإقلاع: يطبّق ملف التحديث (update.pck) إن وُجد وسليم، ثم يفتح التطبيق الفعلي.
## حماية: إن لم ينجح الإقلاع السابق بعد تطبيق التحديث نتجاهله ونحذفه (يعود التطبيق لنسخة الـ APK).

const PACK := "user://update.pck"
const STATE := "user://update_state.cfg"

func _init() -> void:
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
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PACK))
			cf.set_value("s", "pending", false)
			cf.set_value("s", "sha256", "")
			cf.save(STATE)
