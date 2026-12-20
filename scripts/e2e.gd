class_name E2E
extends RefCounted
## تشفير من طرف لطرف للمحادثات الخاصة.
## لكل جهاز زوج مفاتيح RSA-2048 (الخاص لا يغادر الجهاز). لكل رسالة مفتاح AES-256 عشوائي
## (CBC + HMAC-SHA256)، يُغلَّف بالمفتاح العام للمرسل وللمستقبل.
## الصيغة: "e2e1:" + wrapSelf + "." + wrapPeer + "." + base64(iv + ct + mac)

const PREFIX := "e2e1:"
const LOCKED := "🔒 رسالة مشفّرة لا يمكن فتحها على هذا الجهاز"

static var priv: CryptoKey = null
static var pub_pem := ""
static var pub_cache := {}       # uid -> CryptoKey (أو null)
static var plain_cache := {}     # blob -> نص مفكوك

static func key_path(uid: String) -> String:
	return "user://e2e_%s.key" % uid

static func load_keys(uid: String) -> bool:
	var k := CryptoKey.new()
	if FileAccess.file_exists(key_path(uid)) and k.load(key_path(uid), false) == OK:
		priv = k
		pub_pem = k.save_to_string(true)
		return true
	return false

## يولّد زوج مفاتيح (بطيء: يُنفَّذ في Thread من Api)
static func generate(uid: String) -> void:
	var k := Crypto.new().generate_rsa(2048)
	k.save(key_path(uid), false)
	priv = k
	pub_pem = k.save_to_string(true)

static func pub_from_pem(pem: String) -> CryptoKey:
	var k := CryptoKey.new()
	if pem != "" and k.load_from_string(pem, true) == OK:
		return k
	return null

static func is_blob(s: String) -> bool:
	return s.begins_with(PREFIX)

static func encrypt(plain: String, my_pub: CryptoKey, peer_pub: CryptoKey) -> String:
	var c := Crypto.new()
	var k := c.generate_random_bytes(32)
	var iv := c.generate_random_bytes(16)
	var data := plain.to_utf8_buffer()
	var pad := 16 - data.size() % 16
	for i in pad:
		data.append(pad)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, k, iv)
	var ct := aes.update(data)
	aes.finish()
	var body := iv + ct
	var mac := c.hmac_digest(HashingContext.HASH_SHA256, k, body)
	return PREFIX + Marshalls.raw_to_base64(c.encrypt(my_pub, k)) + "." \
		+ Marshalls.raw_to_base64(c.encrypt(peer_pub, k)) + "." + Marshalls.raw_to_base64(body + mac)

## يفك الرسالة. mine: 0 = رسالتي، 1 = من الطرف الآخر، -1 = غير معروف (نجرّب الاثنين)
static func decrypt(blob: String, mine := -1) -> String:
	if plain_cache.has(blob):
		return plain_cache[blob]
	if priv == null:
		return LOCKED
	var parts := blob.trim_prefix(PREFIX).split(".")
	if parts.size() != 3:
		return LOCKED
	var c := Crypto.new()
	var payload := Marshalls.base64_to_raw(parts[2])
	if payload.size() < 16 + 16 + 32:
		return LOCKED
	var body := payload.slice(0, payload.size() - 32)
	var mac := payload.slice(payload.size() - 32)
	var order := [0, 1] if mine < 0 else [mine, 1 - mine]
	for idx in order:
		var k := c.decrypt(priv, Marshalls.base64_to_raw(parts[idx]))
		if k.size() != 32:
			continue
		if c.hmac_digest(HashingContext.HASH_SHA256, k, body) != mac:
			continue
		var aes := AESContext.new()
		aes.start(AESContext.MODE_CBC_DECRYPT, k, body.slice(0, 16))
		var data := aes.update(body.slice(16))
		aes.finish()
		if data.is_empty():
			continue
		var pad := int(data[data.size() - 1])
		if pad < 1 or pad > 16 or pad > data.size():
			continue
		var txt := data.slice(0, data.size() - pad).get_string_from_utf8()
		plain_cache[blob] = txt
		return txt
	return LOCKED
