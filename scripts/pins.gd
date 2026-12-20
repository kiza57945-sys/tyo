extends RefCounted
## تثبيت المحادثات في أعلى القائمة (محلي على الجهاز)

const PATH := "user://pins.json"

static func all() -> Array:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return []
	var d = JSON.parse_string(f.get_as_text())
	return d if typeof(d) == TYPE_ARRAY else []

static func has(id: String) -> bool:
	return id in all()

## يبدّل التثبيت ويرجع الحالة الجديدة
static func toggle(id: String) -> bool:
	var a := all()
	var on := not (id in a)
	if on:
		a.append(id)
	else:
		a.erase(id)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(a))
	return on
