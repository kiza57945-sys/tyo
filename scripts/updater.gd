class_name Updater
extends RefCounted
## يفحص GitHub عن update.pck أحدث، ينزّله ويتحقق منه، ويُطبَّق عند التشغيل التالي.

const BASE := "https://github.com/kiza57945-sys/tyo/releases/latest/download/"
const PACK := "user://update.pck"
const STATE := "user://update_state.cfg"
const APK_URL := BASE + "ZenoChat.apk"

## true إن كان الـ APK المثبّت أقدم من الحد الأدنى الذي تحتاجه التحديثات الحالية
static var apk_outdated := false

## يُستدعى بعد نجاح الإقلاع: يلغي علامة «قيد التجربة»
static func mark_boot_ok() -> void:
	var cf := ConfigFile.new()
	cf.load(STATE)
	if bool(cf.get_value("s", "pending", false)):
		cf.set_value("s", "pending", false)
		cf.save(STATE)

## يرجع true إن نُزّل تحديث جاهز
static func check(host: Node) -> bool:
	var meta := await _fetch(host, BASE + "update.json")
	if meta.is_empty():
		return false
	var info = JSON.parse_string(meta.get_string_from_utf8())
	if typeof(info) != TYPE_DICTIONARY:
		return false
	var code := int(info.get("code", 0))
	var sha := str(info.get("sha256", ""))
	apk_outdated = Api.apk_code() < int(info.get("min_apk", 0))
	if code <= Api.app_code() or sha.length() != 64:
		return false
	var cf := ConfigFile.new()
	cf.load(STATE)
	if str(cf.get_value("s", "sha256", "")) == sha:
		return false  # نُزّل مسبقاً وينتظر إعادة التشغيل
	if str(cf.get_value("s", "bad_sha", "")) == sha:
		return false  # هذه الحزمة فشل إقلاعها سابقاً على هذا الجهاز
	var data := await _fetch_fast(host, BASE + "update.pck")
	if data.size() < 1000:
		data = await _fetch(host, BASE + "update.pck")
	if data.size() < 1000:
		return false
	var tmp := "user://update_new.pck"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(data)
	f.close()
	if FileAccess.get_sha256(tmp) != sha:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(PACK))
	cf.set_value("s", "sha256", sha)
	cf.set_value("s", "pending", false)
	cf.save(STATE)
	return true

## تنزيل متوازٍ: نقسم الملف إلى أجزاء ونسحبها معاً بعدة اتصالات لاستغلال كامل سرعة الشبكة
const PARTS := 6

static func _fetch_fast(host: Node, url: String) -> PackedByteArray:
	var probe := HTTPRequest.new()
	probe.timeout = 60.0
	probe.max_redirects = 10
	probe.accept_gzip = false
	host.add_child(probe)
	if probe.request(url, ["Range: bytes=0-0"]) != OK:
		probe.queue_free()
		return PackedByteArray()
	var pr: Array = await probe.request_completed
	probe.queue_free()
	var total := 0
	if pr[0] == HTTPRequest.RESULT_SUCCESS and pr[1] == 206:
		for h in pr[2]:
			if str(h).to_lower().begins_with("content-range:"):
				total = int(str(h).get_slice("/", 1))
	if total < 400000:
		return PackedByteArray()
	var n := mini(PARTS, maxi(2, total / 300000))
	var size := int(ceil(float(total) / n))
	var st := {"left": n, "ok": true, "parts": []}
	st.parts.resize(n)
	for i in n:
		var a := i * size
		var b := mini(total - 1, a + size - 1)
		var http := HTTPRequest.new()
		http.timeout = 900.0
		http.max_redirects = 10
		http.accept_gzip = false
		http.download_chunk_size = 1048576
		host.add_child(http)
		var idx := i
		http.request_completed.connect(func(res, code, _h, body):
			if res == HTTPRequest.RESULT_SUCCESS and code == 206 and body.size() == b - a + 1:
				st.parts[idx] = body
			else:
				st.ok = false
			st.left -= 1
			http.queue_free())
		if http.request(url, ["Range: bytes=%d-%d" % [a, b]]) != OK:
			st.ok = false
			st.left -= 1
			http.queue_free()
	while st.left > 0:
		await host.get_tree().process_frame
	if not st.ok:
		return PackedByteArray()
	var out := PackedByteArray()
	for part in st.parts:
		out.append_array(part)
	return out

static func _fetch(host: Node, url: String) -> PackedByteArray:
	var http := HTTPRequest.new()
	http.timeout = 900.0  # شبكات بطيئة: لا نقطع التنزيل بعد 90 ثانية
	http.max_redirects = 10
	http.accept_gzip = false
	host.add_child(http)
	if http.request(url) != OK:
		http.queue_free()
		return PackedByteArray()
	var res: Array = await http.request_completed
	http.queue_free()
	return res[3] if res[0] == HTTPRequest.RESULT_SUCCESS and res[1] == 200 else PackedByteArray()
