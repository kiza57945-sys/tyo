extends RefCounted
## الملصقات المدمجة (SVG داخل التطبيق). الرسالة تحمل الاسم فقط: body = "builtin:happy"

const NAMES := ["happy", "laugh", "love", "cool", "wink", "sad", "cry", "angry", "surprised", "sleepy", "thinking", "party", "heart", "star", "fire", "like", "money", "ghost", "skull", "rocket", "crown", "gift", "moon", "awkward", "balloon", "bell", "bored", "cake", "check", "coffee", "cold", "crazy", "devil", "diamond", "hundred", "kiss", "nerd", "relieved", "rose", "shy", "sick", "sun", "trophy"]
const PREFIX := "builtin:"

static func texture(name: String) -> Texture2D:
	if not NAMES.has(name):
		return null
	return load("res://stickers/%s.svg" % name)
