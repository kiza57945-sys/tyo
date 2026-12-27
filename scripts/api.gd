extends Node
## الاتصال بخادم Supabase عبر واجهة REST (لا حاجة لإضافات أندرويد)

const URL := "https://wewfvzshhbtyudngjjda.supabase.co"
const KEY := "sb_publishable_SlVHomOc76kbgTA1xt_XIQ_YdgUGdHJ"
const EMAIL_DOMAIN := "@users.majlis.app"
const SESSION_FILE := "user://session.cfg"
const ME_CACHE := "user://me.json"
const PROFILE_FIELDS := "id,username,display_name,avatar_url,is_bot,verified,role,bio,banned,restricted_until,restrict_reason"
const BOT_FIELDS := "id,username,display_name,avatar_url,is_bot,verified,role,bio,banned,hosted_template"
const ZENO_USERNAME := "zeno_ai"

var access := ""
var refresh_token := ""
var device_limit := false
var me := {}

# ---------------------------------------------------------------- الطلبات

## جودة الشبكة: متوسط زمن الاستجابة (مللي ثانية) وعدد الإخفاقات المتتالية
var net_ms := 400.0
var net_fails := 0

func slow() -> bool:
	return net_ms > 1800.0 or net_fails >= 2

## معامل إبطاء الاستطلاع عند ضعف الشبكة (يوفّر البيانات والبطارية)
func poll_factor() -> float:
	return 1.5 if slow() else 1.0

func _note_net(ms: float, ok: bool) -> void:
	if ok:
		net_ms = lerpf(net_ms, ms, 0.3)
		net_fails = 0
	else:
		net_fails += 1
	_banner(net_fails >= 2)

# ---------------------------------------------------------------- شريط "بلا اتصال"
var _bn_layer: CanvasLayer
var _bn_panel: PanelContainer
var _bn_on := false

func _banner(off: bool) -> void:
	if off == _bn_on:
		return
	_bn_on = off
	if _bn_layer == null:
		_bn_layer = CanvasLayer.new()
		_bn_layer.layer = 100
		add_child(_bn_layer)
		_bn_panel = PanelContainer.new()
		_bn_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bn_panel.add_theme_stylebox_override("panel", UI.box(Color(0.12, 0.12, 0.14, 0.92), 18, Color(1, 1, 1, 0.12), 1))
		var m := MarginContainer.new()
		for sd in ["left", "right"]:
			m.add_theme_constant_override("margin_" + sd, 16)
		for sd in ["top", "bottom"]:
			m.add_theme_constant_override("margin_" + sd, 6)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := UI.label("", 20, Color.WHITE)
		l.name = "L"
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(l)
		_bn_panel.add_child(m)
		_bn_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_bn_panel.position.y = 52.0
		_bn_layer.add_child(_bn_panel)
	var lab: Label = _bn_panel.find_child("L", true, false)
	if off:
		lab.text = "📴 لا يوجد اتصال — تعمل بالنسخة المحفوظة"
		_bn_panel.modulate.a = 1.0
		_bn_panel.show()
		_bn_panel.reset_size()
		_bn_panel.position.x = (get_viewport().get_visible_rect().size.x - _bn_panel.size.x) / 2.0
	else:
		lab.text = "✅ عاد الاتصال"
		_bn_panel.reset_size()
		_bn_panel.position.x = (get_viewport().get_visible_rect().size.x - _bn_panel.size.x) / 2.0
		var tw := create_tween()
		tw.tween_interval(1.4)
		tw.tween_property(_bn_panel, "modulate:a", 0.0, 0.4)
		tw.tween_callback(func(): if not _bn_on: _bn_panel.hide())

func _raw(method: int, path: String, body = null, extra := [], with_token := true) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 45.0 if slow() else 20.0
	add_child(http)
	var t0 := Time.get_ticks_msec()
	var headers := ["apikey: " + KEY, "Content-Type: application/json"]
	if with_token and access != "":
		headers.append("Authorization: Bearer " + access)
	headers.append_array(extra)
	var payload := "" if body == null else JSON.stringify(body)
	var err := http.request(URL + path, headers, method, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "code": 0, "data": null}
	var res: Array = await http.request_completed
	http.queue_free()
	var code: int = res[1]
	_note_net(float(Time.get_ticks_msec() - t0), res[0] == HTTPRequest.RESULT_SUCCESS and code > 0)
	var text: String = (res[3] as PackedByteArray).get_string_from_utf8()
	var data = JSON.parse_string(text) if text != "" else null
	return {"ok": res[0] == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300, "code": code, "data": data}

## طلب بتجديد الجلسة تلقائياً إذا انتهت صلاحيتها
var _inflight := {}      # مفتاح الطلب -> true أثناء التنفيذ
var _inflight_res := {}  # مفتاح الطلب -> آخر نتيجة

const SWR_RPC := ["status_feed", "my_communities", "discover_channels", "channel_insights", "my_conversations"]

func call_api(method: int, path: String, body = null, extra := []) -> Dictionary:
	# دمج الطلبات المتطابقة الجارية: انتظر نتيجة الطلب الأول بدل تكرار الإرسال
	var ck := ""
	if method == HTTPClient.METHOD_GET and extra.is_empty():
		ck = path
		if _inflight.has(ck):
			while _inflight.has(ck):
				await get_tree().process_frame
			if _inflight_res.has(ck):
				return _inflight_res[ck]
		_inflight[ck] = true
	# نتيجة فورية من الكاش مع تحديث بالخلفية (عند ضعف الشبكة فقط) للقوائم الثقيلة
	if slow() and method == HTTPClient.METHOD_POST and path.begins_with("/rest/v1/rpc/") and path.substr(13) in SWR_RPC:
		var sk := _rc_key(method, path, body)
		var cached = _rc_get(sk) if sk != "" else null
		if cached != null:
			_refresh_bg(method, path, body, extra, sk)
			return {"ok": true, "code": 200, "data": cached, "stale": true}
	var res := await _call_api_inner(method, path, body, extra)
	if ck != "":
		_inflight_res[ck] = res
		_inflight.erase(ck)
	return res

func _refresh_bg(method: int, path: String, body, extra, key: String) -> void:
	var r: Dictionary = await _raw(method, path, body, extra)
	if r.ok:
		_rc_put(key, r.data)

func _call_api_inner(method: int, path: String, body = null, extra := []) -> Dictionary:
	var r: Dictionary = await _raw(method, path, body, extra)
	# إعادة محاولة تلقائية لطلبات القراءة عند ضعف الشبكة (دون تكرار الطلبات التي تغيّر بيانات)
	if method == HTTPClient.METHOD_GET:
		var tries := 0
		while (r.code == 0 or r.code >= 500) and tries < 2:
			tries += 1
			await get_tree().create_timer(0.5 * tries).timeout
			r = await _raw(method, path, body, extra)
	if r.code == 401 and refresh_token != "":
		if await refresh():
			r = await _raw(method, path, body, extra)
	var key := _rc_key(method, path, body)
	if key != "":
		if r.ok:
			_rc_put(key, r.data)
		elif r.code == 0 or r.code >= 500:
			var c = _rc_get(key)
			if c != null:
				return {"ok": true, "code": 200, "data": c, "stale": true}
	return r

# ---------------------------------------------------------------- كاش القراءة (يعمل دون إنترنت)
const RC_DIR := "user://rc"
const RC_RPC := ["status_feed", "my_communities", "discover_channels", "poll_results", "chat_stats", "channel_insights", "status_viewers", "list_ticks", "my_conversations"]
var _rc_puts := 0

func _rc_key(method: int, path: String, body) -> String:
	if path.contains("/auth/") or path.contains("/storage/") or path.contains("/messages?"):
		return ""
	if method == HTTPClient.METHOD_GET:
		return path.md5_text()
	if method == HTTPClient.METHOD_POST and path.begins_with("/rest/v1/rpc/") and path.substr(13) in RC_RPC:
		return (path + JSON.stringify(body)).md5_text()
	return ""

func _rc_put(key: String, data) -> void:
	var txt := JSON.stringify(data)
	if txt.length() > 300000:
		return
	DirAccess.make_dir_recursive_absolute(RC_DIR)
	var f := FileAccess.open("%s/%s.json" % [RC_DIR, key], FileAccess.WRITE)
	if f != null:
		f.store_string(txt)
		f.close()
	_rc_puts += 1
	if _rc_puts % 40 == 0:
		_rc_prune()

func _rc_get(key: String):
	var p := "%s/%s.json" % [RC_DIR, key]
	if not FileAccess.file_exists(p):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(p))

func _rc_prune() -> void:
	var files: Array = []
	for fn in DirAccess.get_files_at(RC_DIR):
		files.append([FileAccess.get_modified_time(RC_DIR + "/" + fn), fn])
	if files.size() <= 200:
		return
	files.sort()
	for i in files.size() - 200:
		DirAccess.remove_absolute(RC_DIR + "/" + files[i][1])

func _rc_clear() -> void:
	if DirAccess.dir_exists_absolute(RC_DIR):
		for fn in DirAccess.get_files_at(RC_DIR):
			DirAccess.remove_absolute(RC_DIR + "/" + fn)

