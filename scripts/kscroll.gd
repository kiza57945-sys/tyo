extends ScrollContainer
## تمرير بالإصبع سلس: يلتقط اللمس حتى فوق الأزرار والبطاقات، مع قصور ذاتي يتباطأ تدريجياً.
## الأعلى (الأحدث إضافة) والذي يحتوي نقطة اللمس هو الوحيد الذي يتحرك.

static var _all: Array = []

var _vel := 0.0
var _down := false
var _dragging := false
var _start := Vector2.ZERO
var _frac := 0.0
var _touch_dev := false
var horizontal := false

func _ready() -> void:
	if horizontal:
		vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	else:
		horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_deadzone = 100000 # نعطّل السحب المدمج لأننا نتولاه بأنفسنا
	_touch_dev = DisplayServer.is_touchscreen_available()
	_all.append(self)
	tree_exiting.connect(func(): _all.erase(self))

func _top_at(p: Vector2) -> Node:
	for i in range(_all.size() - 1, -1, -1):
		var s: Control = _all[i]
		if is_instance_valid(s) and s.is_visible_in_tree() and s.get_global_rect().has_point(p):
			return s
	return null

func _input(e: InputEvent) -> void:
	var pos := Vector2.ZERO
	var kind := 0 # 1 ضغط، 2 رفع، 3 سحب
	var rel := 0.0
	if e is InputEventScreenTouch:
		pos = e.position
		kind = 1 if e.pressed else 2
	elif e is InputEventScreenDrag:
		pos = e.position
		kind = 3
		rel = e.relative.x if horizontal else e.relative.y
	elif not _touch_dev and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		pos = e.position
		kind = 1 if e.pressed else 2
	elif not _touch_dev and e is InputEventMouseMotion and _down:
		pos = e.position
		kind = 3
		rel = e.relative.x if horizontal else e.relative.y
	if kind == 0:
		return
	if kind == 1:
		_down = false
		_dragging = false
		if _top_at(pos) == self:
			_down = true
			_start = pos
			_vel = 0.0
			_frac = 0.0
		return
	if not _down:
		return
	if kind == 2:
		_down = false
		_dragging = false
		return
	if not _dragging:
		if absf((pos.x - _start.x) if horizontal else (pos.y - _start.y)) < 10.0:
			return
		_dragging = true
		_cancel_presses(pos)
	_pos(_gpos() - int(rel))
	_frac -= rel - int(rel)
	if absf(_frac) >= 1.0:
		_pos(_gpos() + int(_frac))
		_frac -= int(_frac)
	var v := -rel * Engine.get_frames_per_second()
	if e is InputEventScreenDrag:
		v = -(e.velocity.x if horizontal else e.velocity.y)
	_vel = lerpf(_vel, v, 0.5)
	get_viewport().set_input_as_handled()

## يلغي ضغطة الزر التي بدأ بها السحب حتى لا تُنفَّذ عند رفع الإصبع
func _cancel_presses(_p: Vector2) -> void:
	var vp := get_viewport()
	vp.gui_release_focus()
	var h := vp.gui_get_hovered_control()
	while h != null and h != self:
		if h is BaseButton:
			var b: BaseButton = h
			if not b.disabled:
				b.disabled = true
				b.disabled = false
		h = h.get_parent() as Control

func _process(delta: float) -> void:
	if _dragging or absf(_vel) < 25.0:
		if not _dragging:
			_vel = 0.0
		return
	var maxv := int(get_h_scroll_bar().max_value - size.x) if horizontal else int(get_v_scroll_bar().max_value - size.y)
	_frac += _vel * delta
	var step := int(_frac)
	if step != 0:
		_frac -= step
		_pos(clampi(_gpos() + step, 0, maxi(maxv, 0)))
		if _gpos() == 0 or _gpos() >= maxv:
			_vel = 0.0
	_vel *= exp(-2.6 * delta)

func _gpos() -> int:
	return scroll_horizontal if horizontal else scroll_vertical

func _pos(v: int) -> void:
	if horizontal:
		scroll_horizontal = v
	else:
		scroll_vertical = v
