extends ScrollContainer
## تمرير بالإصبع مع قصور ذاتي (يكمل الحركة بعد رفع الإصبع وتتباطأ تدريجياً)

var _vel := 0.0
var _touching := false
var _frac := 0.0

func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_deadzone = 6

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_touching = e.pressed
		if e.pressed:
			_vel = 0.0
	elif e is InputEventScreenDrag:
		_vel = lerpf(_vel, -e.velocity.y, 0.6)
	elif e is InputEventMouseButton and (e.button_index == MOUSE_BUTTON_LEFT):
		_touching = e.pressed
		if e.pressed:
			_vel = 0.0
	elif e is InputEventMouseMotion and _touching:
		_vel = lerpf(_vel, -e.velocity.y, 0.6)

func _process(delta: float) -> void:
	if _touching or absf(_vel) < 25.0:
		if not _touching:
			_vel = 0.0
		return
	var maxv := int(get_v_scroll_bar().max_value - size.y)
	_frac += _vel * delta
	var step := int(_frac)
	if step != 0:
		_frac -= step
		scroll_vertical = clampi(scroll_vertical + step, 0, maxi(maxv, 0))
		if scroll_vertical == 0 or scroll_vertical >= maxv:
			_vel = 0.0
	_vel *= exp(-3.0 * delta)
