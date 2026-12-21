class_name Drafts
extends RefCounted
## مسودات المحادثات: ما كتبته ولم تُرسله يبقى محفوظاً حتى بعد إغلاق التطبيق

const FILE := "user://drafts.cfg"
static var _cache := {}
static var _loaded := false

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(FILE) == OK and cf.has_section("d"):
		for k in cf.get_section_keys("d"):
			_cache[k] = str(cf.get_value("d", k, ""))

static func get_draft(conv_id: String) -> String:
	_load()
	return str(_cache.get(conv_id, ""))

static func set_draft(conv_id: String, text: String) -> void:
	_load()
	if text.strip_edges() == "":
		if not _cache.has(conv_id):
			return
		_cache.erase(conv_id)
	else:
		_cache[conv_id] = text
	var cf := ConfigFile.new()
	for k in _cache.keys():
		cf.set_value("d", k, _cache[k])
	cf.save(FILE)