# ---------------------------------------------------------------- صندوق الصادر الدائم (رسائل كُتبت بلا إنترنت)
const OB_FILE := "user://outbox.json"
var _ob: Array = []
var _ob_loaded := false
var _ob_busy := false
var open_conv := ""   # المحادثة المفتوحة حالياً (ترسل صندوقها بنفسها)

func _ob_load() -> void:
	if _ob_loaded:
		return
	_ob_loaded = true
	if FileAccess.file_exists(OB_FILE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(OB_FILE))
		if typeof(d) == TYPE_ARRAY:
			_ob = d

func _ob_save() -> void:
	var f := FileAccess.open(OB_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_ob))
		f.close()

func ob_add(conv: String, text: String, reply := 0) -> int:
	_ob_load()
	var uid := int(Time.get_unix_time_from_system() * 1000.0) % 1000000000 + _ob.size()
	_ob.append({"uid": uid, "conv": conv, "text": text, "reply": reply})
	_ob_save()
	return uid

func ob_done(uid: int) -> void:
	_ob_load()
	for i in _ob.size():
		if int(_ob[i].uid) == uid:
			_ob.remove_at(i)
			_ob_save()
			return

func ob_for(conv: String) -> Array:
	_ob_load()
	return _ob.filter(func(e): return str(e.conv) == conv)

## يرسل الرسائل المعلّقة لمحادثات غير مفتوحة (الشاشة المفتوحة ترسل رسائلها بنفسها)
func ob_flush_others(open_conv := "") -> void:
	_ob_load()
	if _ob_busy or _ob.is_empty() or net_fails >= 2:
		return
	_ob_busy = true
	for e in _ob.duplicate():
		if str(e.conv) == open_conv or str(e.conv) == Api.open_conv:
			continue
		var id: int = await send_message(str(e.conv), str(e.text), "text", "", int(e.get("reply", 0)))
		if id > 0:
			ob_done(int(e.uid))
		else:
			break
	_ob_busy = false

# ---------------------------------------------------------------- الجلسة

func load_session() -> bool:
	var cf := ConfigFile.new()
	if cf.load(SESSION_FILE) != OK:
		return false
	access = cf.get_value("s", "access", "")
	refresh_token = cf.get_value("s", "refresh", "")
	return access != "" and refresh_token != ""

func _save_session() -> void:
	var cf := ConfigFile.new()
	cf.set_value("s", "access", access)
	cf.set_value("s", "refresh", refresh_token)
	cf.save(SESSION_FILE)

func _take_tokens(data) -> bool:
	if typeof(data) != TYPE_DICTIONARY or not data.has("access_token"):
		return false
	access = data.access_token
	refresh_token = data.get("refresh_token", "")
	_save_session()
	_acc_update()
	return true

func refresh() -> bool:
	var r: Dictionary = await _raw(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=refresh_token",
		{"refresh_token": refresh_token}, [], false)
	if r.ok and _take_tokens(r.data):
		return true
	return false

# ---------------------------------------------------------------- حسابات متعددة
const ACC_FILE := "user://accounts.json"

func accounts() -> Array:
	var f := FileAccess.open(ACC_FILE, FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_ARRAY:
			return d
	return []

func _acc_save(a: Array) -> void:
	var f := FileAccess.open(ACC_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(a))

## يحدّث/يضيف الحساب الحالي في القائمة (يُستدعى كلما تغيّر رمز التحديث)
func _acc_update() -> void:
	if me.is_empty() or refresh_token == "":
		return
	var a := accounts()
	var e := {"id": str(me.get("id", "")), "username": str(me.get("username", "")), "name": str(me.get("display_name", "")), "refresh": refresh_token}
	for i in a.size():
		if str(a[i].get("id", "")) == e.id:
			a[i] = e
			_acc_save(a)
			return
	a.append(e)
	_acc_save(a)

func _acc_remove(uid: String) -> void:
	var a := accounts().filter(func(x): return str(x.get("id", "")) != uid)
	_acc_save(a)

func _wipe_local() -> void:
	BgNotify.stop()
	DirAccess.remove_absolute("user://convs.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ME_CACHE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OB_FILE))
	_ob.clear()
	_rc_clear()
	access = ""
	refresh_token = ""
	me = {}
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_FILE))

## الانتقال لحساب محفوظ آخر. يرجع true عند النجاح
func switch_account(uid: String) -> bool:
	var target := {}
	for e in accounts():
		if str(e.get("id", "")) == uid:
			target = e
	if target.is_empty():
		return false
	_acc_update()
	_wipe_local()
	refresh_token = str(target.refresh)
	if await refresh() and await load_me():
		_acc_update()
		return true
	_acc_remove(uid)
	return false

## الاحتفاظ بالحساب الحالي والذهاب لتسجيل دخول حساب آخر
func park_account() -> void:
	_acc_update()
	_wipe_local()

func logout() -> void:
	_acc_remove(str(me.get("id", "")))
	BgNotify.stop()
	DirAccess.remove_absolute("user://convs.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ME_CACHE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OB_FILE))
	_ob.clear()
	_rc_clear()
	access = ""
	refresh_token = ""
	me = {}
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_FILE))

## يرجع "" عند النجاح أو رسالة الخطأ بالعربية
func login(username: String, password: String) -> String:
	var r: Dictionary = await _raw(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=password",
		{"email": username.strip_edges().to_lower() + EMAIL_DOMAIN, "password": password}, [], false)
	if r.code == 0:
		return "تعذر الاتصال بالإنترنت"
	if r.code == 400 or r.code == 401:
		return "اسم المستخدم أو كلمة المرور غير صحيحة"
	if not r.ok or not _take_tokens(r.data):
		return "حدث خطأ، حاول مرة أخرى"
	if not await load_me():
		if device_limit:
			return "لا يمكن إنشاء أكثر من حسابين على الجهاز نفسه"
		return "تعذر تحميل حسابك"
	return ""

## خطوتا التحقق من البريد قبل إنشاء الحساب: action = start | verify
func signup_mail(action: String, email: String, code := "") -> Dictionary:
	var r: Dictionary = await _raw(HTTPClient.METHOD_POST, "/functions/v1/signup", {"action": action, "email": email.strip_edges().to_lower(), "code": code}, [], false)
	if r.code == 0:
		return {"error": "offline"}
	return r.data if typeof(r.data) == TYPE_DICTIONARY else {"error": "failed"}

func signup(username: String, password: String, display: String, email := "", ticket := "") -> String:
	var r: Dictionary = await _raw(HTTPClient.METHOD_POST, "/functions/v1/signup", {
		"username": username.strip_edges().to_lower(), "password": password,
		"display_name": display.strip_edges(), "email": email.strip_edges().to_lower(), "ticket": ticket}, [], false)
	if r.code == 0:
		return "تعذر الاتصال بالإنترنت"
	if not r.ok:
		var e := ""
		if typeof(r.data) == TYPE_DICTIONARY:
			e = str(r.data.get("error", ""))
		match e:
			"username_taken": return "اسم المستخدم محجوز، اختر غيره"
			"bad_username": return "اسم المستخدم: 3 إلى 20 حرفاً إنجليزياً صغيراً أو أرقاماً أو _"
			"bad_password": return "كلمة المرور: 6 أحرف على الأقل"
			"email_required": return "البريد الإلكتروني مطلوب"
			"email_not_verified": return "انتهت صلاحية تحقق البريد، أعد المحاولة"
			"email_taken": return "هذا البريد مستخدم في حساب آخر"
			_: return "تعذر إنشاء الحساب، حاول مرة أخرى"
	return await login(username, password)

func load_me() -> bool:
	var uid := _user_id()
	if uid == "":
		return false
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET, "/rest/v1/profiles?id=eq.%s&select=%s" % [uid, PROFILE_FIELDS])
	if r.ok and typeof(r.data) == TYPE_ARRAY and r.data.size() > 0:
		me = r.data[0]
		# حماية من التحايل على الحظر: ربط الحساب بالجهاز، فأي حساب جديد على جهاز محظور يُحظر
		var dv = await rpc_data("register_device", {"did": OS.get_unique_id()})
		device_limit = false
		if typeof(dv) == TYPE_DICTIONARY and bool(dv.get("banned", false)):
			me["banned"] = true
		if typeof(dv) == TYPE_DICTIONARY and bool(dv.get("limit", false)):
			device_limit = true
			me = {}
			access = ""
			refresh_token = ""
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_FILE))
			return false
		var f := FileAccess.open(ME_CACHE, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(me))
		_acc_update()
		return true
	# بلا إنترنت أو خطأ خادم مؤقت: نعمل بالنسخة المحفوظة بدل تسجيل الخروج
	if r.code == 0 or r.code >= 500:
		var f2 := FileAccess.open(ME_CACHE, FileAccess.READ)
		if f2:
			var d = JSON.parse_string(f2.get_as_text())
			if typeof(d) == TYPE_DICTIONARY and str(d.get("id", "")) == uid:
				me = d
				return true
	return false

## معرّف المستخدم من حقل sub في الرمز
func _user_id() -> String:
	var parts := access.split(".")
	if parts.size() < 2:
		return ""
	var b64 := parts[1].replace("-", "+").replace("_", "/")
	while b64.length() % 4 != 0:
		b64 += "="
	var json = JSON.parse_string(Marshalls.base64_to_raw(b64).get_string_from_utf8())
	return str(json.get("sub", "")) if typeof(json) == TYPE_DICTIONARY else ""

