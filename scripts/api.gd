extends Node
## الاتصال بخادم Supabase عبر واجهة REST (لا حاجة لإضافات أندرويد)

const URL := "https://wewfvzshhbtyudngjjda.supabase.co"
const KEY := "sb_publishable_SlVHomOc76kbgTA1xt_XIQ_YdgUGdHJ"
const EMAIL_DOMAIN := "@users.majlis.app"
const SESSION_FILE := "user://session.cfg"
const PROFILE_FIELDS := "id,username,display_name,avatar_url,is_bot"

var access := ""
var refresh_token := ""
var me := {}

# ---------------------------------------------------------------- الطلبات

func _raw(method: int, path: String, body = null, extra := [], with_token := true) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 20.0
	add_child(http)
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
	var text: String = (res[3] as PackedByteArray).get_string_from_utf8()
	var data = JSON.parse_string(text) if text != "" else null
	return {"ok": res[0] == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300, "code": code, "data": data}

## طلب بتجديد الجلسة تلقائياً إذا انتهت صلاحيتها
func call_api(method: int, path: String, body = null, extra := []) -> Dictionary:
	var r: Dictionary = await _raw(method, path, body, extra)
	if r.code == 401 and refresh_token != "":
		if await refresh():
			r = await _raw(method, path, body, extra)
	return r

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
	return true

func refresh() -> bool:
	var r: Dictionary = await _raw(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=refresh_token",
		{"refresh_token": refresh_token}, [], false)
	if r.ok and _take_tokens(r.data):
		return true
	return false

func logout() -> void:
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
		return "تعذر تحميل حسابك"
	return ""

func signup(username: String, password: String, display: String) -> String:
	var r: Dictionary = await _raw(HTTPClient.METHOD_POST, "/functions/v1/signup", {
		"username": username.strip_edges().to_lower(), "password": password,
		"display_name": display.strip_edges()}, [], false)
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
			_: return "تعذر إنشاء الحساب، حاول مرة أخرى"
	return await login(username, password)

func load_me() -> bool:
	var uid := _user_id()
	if uid == "":
		return false
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET, "/rest/v1/profiles?id=eq.%s&select=%s" % [uid, PROFILE_FIELDS])
	if r.ok and typeof(r.data) == TYPE_ARRAY and r.data.size() > 0:
		me = r.data[0]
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

func search_users(q: String) -> Array:
	var clean := ""
	for ch in q.strip_edges().to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
			clean += ch
	var path := "/rest/v1/profiles?select=%s&id=neq.%s&order=created_at.desc&limit=30" % [PROFILE_FIELDS, me.get("id", "")]
	if clean != "":
		path += "&or=(username.ilike.*%s*,display_name.ilike.*%s*)" % [clean, clean]
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET, path)
	return r.data if r.ok and typeof(r.data) == TYPE_ARRAY else []

## كل محادثاتي مع الأعضاء وآخر رسالة
func my_conversations() -> Array:
	var sel := "conversation_id,conversations(id,is_group,name,created_at,conversation_members(user_id,profiles(%s)))" % PROFILE_FIELDS
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET,
		"/rest/v1/conversation_members?user_id=eq.%s&select=%s" % [me.get("id", ""), sel])
	if not r.ok or typeof(r.data) != TYPE_ARRAY:
		return []
	var last: Dictionary = await call_api(HTTPClient.METHOD_GET,
		"/rest/v1/messages?select=conversation_id,body,created_at&order=id.desc&limit=80")
	var latest := {}
	if last.ok and typeof(last.data) == TYPE_ARRAY:
		for m in last.data:
			if not latest.has(m.conversation_id):
				latest[m.conversation_id] = m
	var out := []
	for row in r.data:
		var c: Dictionary = row.conversations
		var title := ""
		var other := {}
		if c.is_group:
			title = str(c.get("name", "")) if c.get("name", "") != null else ""
			if title == "":
				title = "مجموعة"
		else:
			for mem in c.conversation_members:
				if mem.user_id != me.get("id", "") and mem.profiles != null:
					other = mem.profiles
					title = str(other.get("display_name", other.username))
		var lm = latest.get(c.id, null)
		out.append({"id": c.id, "is_group": c.is_group, "title": title,
			"username": str(other.get("username", title)), "display_name": title,
			"avatar_url": other.get("avatar_url", null), "is_bot": other.get("is_bot", false),
			"last": lm.body if lm else "", "time": lm.created_at if lm else c.created_at})
	out.sort_custom(func(a, b): return str(a.time) > str(b.time))
	return out

