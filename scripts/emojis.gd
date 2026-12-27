class_name Emojis
extends RefCounted
## إيموجي مخصص: يُكتب في النص :اسم: ويظهر كصورة صغيرة

const NAMES := ["happy", "laugh", "love", "cool", "wink", "sad", "cry", "angry", "surprised", "sleepy", "thinking", "party", "kiss", "shy", "sick", "nerd", "crazy", "relieved", "awkward", "devil", "cold", "bored", "money"]

static func tex_path(name: String) -> String:
	return "res://emoji/%s.svg" % name

static func replace_codes(t: String, size := 44) -> String:
	if not t.contains(":"):
		return t
	for n in NAMES:
		t = t.replace(":%s:" % n, "[img=%dx%d]res://emoji/%s.svg[/img]" % [size, size, n])
	return t

static func has_code(t: String) -> bool:
	if not t.contains(":"):
		return false
	for n in NAMES:
		if t.contains(":%s:" % n):
			return true
	return false