# ---------------------------------------------------------------- البيانات

## بحث باسم المستخدم الكامل فقط (الخصوصية: لا يظهر الجميع للجميع)
func search_users(q: String) -> Array:
	var clean := ""
	for ch in q.strip_edges().to_lower().trim_prefix("@"):
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
			clean += ch
	if clean.length() < 3:
		return []
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/find_user", {"uname": clean})
	if r.ok and typeof(r.data) == TYPE_DICTIONARY and r.data.has("id"):
		return [r.data]
	return []

## كل محادثاتي (دالة واحدة في الخادم). كل عنصر جاهز للعرض
func my_conversations() -> Array:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/my_conversations", {})
	if not r.ok or typeof(r.data) != TYPE_ARRAY:
		return []
	var out := []
	for c in r.data:
		out.append(conv_from_row(c))
	return out

## يحوّل صف الخادم إلى القاموس الذي تستخدمه الشاشات
func conv_from_row(c: Dictionary) -> Dictionary:
	var kind := str(c.get("kind", "direct"))
	var other: Dictionary = c.get("other") if typeof(c.get("other")) == TYPE_DICTIONARY else {}
	var title := str(c.get("name", "")) if c.get("name") != null else ""
	if kind == "direct":
		title = str(other.get("display_name", other.get("username", "")))
	elif title == "":
		title = "قناة" if kind == "channel" else "مجموعة"
	var lk := str(c.get("last_kind", "text")) if c.get("last_kind") != null else ""
	var last := ""
	if c.get("last_id") != null:
		match lk:
			"image": last = "📷 صورة"
			"sticker": last = "🙂 ملصق"
			"capsule": last = "⏳ كبسولة زمنية"
			"system": last = "ℹ️ " + Markup.system_text({"body": str(c.get("last_body", "")), "profiles": null})
			"audio": last = "🎤 رسالة صوتية"
			"file": last = "📎 " + str(c.get("last_body", "ملف"))
			_: last = str(c.get("last_body", ""))
	return {"id": str(c.id), "kind": kind, "is_group": kind != "direct", "title": title,
		"display_name": title, "username": str(other.get("username", title)),
		"avatar_url": (c.get("avatar_url") if kind != "direct" else other.get("avatar_url", null)), "is_bot": other.get("is_bot", false),
		"verified": (bool(c.get("verified", false)) if kind != "direct" else other.get("verified", false)), "role": other.get("role", "user"),
		"other_id": str(other.get("id", "")), "bio": other.get("bio", null),
		"description": c.get("description", null), "handle": c.get("handle", null),
		"is_public": c.get("is_public", false), "send_policy": str(c.get("send_policy", "all")), "edit_policy": str(c.get("edit_policy", "admins")), "add_policy": str(c.get("add_policy", "admins")), "pinned_id": int(c.get("pinned_id")) if c.get("pinned_id") != null else 0, "my_role": str(c.get("my_role", "member")),
		"members": int(c.get("members", 0)), "unread": int(c.get("unread", 0)),
		"last": last, "time": str(c.get("last_at", ""))}

## كود دعوة المحادثة (للمالك/المشرف). يرجع "" عند الفشل
func invite_code(conv: String, reset := false) -> String:
	var d = await rpc_data("invite_code_for", {"conv": conv, "reset": reset})
	return str(d) if d != null else ""

## انضمام بكود دعوة. يرجع {id,...} أو {} عند الفشل
var join_pending := false
func join_by_invite(code: String) -> Dictionary:
	join_pending = false
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/join_by_invite", {"code": code})
	if not r.ok:
		join_pending = str(r.data).contains("pending approval")
		return {}
	return r.data if typeof(r.data) == TYPE_DICTIONARY else {}

## إعدادات المجموعة الإضافية: {join_approval, history_for_new, review_mode}
func group_flags(conv: String) -> Dictionary:
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET, "/rest/v1/conversations?id=eq.%s&select=join_approval,history_for_new,review_mode" % conv)
	if r.ok and typeof(r.data) == TYPE_ARRAY and r.data.size() > 0:
		return r.data[0]
	return {"join_approval": false, "history_for_new": true, "review_mode": false}

## يرفع صورة مجموعة/قناة ويحفظها. يرجع "" أو رسالة خطأ
func upload_conv_avatar(conv: String, jpg: PackedByteArray) -> String:
	var path := "/storage/v1/object/avatars/%s/avatar.jpg" % conv
	var res: Dictionary = await _upload(path, jpg)
	if res.code == 401 and refresh_token != "" and await refresh():
		res = await _upload(path, jpg)
	if res.code == 0:
		return "تعذر الاتصال بالإنترنت"
	if not res.ok:
		return "تعذر رفع الصورة"
	var url := "%s/storage/v1/object/public/avatars/%s/avatar.jpg?v=%d" % [URL, conv, int(Time.get_unix_time_from_system())]
	if not await rpc_ok("set_conversation_avatar", {"conv": conv, "url": url}):
		return "تم رفع الصورة لكن تعذر حفظها"
	return url

const FILE_TYPES := {"pdf": "application/pdf", "zip": "application/zip", "txt": "text/plain", "doc": "application/msword",
	"docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document", "xls": "application/vnd.ms-excel",
	"xlsx": "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
	"pptx": "application/vnd.openxmlformats-officedocument.presentationml.presentation",
	"wav": "audio/wav", "mp3": "audio/mpeg", "m4a": "audio/mp4", "ogg": "audio/ogg", "mp4": "video/mp4"}

## يرفع ملفاً (حتى 20MB). يرجع المسار أو "" أو يرجع نصاً يبدأ بـ "!" للخطأ
func upload_file(conv: String, bytes: PackedByteArray, ext: String) -> String:
	ext = ext.to_lower()
	if not FILE_TYPES.has(ext):
		return "!هذا النوع غير مدعوم (pdf, zip, txt, docx, xlsx, pptx, mp3, mp4)"
	if bytes.size() > 50 * 1024 * 1024:
		return "!الحد الأقصى للملف 50MB"
	var path := "%s/%s-%d.%s" % [conv, me.get("id", ""), int(Time.get_unix_time_from_system() * 1000), ext]
	var res: Dictionary = await _upload("/storage/v1/object/chat-media/" + path, bytes, false, FILE_TYPES[ext])
	if res.code == 401 and refresh_token != "" and await refresh():
		res = await _upload("/storage/v1/object/chat-media/" + path, bytes, false, FILE_TYPES[ext])
	return path if res.ok else ""

## رابط مؤقت (10 دقائق) لتنزيل ملف خاص
func file_url(path: String) -> String:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/storage/v1/object/sign/chat-media/" + path, {"expiresIn": 600})
	if r.ok and typeof(r.data) == TYPE_DICTIONARY and r.data.has("signedURL"):
		var u := str(r.data.signedURL)
		return URL + ("/storage/v1" if not u.begins_with("/storage") else "") + u
	return ""

func react(mid: int, emoji: String) -> bool:
	return await rpc_ok("react", {"mid": mid, "e": emoji})

## تفاعلات رسائل: {message_id: {emoji: [user_ids]}}
func reactions(ids: Array) -> Dictionary:
	if ids.is_empty():
		return {}
	var path := "/rest/v1/message_reactions?select=message_id,emoji,user_id&message_id=in.(%s)" % ",".join(PackedStringArray(ids.map(func(i): return str(i))))
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET, path)
	var out := {}
	if r.ok and typeof(r.data) == TYPE_ARRAY:
		for x in r.data:
			var k := int(x.message_id)
			if not out.has(k):
				out[k] = {}
			if not out[k].has(x.emoji):
				out[k][x.emoji] = []
			out[k][x.emoji].append(str(x.user_id))
	return out

func set_group_settings(conv: String, send_p: String, edit_p: String, add_p: String) -> bool:
	return await rpc_ok("set_group_settings", {"conv": conv, "send_p": send_p, "edit_p": edit_p, "add_p": add_p})

func pin_message(conv: String, mid) -> bool:
	return await rpc_ok("pin_message", {"conv": conv, "mid": mid})

func start_direct(other_id: String) -> String:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/start_direct_chat", {"other_user": other_id})
	return str(r.data) if r.ok and r.data != null else ""

func create_group(group_name: String, ids: Array) -> String:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/create_group_chat",
		{"group_name": group_name, "member_ids": ids})
	return str(r.data) if r.ok and r.data != null else ""

## ينشئ قناة. يرجع {id} أو {err}
func create_channel(chan_name: String, desc: String, handle: String, is_public: bool) -> Dictionary:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/create_channel",
		{"chan_name": chan_name, "chan_desc": desc, "chan_handle": handle, "chan_public": is_public})
	if r.ok and r.data != null:
		return {"id": str(r.data)}
	var m := _err_text(r)
	if m.contains("handle taken"):
		return {"err": "هذا المعرّف محجوز، اختر غيره"}
	if m.contains("bad handle") or m.contains("needs a handle"):
		return {"err": "المعرّف: 3 إلى 30 حرفاً إنجليزياً صغيراً أو أرقاماً أو _"}
	if m.contains("channel limit"):
		return {"err": "وصلت للحد الأقصى من القنوات"}
	return {"err": "تعذر إنشاء القناة"}

