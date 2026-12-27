class_name Markup
extends RefCounted
## تنسيق النص على طريقة واتساب → BBCode
## *غامق*  _مائل_  ~مشطوب~  __مسطّر__  `كود`  ```كتلة```  ||مخفي||  > اقتباس  - قائمة  + الروابط

const END := "(?=$|[\\s.,!?؟،:;)\\]])"
const START := "(^|[\\s(])"

static func has_markup(t: String) -> bool:
	if Emojis.has_code(t):
		return true
	for k in ["*", "_", "~", "`", "||", "http://", "https://"]:
		if t.contains(k):
			return true
	for line in t.split("\n"):
		if line.begins_with("> ") or line.begins_with("- ") or line.begins_with("* "):
			return true
	return false

static func _rx(p: String) -> RegEx:
	return RegEx.create_from_string(p)

static func _wrap(t: String, mark: String, open: String, close: String) -> String:
	var m := _esc(mark)
	var r := _rx(START + m + "([^\\s" + m + "](?:[^\\n]*?[^\\s" + m + "])?)" + m + END)
	return r.sub(t, "$1" + open + "$2" + close, true)

static func _esc(s: String) -> String:
	return "\\" + s if s in ["*", "~", "|"] else s

## spoilers_shown: هل المخفي ظاهر. col: لون الخلفية للنص المخفي
## يضيف https:// للروابط المكتوبة بلا scheme
static func normalize_url(u: String) -> String:
	if u.begins_with("http://") or u.begins_with("https://") or u.begins_with("zenochat://"):
		return u
	return "https://" + u

## يفتح الرابط: دعوات ZenoChat داخل التطبيق، وغيرها في المتصفح
static func open_link(tree: SceneTree, meta: String) -> void:
	if not (meta.begins_with("http") or meta.begins_with("zenochat://")):
		return
	if tree != null and (meta.begins_with("zenochat://join/") or meta.contains("github.io/join") or meta.contains("github.io/ZenoChat")):
		tree.call_group("main_node", "handle_invite_url", meta)
		return
	OS.shell_open(meta)

static func to_bbcode(text: String, spoilers_shown := false, hide_col := Color.WHITE) -> String:
	var t := text.replace("[", "\u0003").replace("]", "\u0004")
	var stash: Array = []
	# كتل الكود أولاً حتى لا تُعالَج داخلها العلامات
	var rb := _rx("```\\n?([\\s\\S]*?)```")
	for m in rb.search_all(t):
		stash.append("[code]" + m.get_string(1).strip_edges() + "[/code]")
	var i := 0
	var res := ""
	var last := 0
	for m in rb.search_all(t):
		res += t.substr(last, m.get_start() - last) + "\u0001%d\u0002" % i
		last = m.get_end()
		i += 1
	res += t.substr(last)
	t = res
	var ri := _rx("`([^`\\n]+)`")
	res = ""
	last = 0
	for m in ri.search_all(t):
		stash.append("[code]" + m.get_string(1) + "[/code]")
		res += t.substr(last, m.get_start() - last) + "\u0001%d\u0002" % i
		last = m.get_end()
		i += 1
	res += t.substr(last)
	t = res
	# روابط (مع scheme، أو www.، أو نطاق مثل site.com/path، أو zenochat://)
	var ru := _rx("((?:https?://|zenochat://|www\\.)[^\\s\u0003]+|(?<![@\\w./-])[a-zA-Z0-9][a-zA-Z0-9-]{0,40}\\.(?:com|net|org|io|me|app|dev|co|tv|gg|ly|xyz|info|ai|sa|eg|ae|iq|ma|dz|tn|ly|sy|jo|lb|kw|qa|om|ye|ps|sd|tk|cc|link|site|online|store|live|be|to|fm)(?:/[^\\s\u0003]*)?(?![\\w@-]))")
	res = ""
	last = 0
	for m in ru.search_all(t):
		var u := m.get_string(1)
		var tail := ""
		while u != "" and u[u.length() - 1] in [".", ",", "!", "?", ")", "،"]:
			tail = u[u.length() - 1] + tail
			u = u.substr(0, u.length() - 1)
		stash.append("[url=%s][u]%s[/u][/url]" % [normalize_url(u), u])
		res += t.substr(last, m.get_start() - last) + "\u0001%d\u0002" % i + tail
		last = m.get_end()
		i += 1
	res += t.substr(last)
	t = res
	# مخفي
	var rs := _rx("\\|\\|([^\\n]+?)\\|\\|")
	res = ""
	last = 0
	for m in rs.search_all(t):
		var inner := m.get_string(1)
		if spoilers_shown:
			stash.append("[bgcolor=#ffffff22]" + inner + "[/bgcolor]")
		else:
			var hx := "#" + hide_col.to_html(false)
			stash.append("[url=spoiler][bgcolor=%s][color=%s]%s[/color][/bgcolor][/url]" % [hx, hx, inner])
		res += t.substr(last, m.get_start() - last) + "\u0001%d\u0002" % i
		last = m.get_end()
		i += 1
	res += t.substr(last)
	t = res
	t = _rx(START + "__([^\\s_](?:[^\\n]*?[^\\s_])?)__" + END).sub(t, "$1[u]$2[/u]", true)
	t = _wrap(t, "*", "[b]", "[/b]")
	t = _wrap(t, "_", "[i]", "[/i]")
	t = _wrap(t, "~", "[s]", "[/s]")
	# أسطر: اقتباس وقوائم
	var lines := t.split("\n")
	for k in lines.size():
		var ln: String = lines[k]
		if ln.begins_with("> "):
			lines[k] = "[indent][i]│ " + ln.substr(2) + "[/i][/indent]"
		elif ln.begins_with("- ") or ln.begins_with("* "):
			lines[k] = "• " + ln.substr(2)
	t = "\n".join(lines)
	for n in range(stash.size() - 1, -1, -1):
		t = t.replace("\u0001%d\u0002" % n, str(stash[n]))
	return Emojis.replace_codes(t.replace("\u0003", "[lb]").replace("\u0004", "[rb]"))

## نص عادي بلا علامات (لقياس العرض والمعاينات)
static func strip(text: String) -> String:
	var t := text
	for p in ["\\*([^\\n*]+)\\*", "(?<![A-Za-z0-9])_([^\\n_]+)_(?![A-Za-z0-9])", "~([^\\n~]+)~", "`([^`\\n]+)`"]:
		t = _rx(p).sub(t, "$1", true)
	return t.replace("```", "").replace("||", "")

## نص رسالة النظام
static func system_text(m: Dictionary) -> String:
	var body := str(m.get("body", ""))
	var p = m.get("profiles", null)
	var who := "عضو"
	if typeof(p) == TYPE_DICTIONARY:
		who = str(p.get("display_name", p.get("username", "عضو")))
	var parts := body.split("|")
	var arg := parts[1] if parts.size() > 1 else ""
	match parts[0]:
		"join": return "%s انضم للمجموعة" % who
		"leave": return "%s خرج من المجموعة" % who
		"add": return "%s أضاف %s" % [who, arg]
		"remove": return "%s أزال %s من المجموعة" % [who, arg]
		"lock": return "المشرف %s قفل المجموعة، الآن المشرفون فقط يرسلون" % who
		"unlock": return "المشرف %s فتح المجموعة للجميع" % who
		"admin": return "%s جعل %s مشرفاً" % [who, arg]
		"unadmin": return "%s أزال %s من الإشراف" % [who, arg]
	return body
