extends Node
## نقطة الإقلاع: يطبّق ملف التحديث (update.pck) إن وُجد وسليم، ثم يفتح التطبيق الفعلي.
## حماية: إن لم ينجح الإقلاع السابق بعد تطبيق التحديث نتجاهله ونحذفه (يعود التطبيق لنسخة الـ APK).

const PACK := "user://update.pck"
const STATE := "user://update_state.cfg"
const MAIN := "res://main.tscn"

func _ready() -> void:
	get_tree().change_scene_to_file.call_deferred(MAIN)