func _err_text(r: Dictionary) -> String:
	if typeof(r.data) == TYPE_DICTIONARY:
		return str(r.data.get("message", ""))
	return ""

## RPC عامة. ترجع true عند النجاح
func rpc_ok(fn: String, body := {}) -> bool:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/" + fn, body)
	return r.ok

func rpc_data(fn: String, body := {}):
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/" + fn, body)
	return r.data if r.ok else null

func discover_channels(q: String) -> Array:
	var d = await rpc_data("discover_channels", {"q": q})
	return d if typeof(d) == TYPE_ARRAY else []

## الانضمام برابط (https أو zenochat://) أو كود. يرجع المحادثة جاهزة للفتح أو {}
func invite_code_from(text: String) -> String:
	var code := text.strip_edges()
	if code.contains("c="):
		code = code.get_slice("c=", 1).get_slice("&", 0)
	else:
		code = code.rstrip("/").get_slice("/", code.rstrip("/").get_slice_count("/") - 1)
	return code if code.length() >= 6 else ""

## معاينة الدعوة دون انضمام: {kind,name,members,already} أو {}
func invite_preview(code: String) -> Dictionary:
	var d = await rpc_data("invite_preview", {"code": code})
	return d if typeof(d) == TYPE_DICTIONARY else {}

func join_by_link(text: String) -> Dictionary:
	var code := invite_code_from(text)
	if code == "":
		return {}
	var r: Dictionary = await join_by_invite(code)
	if r.is_empty() or r.get("id") == null:
		return {}
	for c in await my_conversations():
		if str(c.id) == str(r.id):
			return c
	return {}

func join_channel(id: String) -> bool:
	return await rpc_ok("join_channel", {"conv": id})

func leave_conversation(id: String) -> bool:
	return await rpc_ok("leave_conversation", {"conv": id})

func delete_conversation(id: String) -> bool:
	return await rpc_ok("delete_conversation", {"conv": id})

func add_members(id: String, ids: Array) -> bool:
	return await rpc_ok("add_members", {"conv": id, "ids": ids})

func remove_member(id: String, uid: String) -> bool:
	return await rpc_ok("remove_member", {"conv": id, "target": uid})

func set_member_role(id: String, uid: String, role: String) -> bool:
	return await rpc_ok("set_member_role", {"conv": id, "target": uid, "new_role": role})

func update_conversation(id: String, new_name: String, desc: String) -> bool:
	return await rpc_ok("update_conversation", {"conv": id, "new_name": new_name, "new_desc": desc})

func delete_message(mid: int) -> bool:
	return await rpc_ok("delete_message", {"mid": mid})

func edit_message(mid: int, new_body: String) -> bool:
	return await rpc_ok("edit_message", {"mid": mid, "new_body": new_body})

func heartbeat() -> void:
	await rpc_ok("heartbeat")

func set_typing(conv: String) -> void:
	await rpc_ok("set_typing", {"conv": conv})

## حالة المحادثة: {typing:[أسماء], peer_read, last_seen, blocked, blocked_me, other_id}
func chat_status(conv: String) -> Dictionary:
	var d = await rpc_data("chat_status", {"conv": conv})
	return d if typeof(d) == TYPE_DICTIONARY else {}

func block_user(uid: String, val: bool) -> bool:
	return await rpc_ok("block_user", {"target": uid, "val": val})

func mark_read(conv: String, up_to: int) -> void:
	await rpc_ok("mark_read", {"conv": conv, "up_to": up_to})

## أعضاء محادثة مع أدوارهم
func members(conv: String) -> Array:
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET,
		"/rest/v1/conversation_members?conversation_id=eq.%s&select=user_id,role,profiles(%s)&order=joined_at.asc&limit=500" % [conv, PROFILE_FIELDS])
	return r.data if r.ok and typeof(r.data) == TYPE_ARRAY else []

var _zeno_id := ""

## معرّف Zeno AI (يُجلب مرة واحدة)
func zeno_id() -> String:
	if _zeno_id == "":
		var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/find_user", {"uname": ZENO_USERNAME})
		if r.ok and typeof(r.data) == TYPE_DICTIONARY and r.data.has("id"):
			_zeno_id = str(r.data.id)
	return _zeno_id

## محادثتي المباشرة مع Zeno AI، جاهزة للفتح. يرجع {} عند الفشل
func zeno_conversation() -> Dictionary:
	var zid := await zeno_id()
	if zid == "":
		return {}
	var cid := await start_direct(zid)
	if cid == "":
		return {}
	return {"id": cid, "kind": "direct", "is_group": false, "title": "Zeno AI", "display_name": "Zeno AI",
		"username": ZENO_USERNAME, "avatar_url": null, "is_bot": true, "verified": true, "role": "user",
		"other_id": zid, "my_role": "member", "members": 2}

## محادثتي المباشرة مع ZUne AI (بوت أساسي يعمل على الخادم). يرجع {} عند الفشل
func zune_conversation() -> Dictionary:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/find_user", {"uname": "zune_ai"})
	if not r.ok or typeof(r.data) != TYPE_DICTIONARY or not r.data.has("id"):
		return {}
	var zid := str(r.data.id)
	var cid := await start_direct(zid)
	if cid == "":
		return {}
	return {"id": cid, "kind": "direct", "is_group": false, "title": "Zeno AI", "display_name": "Zeno AI",
		"username": "zune_ai", "avatar_url": null, "is_bot": true, "verified": true, "role": "user",
		"other_id": zid, "my_role": "member", "members": 2}

## محادثتي مع BotFather (صانع البوتات)
## يغيّر صورة بوت أملكه (يُرفع في مجلدي ثم يُحفظ رابطه عبر RPC للمالك). يرجع "" أو رسالة خطأ
func upload_bot_avatar(bot: Dictionary, jpg: PackedByteArray) -> String:
	var uid: String = me.get("id", "")
	var path := "/storage/v1/object/avatars/%s/bot_%s.jpg" % [uid, str(bot.get("id", ""))]
	var res: Dictionary = await _upload(path, jpg)
	if res.code == 401 and refresh_token != "" and await refresh():
		res = await _upload(path, jpg)
	if res.code == 0:
		return "تعذر الاتصال بالإنترنت"
	if not res.ok:
		return "تعذر رفع الصورة"
	var url := "%s/storage/v1/object/public/avatars/%s/bot_%s.jpg?v=%d" % [URL, uid, str(bot.get("id", "")), int(Time.get_unix_time_from_system())]
	if not await rpc_ok("set_bot_avatar", {"bot": str(bot.get("id", "")), "url": url}):
		return "تم رفع الصورة لكن تعذر حفظها"
	return ""

## كبسولة زمنية: رسالة نصها محفوظ في الخادم ولا تُكشف قبل الموعد
func send_capsule(conv: String, text: String, unlock_ts: int) -> int:
	var mid := await send_message(conv, str(unlock_ts), "capsule")
	if mid <= 0:
		return 0
	if not await rpc_ok("capsule_set", {"mid": mid, "txt": text}):
		await delete_message(mid)
		return 0
	return mid

## نص الكبسولة، أو null إن لم يحن موعدها
func open_capsule(mid: int):
	return await rpc_data("capsule_open", {"mid": mid})

## محادثة مباشرة مع بوت أملكه (من شاشة بوتاتي)
func bot_conversation(b: Dictionary) -> Dictionary:
	var cid := await start_direct(str(b.get("id", "")))
	if cid == "":
		return {}
	return {"id": cid, "kind": "direct", "is_group": false, "title": str(b.get("display_name", "")),
		"display_name": str(b.get("display_name", "")), "username": str(b.get("username", "")),
		"avatar_url": b.get("avatar_url"), "is_bot": true, "verified": bool(b.get("verified", false)),
		"role": "user", "other_id": str(b.get("id", "")), "my_role": "member", "members": 2}

## قائمة بوتاتي المخزّنة محلياً (تظهر فوراً مع النت الضعيف)
func cached_bots() -> Array:
	var cf := ConfigFile.new()
	if cf.load("user://mybots.cfg") != OK:
		return []
	var v = cf.get_value("b", "list", [])
	return v if typeof(v) == TYPE_ARRAY else []

func save_bots_cache(bots: Array) -> void:
	var cf := ConfigFile.new()
	cf.set_value("b", "list", bots)
	cf.save("user://mybots.cfg")

func botfather_conversation() -> Dictionary:
	await call_api(HTTPClient.METHOD_POST, "/functions/v1/botfather", {"action": "setup"})
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/find_user", {"uname": "botfather"})
	if not r.ok or typeof(r.data) != TYPE_DICTIONARY or not r.data.has("id"):
		return {}
	var cid := await start_direct(str(r.data.id))
	if cid == "":
		return {}
	return {"id": cid, "kind": "direct", "is_group": false, "title": "BotFather", "display_name": "BotFather",
		"username": "botfather", "avatar_url": null, "is_bot": true, "verified": true, "role": "user",
		"other_id": str(r.data.id), "my_role": "member", "members": 2}

