class_name BgNotify
extends RefCounted
## إشعارات الرسائل والمكالمات والتطبيق مغلق: خدمة أندرويد أمامية (ZenoService) تسأل الخادم دورياً.
## تعمل فقط في نسخة APK التي فيها الخدمة؛ في غيرها لا تفعل شيئاً.

static var _cls = null
static var _tried := false

static func bridge():
	if not OS.has_feature("android"):
		return null
	if not _tried:
		_tried = true
		_cls = JavaClassWrapper.wrap("com.zenochat.app.ZenoBridge")
	return _cls

static func available() -> bool:
	return bridge() != null

static func enabled() -> bool:
	return bool(UI.pref("bg_notify", true))

static func device_token() -> String:
	var t := str(UI.pref("push_token", ""))
	if t.length() < 32:
		t = Crypto.new().generate_random_bytes(24).hex_encode()
		UI.set_pref("push_token", t)
	return t

## يُستدعى بعد تسجيل الدخول وعند فتح التطبيق
static func sync() -> void:
	var b = bridge()
	if b == null or Api.access == "":
		return
	if not enabled():
		b.stop()
		return
	OS.request_permission("android.permission.POST_NOTIFICATIONS")
	var tok := device_token()
	var uid := str(Api.me.get("id", ""))
	if str(UI.pref("push_registered_for", "")) != uid:
		if not await Api.register_push(tok):
			return
		UI.set_pref("push_registered_for", uid)
	b.start(Api.URL, Api.KEY, tok, bool(UI.pref("sound", true)), bool(UI.pref("vibrate", true)))
	b.setForeground(true)

static func stop() -> void:
	var b = bridge()
	if b != null:
		b.stop()
	UI.set_pref("push_registered_for", "")

static func set_foreground(fg: bool) -> void:
	var b = bridge()
	if b != null:
		b.setForeground(fg)

static func set_enabled(on: bool) -> void:
	UI.set_pref("bg_notify", on)
	if on:
		await sync()
	else:
		var b = bridge()
		if b != null:
			b.stop()

static func battery_ok() -> bool:
	var b = bridge()
	return b == null or bool(b.batteryExempt())

static func ask_battery() -> void:
	var b = bridge()
	if b != null:
		b.requestBatteryExemption()

static func open_autostart() -> void:
	var b = bridge()
	if b != null:
		b.openAutostartSettings()