func start_direct(other_id: String) -> String:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/start_direct_chat", {"other_user": other_id})
	return str(r.data) if r.ok and r.data != null else ""

func create_group(group_name: String, ids: Array) -> String:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/rpc/create_group_chat",
		{"group_name": group_name, "member_ids": ids})
	return str(r.data) if r.ok and r.data != null else ""

## الرسائل الأحدث من after_id. عند 0 تُجلب آخر 60 رسالة.
func fetch_messages(conv: String, after_id: int) -> Array:
	var sel := "id,body,created_at,sender_id,profiles(username,display_name,avatar_url,is_bot)"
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

func send_message(conv: String, body: String) -> bool:
	var r: Dictionary = await call_api(HTTPClient.METHOD_POST, "/rest/v1/messages",
		{"conversation_id": conv, "body": body})
	return r.ok

func update_name(display: String) -> bool:
	var r: Dictionary = await call_api(HTTPClient.METHOD_PATCH, "/rest/v1/profiles?id=eq.%s" % me.get("id", ""),
		{"display_name": display})
	if r.ok:
		me["display_name"] = display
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

func _upload(path: String, bytes: PackedByteArray) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 40.0
	add_child(http)
	var headers := ["apikey: " + KEY, "Authorization: Bearer " + access, "Content-Type: image/jpeg", "x-upsert: true"]
	var err := http.request_raw(URL + path, headers, HTTPClient.METHOD_POST, bytes)
	if err != OK:
		http.queue_free()
		return {"ok": false, "code": 0}
	var res: Array = await http.request_completed
	http.queue_free()
	return {"ok": res[0] == HTTPRequest.RESULT_SUCCESS and res[1] >= 200 and res[1] < 300, "code": res[1] if res[0] == HTTPRequest.RESULT_SUCCESS else 0}

# ---------------------------------------------------------------- الصور

var _images := {}   # url -> Texture2D أو null أثناء التحميل
var _waiting := {}  # url -> عدد المنتظرين

## يحمّل صورة من رابط عام ويحتفظ بها في الذاكرة. يرجع null عند الفشل
func fetch_image(url: String) -> Texture2D:
	if _images.has(url) and _images[url] != null:
		return _images[url]
	if _waiting.has(url):
		while _waiting.has(url):
			await get_tree().process_frame
		return _images.get(url, null)
	_waiting[url] = true
	var http := HTTPRequest.new()
	http.timeout = 20.0
	add_child(http)
	var tex: Texture2D = null
	if http.request(url) == OK:
		var res: Array = await http.request_completed
		if res[0] == HTTPRequest.RESULT_SUCCESS and res[1] == 200:
			var img := Image.new()
			var body: PackedByteArray = res[3]
			if img.load_jpg_from_buffer(body) != OK and img.load_png_from_buffer(body) != OK \
					and img.load_webp_from_buffer(body) != OK:
				img = null
			if img != null:
				tex = ImageTexture.create_from_image(img)
	http.queue_free()
	_images[url] = tex
	_waiting.erase(url)
	return tex

# ---------------------------------------------------------------- البوتات

func my_bots() -> Array:
	var r: Dictionary = await call_api(HTTPClient.METHOD_GET,
		"/rest/v1/profiles?bot_owner=eq.%s&select=%s&order=created_at.desc" % [me.get("id", ""), PROFILE_FIELDS])
	return r.data if r.ok and typeof(r.data) == TYPE_ARRAY else []

## ينشئ بوتاً. يرجع {err, username, token}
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