# ---------------------------------------------------------------- المطوّر

func is_dev() -> bool:
	return str(me.get("role", "")) == "developer"

func dev_stats() -> Dictionary:
	var d = await rpc_data("dev_stats")
	return d if typeof(d) == TYPE_DICTIONARY else {}

func dev_users(q: String) -> Array:
	var d = await rpc_data("dev_list_users", {"q": q})
	return d if typeof(d) == TYPE_ARRAY else []

func dev_set_conv_verified(conv: String, val: bool) -> bool:
	return await rpc_ok("dev_set_conv_verified", {"conv": conv, "val": val})

func dev_set_verified(uid: String, val: bool) -> bool:
	return await rpc_ok("dev_set_verified", {"target": uid, "val": val})

func dev_set_banned(uid: String, val: bool) -> bool:
	return await rpc_ok("dev_set_banned", {"target": uid, "val": val})

## الرسائل الأحدث من after_id. عند 0 تُجلب آخر 60 رسالة.
func fetch_messages(conv: String, after_id: int) -> Array:
	var sel := "id,body,kind,media_path,buttons,reply_to,edited_at,expires_at,created_at,sender_id,profiles(username,display_name,avatar_url,is_bot,verified,role)"
	var path := "/rest/v1/messages?conversation_id=eq.%s&select=%s" % [conv, sel]
	if after_id == 0:
		path += "&order=id.desc&limit=60"
	else:
		path += "&id=gt.%d&order=id.asc&limit=200" % after_id
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET, path)
	if not r.ok or typeof(r.data) != TYPE_ARRAY:
		return []
	var arr: Array = r.data
	if after_id == 0:
		arr.reverse()
	return arr

## يرسل رسالة (text/image/sticker). يرجع معرّفها، أو 0 عند الفشل
func send_message(conv: String, body: String, kind := "text", media_path := "", reply_to := 0) -> int:
	var payload := {"conversation_id": conv, "body": body, "kind": kind}
	if reply_to > 0:
		payload["reply_to"] = reply_to
	if media_path != "":
		payload["media_path"] = media_path
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/messages", payload, ["Prefer: return=representation"])
	if r.ok and typeof(r.data) == TYPE_ARRAY and r.data.size() > 0:
		return int(r.data[0].id)
	if str(r.data).contains("restricted"):
		await load_me()
		UI.toast("حسابك مقيّد مؤقتاً ولا يمكنك الإرسال الآن")
	return 0

## الثواني المتبقية على التقييد (0 إن لم يكن مقيّداً)
func restricted_left() -> int:
	var ru := str(me.get("restricted_until", ""))
	if ru == "" or ru == "null":
		return 0
	var left := Time.get_unix_time_from_datetime_string(ru.substr(0, 19)) - Time.get_unix_time_from_system()
	return maxi(0, int(left))

func dev_set_restrict(uid: String, hrs: int) -> bool:
	return await rpc_ok("dev_set_restrict", {"target": uid, "hrs": hrs})

## عناصر قائمة المطوّر الخاصة بالتقييد واستثناء الموثّقين
func dev_extra_items(uid: String, verified: bool, done: Callable) -> Array:
	var f = await rpc_data("dev_user_flags", {"target": uid})
	var items := []
	var restricted := typeof(f) == TYPE_DICTIONARY and str(f.get("restricted_until", "")) != "" and str(f.get("restricted_until", "")) != "null"
	if restricted:
		items.append({"text": "رفع التقييد", "icon": "check", "cb": func(): done.call(await dev_set_restrict(uid, 0))})
	else:
		items.append({"text": "تقييد ساعة", "icon": "x", "cb": func(): done.call(await dev_set_restrict(uid, 1))})
		items.append({"text": "تقييد 24 ساعة", "icon": "x", "cb": func(): done.call(await dev_set_restrict(uid, 24))})
	if verified:
		var off := typeof(f) == TYPE_DICTIONARY and bool(f.get("no_exempt", false))
		items.append({"text": "إعادة استثناء الموثّق من الحظر الآلي" if off else "سحب استثناء الموثّق من الحظر الآلي", "icon": "shield-check", "cb": func(): done.call(await rpc_ok("dev_set_exempt", {"target": uid, "val": off}))})
	return items

## يطلب من Zeno AI الرد على رسالة (الخادم يقرر إن كانت موجهة له). لا ننتظر النتيجة
## يرجع رقم الرسالة التي حدّثها قالب بوت مستضاف (أو 0)
func press_button(message_id: int, data: String, in_botfather: bool, hosted := false) -> int:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/press_button", {"mid": message_id, "btn_data": data})
	if in_botfather and r.ok:
		await call_api(HTTPClient.METHOD_POST, "/functions/v1/botfather", {"callback_id": int(r.data)})
	elif hosted and r.ok:
		var rr: Dictionary = await call_api(HTTPClient.METHOD_POST, "/functions/v1/bot-runner", {"callback_id": int(r.data)})
		if rr.ok and typeof(rr.data) == TYPE_DICTIONARY:
			return int(rr.data.get("updated", 0))
	return 0

## قوالب البوتات المستضافة على الخادم (xo / decor / marid)
func ask_runner(message_id: int) -> void:
	await call_api(HTTPClient.METHOD_POST, "/functions/v1/bot-runner", {"message_id": message_id})

func message_by_id(id: int) -> Dictionary:
	var sel := "id,body,kind,media_path,buttons,reply_to,edited_at,expires_at,created_at,sender_id,profiles(username,display_name,avatar_url,is_bot,verified,role)"
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET, "/rest/v1/messages?id=eq.%d&select=%s" % [id, sel])
	if r.ok and typeof(r.data) == TYPE_ARRAY and r.data.size() > 0:
		return r.data[0]
	return {}

func set_bot_template(bot: String, tpl) -> bool:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/set_bot_template", {"bot": bot, "tpl": tpl})
	return r.ok

func bot_template(bot: String) -> String:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/bot_hosting_info", {"bot": bot})
	return str(r.data) if r.ok and r.data != null else ""

func ask_botfather(message_id: int) -> void:
	await call_api(HTTPClient.METHOD_POST, "/functions/v1/botfather", {"message_id": message_id})

## أدوات Zeno: summarize / replies (conversation_id) أو translate (text, to). يرجع النص أو ""
func zeno_tool(action: String, conv := "", text := "", to := "ar") -> String:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/functions/v1/zeno-tools", {"action": action, "conversation_id": conv, "text": text, "to": to})
	if typeof(r.data) == TYPE_DICTIONARY and r.data.has("text"):
		return str(r.data.text)
	return ""

func create_poll(conv: String, question: String, opts: Array) -> int:
	var d = await rpc_data("create_poll", {"conv": conv, "question": question, "opts": opts})
	return int(d) if d != null else 0

func vote_poll(mid: int, idx: int) -> bool:
	return await rpc_ok("vote_poll", {"mid": mid, "idx": idx})

## نتائج الاستطلاعات: {معرّف الرسالة: {options, counts, mine}}
func poll_results(mids: Array) -> Dictionary:
	var d = await rpc_data("poll_results", {"mids": mids})
	var out := {}
	if typeof(d) == TYPE_DICTIONARY:
		for k in d.keys():
			out[int(k)] = d[k]
	return out

func mark_read_all(conv: String) -> void:
	await rpc_ok("mark_read_all", {"conv": conv})

# ---------------------------------------------------------------- الحالات والمؤقّت

func list_ticks() -> Dictionary:
	var d = await rpc_data("list_ticks", {})
	return d if typeof(d) == TYPE_DICTIONARY else {}

func set_ttl(conv: String, secs: int) -> bool:
	return await rpc_ok("set_ttl", {"conv": conv, "secs": secs})

func status_feed() -> Array:
	var d = await rpc_data("status_feed", {})
	return d if typeof(d) == TYPE_ARRAY else []

func post_status(kind: String, text: String, bg: String, font: String, media: String, audio: String, audio_name: String) -> int:
	var d = await rpc_data("post_status", {"k": kind, "txt": text, "bgc": bg, "fnt": font,
		"mpath": media if media != "" else null, "apath": audio if audio != "" else null, "aname": audio_name if audio_name != "" else null})
	return int(d) if d != null else 0

func view_status(sid: int) -> void:
	await rpc_ok("view_status", {"sid": sid})

func status_viewers(sid: int) -> Array:
	var d = await rpc_data("status_viewers", {"sid": sid})
	return d if typeof(d) == TYPE_ARRAY else []

func delete_status(sid: int) -> bool:
	return await rpc_ok("delete_status", {"sid": sid})

## يرفع ملف حالة (صورة أو صوت) إلى مجلدك الخاص. يرجع المسار أو ""
func upload_status_file(bytes: PackedByteArray, ext: String, ctype: String) -> String:
	var path := "%s/%d.%s" % [me.get("id", ""), int(Time.get_unix_time_from_system() * 1000), ext]
	var res: Dictionary = await _upload("/storage/v1/object/status-media/" + path, bytes, false, ctype)
	return path if res.ok else ""

func status_image(path: String) -> Texture2D:
	return await fetch_image("%s/storage/v1/object/authenticated/status-media/%s" % [URL, path], true)

func status_file_url(path: String) -> String:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/storage/v1/object/sign/status-media/" + path, {"expiresIn": 600})
	if r.ok and typeof(r.data) == TYPE_DICTIONARY and r.data.has("signedURL"):
		var u := str(r.data.signedURL)
		return URL + ("/storage/v1" if not u.begins_with("/storage") else "") + u
	return ""

func ask_zeno(message_id: int) -> void:
	await call_api(HTTPClient.METHOD_POST, "/functions/v1/zeno", {"message_id": message_id})

## يرفع صورة محادثة JPEG ويرجع مسارها في التخزين، أو "" عند الفشل
func upload_media(conv: String, jpg: PackedByteArray) -> String:
	var path := "%s/%s-%d.jpg" % [conv, me.get("id", ""), int(Time.get_unix_time_from_system() * 1000)]
	var res: Dictionary = await _upload("/storage/v1/object/chat-media/" + path, jpg, false)
	if res.code == 401 and refresh_token != "" and await refresh():
		res = await _upload("/storage/v1/object/chat-media/" + path, jpg, false)
	return path if res.ok else ""

func update_name(display: String) -> bool:
	var r: Dictionary = await call_api(HTTPClient.METHOD_PATCH, "/rest/v1/profiles?id=eq.%s" % me.get("id", ""),
		{"display_name": display})
	if r.ok:
		me["display_name"] = display
	return r.ok

func update_bio(bio: String) -> bool:
	var r: Dictionary = await call_api(HTTPClient.METHOD_PATCH, "/rest/v1/profiles?id=eq.%s" % me.get("id", ""), {"bio": bio})
	if r.ok:
		me["bio"] = bio
	return r.ok

## يرفع صورة JPEG إلى مجلد المستخدم ثم يحفظ رابطها في ملفه. يرجع "" أو رسالة خطأ
func upload_avatar(jpg: PackedByteArray) -> String:
	var uid: String = me.get("id", "")
	var res: Dictionary = await _upload("/storage/v1/object/avatars/%s/avatar.jpg" % uid, jpg)
	if res.code == 401 and refresh_token != "" and await refresh():
		res = await _upload("/storage/v1/object/avatars/%s/avatar.jpg" % uid, jpg)
	if res.code == 0:
		return "تعذر الاتصال بالإنترنت"
	if not res.ok:
		return "تعذر رفع الصورة"
	var url := "%s/storage/v1/object/public/avatars/%s/avatar.jpg?v=%d" % [URL, uid, int(Time.get_unix_time_from_system())]
	var r: Dictionary = await call_api(HTTPClient.METHOD_PATCH, "/rest/v1/profiles?id=eq.%s" % uid, {"avatar_url": url})
	if not r.ok:
		return "تم رفع الصورة لكن تعذر حفظها في ملفك"
	me["avatar_url"] = url
	return ""

func _upload(path: String, bytes: PackedByteArray, upsert := true, ctype := "image/jpeg") -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 40.0
	add_child(http)
	var headers := ["apikey: " + KEY, "Authorization: Bearer " + access, "Content-Type: " + ctype, "x-upsert: " + ("true" if upsert else "false")]
	var err := http.request_raw(URL + path, headers, HTTPClient.METHOD_POST, bytes)
	if err != OK:
		http.queue_free()
		return {"ok": false, "code": 0}
	var res: Array = await http.request_completed
	http.queue_free()
	return {"ok": res[0] == HTTPRequest.RESULT_SUCCESS and res[1] >= 200 and res[1] < 300, "code": res[1] if res[0] == HTTPRequest.RESULT_SUCCESS else 0}

# ---------------------------------------------------------------- الصور

var _img_active := 0
var _images := {}   # url -> Texture2D أو null أثناء التحميل
var _waiting := {}  # url -> عدد المنتظرين

## يحمّل صورة من رابط عام ويحتفظ بها في الذاكرة. يرجع null عند الفشل
func fetch_image(url: String, authed := false) -> Texture2D:
	if _images.has(url) and _images[url] != null:
		return _images[url]
	if _waiting.has(url):
		while _waiting.has(url):
			await get_tree().process_frame
		return _images.get(url, null)
	_waiting[url] = true
	var cdir := "user://imgcache"
	var cfile := "%s/%s" % [cdir, url.md5_text()]
	if FileAccess.file_exists(cfile):
		var cb := FileAccess.get_file_as_bytes(cfile)
		var cimg := Image.new()
		if cimg.load_jpg_from_buffer(cb) == OK or cimg.load_png_from_buffer(cb) == OK or cimg.load_webp_from_buffer(cb) == OK:
			var ctex := ImageTexture.create_from_image(cimg)
			_images[url] = ctex
			_waiting.erase(url)
			return ctex
	# حدّ للتحميلات المتزامنة: على الشبكة الضعيفة 3 فقط لتكتمل الصور الأولى أسرع
	var cap := 3 if slow() else 6
	while _img_active >= cap:
		await get_tree().process_frame
	_img_active += 1
	var http := HTTPRequest.new()
	http.timeout = 60.0 if slow() else 20.0
	add_child(http)
	var tex: Texture2D = null
	var hdrs := PackedStringArray()
	if authed:
		hdrs = PackedStringArray(["apikey: " + KEY, "Authorization: Bearer " + access])
	if http.request(url, hdrs) == OK:
		var res: Array = await http.request_completed
		if res[0] == HTTPRequest.RESULT_SUCCESS and res[1] == 200:
			var img := Image.new()
			var body: PackedByteArray = res[3]
			if img.load_jpg_from_buffer(body) != OK and img.load_png_from_buffer(body) != OK \
					and img.load_webp_from_buffer(body) != OK:
				img = null
			if img != null:
				tex = ImageTexture.create_from_image(img)
				if true:
					DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(cdir))
					var cw := FileAccess.open(cfile, FileAccess.WRITE)
					if cw != null:
						cw.store_buffer(body)
						cw.close()
	http.queue_free()
	_img_active -= 1
	_images[url] = tex
	_waiting.erase(url)
	return tex

# ---------------------------------------------------------------- البوتات

func my_bots() -> Array:
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET,
		"/rest/v1/profiles?bot_owner=eq.%s&select=%s&order=created_at.desc" % [me.get("id", ""), BOT_FIELDS])
	return r.data if r.ok and typeof(r.data) == TYPE_ARRAY else []

## ينشئ بوتاً. يرجع {err, username, token}
## كود ربط مؤقت (10 دقائق) لبوتي. يرجع "" عند الفشل
func bot_link_code(bot_username: String) -> String:
	var d = await rpc_data("bot_link_code", {"bot": bot_username})
	return str(d) if d != null else ""

## ربط بوت بالكود: يرجع {conv,username,name} أو {} عند الرفض
func link_bot(code: String) -> Dictionary:
	# ربط بنمط الواتساب: البوت يطلب رمزاً من bot-pair وأنت تؤكده هنا
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/functions/v1/bot-pair", {"action": "confirm", "code": code.to_upper()})
	if r.ok and typeof(r.data) == TYPE_DICTIONARY and r.data.get("ok", false):
		var cid: String = await start_direct(str(r.data.bot_id))
		return {"conv": cid, "username": str(r.data.get("username", "")), "name": str(r.data.get("name", ""))}
	var d = await rpc_data("link_bot", {"code": code})
	return d if typeof(d) == TYPE_DICTIONARY else {}

func can_i_make_bots() -> bool:
	var d = await rpc_data("can_i_make_bots", {})
	return d == true

func create_bot(username: String, display: String) -> Dictionary:
	return await _bots_call({"action": "create", "username": username, "display_name": display})

## يولّد مفتاحاً جديداً لبوت (يبطل القديم). يرجع {err, username, token}
func reset_bot(bot_id: String) -> Dictionary:
	return await _bots_call({"action": "reset", "bot_id": bot_id})

func _bots_call(body: Dictionary) -> Dictionary:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/functions/v1/bots", body)
	if r.code == 0:
		return {"err": "تعذر الاتصال بالإنترنت"}
	if r.ok and typeof(r.data) == TYPE_DICTIONARY and r.data.get("ok", false):
		return {"err": "", "username": str(r.data.username), "token": str(r.data.token)}
	var e := str(r.data.get("error", "")) if typeof(r.data) == TYPE_DICTIONARY else ""
	match e:
		"username_taken": return {"err": "اسم البوت محجوز، اختر غيره"}
		"bad_username": return {"err": "اسم البوت: حروف إنجليزية صغيرة وأرقام و _ (3 إلى 20)"}
		"bad_name": return {"err": "اكتب اسماً يظهر للبوت"}
		"too_many": return {"err": "وصلت للحد الأقصى: 5 بوتات"}
		_: return {"err": "تعذر تنفيذ الطلب، حاول مرة أخرى"}

## GIF: ذاكرة مؤقتة على القرص + في الذاكرة. يرجع {frames: Array[Texture2D], delays} أو {}
var _gifs := {}

func fetch_gif(path: String) -> Dictionary:
	if _gifs.has(path):
		return _gifs[path]
	var dir := "user://gifcache"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var file := "%s/%s.gif" % [dir, path.md5_text()]
	var bytes := PackedByteArray()
	if FileAccess.file_exists(file):
		bytes = FileAccess.get_file_as_bytes(file)
	else:
		for attempt in 3:
			var http := HTTPRequest.new()
			http.timeout = 60.0
			http.accept_gzip = false
			add_child(http)
			var hdrs := PackedStringArray(["apikey: " + KEY, "Authorization: Bearer " + access])
			if http.request("%s/storage/v1/object/authenticated/chat-media/%s" % [URL, path], hdrs) == OK:
				var res: Array = await http.request_completed
				if res[0] == HTTPRequest.RESULT_SUCCESS and res[1] == 200:
					bytes = res[3]
			http.queue_free()
			if not bytes.is_empty():
				break
			await get_tree().create_timer(1.5 * (attempt + 1)).timeout
		if bytes.is_empty():
			return {}
		var w := FileAccess.open(file, FileAccess.WRITE)
		if w != null:
			w.store_buffer(bytes)
			w.close()
	# فك الترميز في خيط منفصل كي لا يتجمّد التطبيق
	var out := [{}]
	var th := Thread.new()
	th.start(func(): out[0] = GifDecoder.decode(bytes, 256, 40))
	while th.is_alive():
		await get_tree().process_frame
	th.wait_to_finish()
	var d: Dictionary = out[0]
	if d.is_empty() or d.frames.is_empty():
		return {}
	var texs: Array = []
	for im in d.frames:
		texs.append(ImageTexture.create_from_image(im))
	var r := {"frames": texs, "delays": d.delays}
	_gifs[path] = r
	return r

## يرفع GIF (حتى 3MB). يرجع المسار أو "" أو "!رسالة"
func upload_gif(conv: String, bytes: PackedByteArray) -> String:
	if bytes.size() > 3 * 1024 * 1024:
		return "!الحد الأقصى لـ GIF هو 3MB (لتعمل جيداً مع الإنترنت الضعيف)"
	var path := "%s/gif-%d.gif" % [conv, int(Time.get_unix_time_from_system() * 1000)]
	var res: Dictionary = await _upload("/storage/v1/object/chat-media/" + path, bytes, false, "image/gif")
	if res.code == 401 and refresh_token != "" and await refresh():
		res = await _upload("/storage/v1/object/chat-media/" + path, bytes, false, "image/gif")
	return path if res.ok else ""

## صورة محادثة خاصة (تتطلب أن تكون عضواً)
func fetch_media(path: String) -> Texture2D:
	return await fetch_image("%s/storage/v1/object/authenticated/chat-media/%s" % [URL, path], true)

# ---------------------------------------------------------------- المكالمات

func start_call(conv: String) -> Dictionary:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/start_call", {"conv": conv})
	if r.ok and r.data != null:
		return {"id": str(r.data)}
	var m := _err_text(r)
	if m.contains("busy"):
		return {"err": "أحد الطرفين في مكالمة الآن"}
	return {"err": "تعذر بدء المكالمة"}

func answer_call(id: String) -> bool:
	return await rpc_ok("answer_call", {"cid": id})

func end_call(id: String) -> void:
	await rpc_ok("end_call", {"cid": id})

func incoming_call() -> Dictionary:
	var d = await rpc_data("incoming_call")
	return d if typeof(d) == TYPE_DICTIONARY else {}

func call_status(id: String) -> String:
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET, "/rest/v1/calls?id=eq.%s&select=status" % id)
	if r.ok and typeof(r.data) == TYPE_ARRAY and r.data.size() > 0:
		return str(r.data[0].status)
	return ""

# ---------------------------------------------------------------- بلاغات وحظر

func report_user(target: String, why: String, conv: String) -> bool:
	var body := {"target": target, "why": why}
	if conv != "":
		body["conv"] = conv
	return await rpc_ok("report_user", body)

func dev_ban_requests() -> Array:
	var d = await rpc_data("dev_ban_requests")
	return d if typeof(d) == TYPE_ARRAY else []

func dev_resolve_ban(rid: int, approve: bool) -> bool:
	return await rpc_ok("dev_resolve_ban_request", {"rid": rid, "approve": approve})

## تنزيل ملف من رابط (مثل رابط موقّع). يرجع بايتات فارغة عند الفشل
## مجلد التنزيلات: ZenoChat داخل Downloads إن أمكن وإلا داخل التطبيق
func downloads_dirs() -> Array:
	var a: Array = []
	var sd := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if sd != "":
		a.append(sd.path_join("ZenoChat"))
	a.append(ProjectSettings.globalize_path("user://ZenoChat"))
	return a

func save_download(fname: String, bytes: PackedByteArray) -> String:
	fname = fname.replace("/", "_").replace("\\", "_").strip_edges()
	if fname == "":
		fname = "file"
	for d in downloads_dirs():
		DirAccess.make_dir_recursive_absolute(d)
		var p: String = str(d).path_join(fname)
		var n := 1
		while FileAccess.file_exists(p):
			p = str(d).path_join("%d_%s" % [n, fname])
			n += 1
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f != null:
			f.store_buffer(bytes)
			f.close()
			return p
	return ""

func find_download(fname: String) -> String:
	for d in downloads_dirs():
		var p: String = str(d).path_join(fname.replace("/", "_").strip_edges())
		if FileAccess.file_exists(p):
			return p
	return ""

func open_viewer(host: Node, p: String, title: String) -> void:
	var s: Control = (load("res://scripts/file_viewer_screen.gd") as GDScript).new()
	s.path = p
	s.title_text = title
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(s)

func _walk(dir: String, rel: String, out: Array) -> void:
	for fn in DirAccess.get_files_at(dir):
		var fp: String = dir.path_join(fn)
		out.append({"name": rel + fn, "path": fp, "time": FileAccess.get_modified_time(fp)})
	for sub in DirAccess.get_directories_at(dir):
		_walk(dir.path_join(sub), rel + sub + "/", out)

func list_downloads() -> Array:
	var out: Array = []
	for d in downloads_dirs():
		_walk(str(d), "", out)
	out.sort_custom(func(a, b): return a.time > b.time)
	return out

func download(url: String) -> PackedByteArray:
	var http := HTTPRequest.new()
	http.timeout = 60.0
	http.accept_gzip = false
	add_child(http)
	if http.request(url) != OK:
		http.queue_free()
		return PackedByteArray()
	var res: Array = await http.request_completed
	http.queue_free()
	return res[3] if res[0] == HTTPRequest.RESULT_SUCCESS and res[1] == 200 else PackedByteArray()

# ---------------------------------------------------------------- التحديثات

## رقم البناء الحالي (يكتبه CI في version.txt)
## رمز نسخة الـ APK المثبّتة (0 = APK قديم جداً لا يسجّله)
func apk_code() -> int:
	return int(ProjectSettings.get_setting("zeno/apk_code", 0))

func app_code() -> int:
	var f := FileAccess.open("res://version.txt", FileAccess.READ)
	return int(f.get_as_text().strip_edges()) if f != null else 0

## أحدث إصدار منشور، أو {} عند الفشل
func latest_release() -> Dictionary:
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET, "/rest/v1/app_releases?select=*&order=version_code.desc&limit=1")
	if r.ok and typeof(r.data) == TYPE_ARRAY and r.data.size() > 0:
		return r.data[0]
	return {}

func dev_publish_release(code: int, vname: String, notes: String, link: String, forced: bool) -> bool:
	return await rpc_ok("dev_publish_release", {"code": code, "vname": vname, "release_notes": notes, "link": link, "forced": forced})

## رسائل أقدم من معرّف معيّن (تصاعدياً)
func fetch_older(conv: String, before_id: int) -> Array:
	var sel := "id,body,kind,media_path,buttons,reply_to,edited_at,expires_at,created_at,sender_id,profiles(username,display_name,avatar_url,is_bot,verified,role)"
	var path := "/rest/v1/messages?conversation_id=eq.%s&id=lt.%d&select=%s&order=id.desc&limit=40" % [conv, before_id, sel]
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET, path)
	if not r.ok or typeof(r.data) != TYPE_ARRAY:
		return []
	var arr: Array = r.data
	arr.reverse()
	return arr

## يرفع ملصقاً (PNG بخلفية شفافة). يرجع المسار أو ""
func upload_sticker(conv: String, png: PackedByteArray) -> String:
	var path := "%s/stk-%d.png" % [conv, int(Time.get_unix_time_from_system() * 1000)]
	var res: Dictionary = await _upload("/storage/v1/object/chat-media/" + path, png, false, "image/png")
	if res.code == 401 and refresh_token != "" and await refresh():
		res = await _upload("/storage/v1/object/chat-media/" + path, png, false, "image/png")
	return path if res.ok else ""

# ---------------------------------------------------------------- مراجعة الحظر، إدارة، مجتمعات

func submit_appeal(msg: String) -> String:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/submit_appeal", {"msg": msg})
	if r.ok:
		return ""
	var m := _err_text(r)
	if m.contains("final"):
		return "final"
	if m.contains("pending"):
		return "pending"
	return "error"

func my_appeal() -> String:
	var d = await rpc_data("my_appeal")
	return str(d) if d != null else ""

func dev_appeals() -> Array:
	var d = await rpc_data("dev_appeals")
	return d if typeof(d) == TYPE_ARRAY else []

func dev_resolve_appeal(id: int, approve: bool) -> bool:
	return await rpc_ok("dev_resolve_appeal", {"aid": id, "approve": approve})

func set_slow_mode(conv: String, secs: int) -> bool:
	return await rpc_ok("set_slow_mode", {"conv": conv, "secs": secs})

func mute_member(conv: String, uid: String, minutes: int) -> bool:
	return await rpc_ok("mute_member", {"conv": conv, "target": uid, "minutes": minutes})

func my_communities() -> Array:
	var d = await rpc_data("my_communities")
	return d if typeof(d) == TYPE_ARRAY else []

func create_community(name: String, desc: String) -> bool:
	return await rpc_ok("create_community", {"cname": name, "cdesc": desc})

func community_add_group(cid: String, conv: String) -> bool:
	return await rpc_ok("community_add_group", {"cid": cid, "conv": conv})

func community_remove_group(cid: String, conv: String) -> bool:
	return await rpc_ok("community_remove_group", {"cid": cid, "conv": conv})

func community_join_group(cid: String, conv: String) -> bool:
	return await rpc_ok("community_join_group", {"cid": cid, "conv": conv})

func leave_community(cid: String) -> bool:
	return await rpc_ok("leave_community", {"cid": cid})

func delete_community(cid: String) -> bool:
	return await rpc_ok("delete_community", {"cid": cid})

func dev_audit_log(lim := 100) -> Array:
	var d = await rpc_data("dev_audit_log", {"lim": lim})
	return d if typeof(d) == TYPE_ARRAY else []

# ---------------------------------------------------------------- البريد واستعادة كلمة المرور

## يرجع {"ok":true,...} أو {"error":"code"}
func account_call(body: Dictionary, with_token := false) -> Dictionary:
	var r: Dictionary
	if with_token:
		r = await call_api(HTTPClient.METHOD_POST, "/functions/v1/account", body)
	else:
		r = await _raw(HTTPClient.METHOD_POST, "/functions/v1/account", body, [], false)
	if r.code == 0:
		return {"error": "offline"}
	if typeof(r.data) == TYPE_DICTIONARY:
		return r.data
	return {"error": "failed"}

func my_email() -> Dictionary:
	var d = await rpc_data("my_email")
	return d if typeof(d) == TYPE_DICTIONARY else {}

static func account_error(e: String) -> String:
	match e:
		"offline": return "تعذر الاتصال بالإنترنت"
		"bad_email": return "البريد غير صحيح"
		"email_taken": return "هذا البريد مستخدم في حساب آخر"
		"bad_code": return "الرمز غير صحيح أو منتهي"
		"no_email": return "لا يوجد بريد موثّق لهذا الحساب"
		"rate": return "طلبات كثيرة، حاول بعد ساعة"
		"unconfigured": return "خدمة البريد غير مفعّلة بعد"
		"send_failed": return "تعذر إرسال البريد"
		"bad_password": return "كلمة المرور: 6 أحرف على الأقل"
		"locked": return "تم تجاوز المحاولات، اطلب الاستعادة من المطوّر"
		"no_code": return "لا يوجد رمز استرداد لهذا الحساب"
		_: return "حدث خطأ، حاول مرة أخرى"

# ---------------------------------------------------------------- رمز الاسترداد وطلبات الاستعادة

func recovery_call(body: Dictionary, with_token := false) -> Dictionary:
	var r: Dictionary
	if with_token:
		r = await call_api(HTTPClient.METHOD_POST, "/functions/v1/recovery", body)
	else:
		r = await _raw(HTTPClient.METHOD_POST, "/functions/v1/recovery", body, [], false)
	if r.code == 0:
		return {"error": "offline"}
	return r.data if typeof(r.data) == TYPE_DICTIONARY else {"error": "failed"}

func generate_recovery_code() -> String:
	var d = await rpc_data("generate_recovery_code")
	return str(d) if d != null else ""

func has_recovery_code() -> bool:
	return bool(await rpc_data("has_recovery_code"))

## بلا تسجيل دخول
func request_recovery(uname: String, msg: String) -> bool:
	var r: Dictionary = await _raw(HTTPClient.METHOD_POST, "/rest/v1/rpc/request_recovery", {"uname": uname, "msg": msg}, [], false)
	return r.ok

func dev_recovery_requests() -> Array:
	var d = await rpc_data("dev_recovery_requests")
	return d if typeof(d) == TYPE_ARRAY else []

func dev_reject_recovery(rid: int) -> bool:
	return await rpc_ok("dev_reject_recovery", {"rid": rid})

func register_push(tok: String) -> bool:
	return await rpc_ok("register_push", {"tok": tok})


# ---------------------------------------------------------------- ملصقات متحركة من الإنترنت
## يبحث في مكتبة الملصقات المتحركة. يرجع [{cp, name, gif, thumb}]
func sticker_search(q: String) -> Array:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/functions/v1/sticker-search", {"q": q})
	if r.ok and typeof(r.data) == TYPE_DICTIONARY and typeof(r.data.get("items")) == TYPE_ARRAY:
		return r.data.items
	return []

## يحمّل بايتات من رابط عام (بلا مصادقة). فارغ عند الفشل
func http_bytes(u: String, timeout := 40.0) -> PackedByteArray:
	var h := HTTPRequest.new()
	h.timeout = timeout
	add_child(h)
	if h.request(u) != OK:
		h.queue_free()
		return PackedByteArray()
	var res: Array = await h.request_completed
	h.queue_free()
	if int(res[0]) == HTTPRequest.RESULT_SUCCESS and int(res[1]) == 200:
		return res[3]
	return PackedByteArray()


var _bot_info_cache := {}

## وصف البوت وقائمة أوامره: {bio, commands:[{command, description}]}
func bot_info(username: String) -> Dictionary:
	if _bot_info_cache.has(username):
		return _bot_info_cache[username]
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET, "/rest/v1/profiles?username=eq.%s&select=bio,bot_commands" % username.uri_encode())
	var out := {"bio": "", "commands": []}
	if r.ok and typeof(r.data) == TYPE_ARRAY and not r.data.is_empty():
		var row: Dictionary = r.data[0]
		out.bio = str(row.get("bio", "") if row.get("bio") != null else "")
		if typeof(row.get("bot_commands")) == TYPE_ARRAY:
			for c in row.bot_commands:
				if typeof(c) == TYPE_DICTIONARY and str(c.get("command", "")) != "":
					out.commands.append({"command": str(c.command).trim_prefix("/"), "description": str(c.get("description", ""))})
	_bot_info_cache[username] = out
	return out


# ---------------------------------------------------------------- أسئلة مفتوحة (للقنوات والمجموعات)
func create_question(conv: String, question: String) -> int:
	var d = await rpc_data("create_question", {"conv": conv, "question": question})
	return int(d) if d != null else 0

func answer_question(mid: int, txt: String) -> bool:
	return await rpc_ok("answer_question", {"mid": mid, "txt": txt})

func question_answers(mid: int) -> Array:
	var d = await rpc_data("question_answers_list", {"mid": mid})
	return d if typeof(d) == TYPE_ARRAY else []


# ---------------------------------------------------------------- المنشورات (خلاصة اجتماعية)
func feed_posts(before: int) -> Array:
	var body := {"lim": 20}
	if before > 0:
		body["before"] = before
	var d = await rpc_data("feed_posts", body)
	return d if typeof(d) == TYPE_ARRAY else []

func create_post(txt: String, media: String) -> int:
	var d = await rpc_data("create_post", {"txt": txt, "media": media if media != "" else null})
	return int(d) if d != null else 0

func toggle_like(pid: int) -> bool:
	return await rpc_ok("toggle_like", {"pid": pid})

func add_comment(pid: int, txt: String) -> int:
	var d = await rpc_data("add_comment", {"pid": pid, "txt": txt})
	return int(d) if d != null else 0

func post_comments(pid: int) -> Array:
	var d = await rpc_data("list_comments", {"pid": pid})
	return d if typeof(d) == TYPE_ARRAY else []

func delete_post(pid: int) -> bool:
	return await rpc_ok("delete_post", {"pid": pid})

## يرفع صورة منشور إلى avatars/<uid>/ ويرجع الرابط العام ("" عند الفشل)
func upload_post_image(jpg: PackedByteArray) -> String:
	var uid: String = me.get("id", "")
	var name := "post-%d.jpg" % int(Time.get_unix_time_from_system())
	var res: Dictionary = await _upload("/storage/v1/object/avatars/%s/%s" % [uid, name], jpg, false)
	if res.code == 401 and refresh_token != "" and await refresh():
		res = await _upload("/storage/v1/object/avatars/%s/%s" % [uid, name], jpg, false)
	if not res.ok:
		return ""
	return "%s/storage/v1/object/public/avatars/%s/%s" % [URL, uid, name]


## مساعد الذكاء الاصطناعي داخل المحادثات: summarize / replies / rewrite
func ai_assist(body: Dictionary) -> Dictionary:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/functions/v1/ai-assist", body)
	if r.ok and typeof(r.data) == TYPE_DICTIONARY:
		return r.data
	return {"ok": false}
