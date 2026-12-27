class_name Fx
extends RefCounted
## مؤثرات حركة مشتركة: ضغط الأزرار، ظهور متتابع، ملصقات متحركة، بريق توليد الصور، انفجار احتفالي

## ضغطة نابضة لأي زر
static func press(b: Control) -> void:
	b.button_down.connect(func():
		if not is_instance_valid(b) or not b.is_inside_tree():
			return
		# جهاز بطيء (أقل من 40 إطاراً): بلا تموّج، وحركة أبسط حتى يستجيب الزر فوراً
		var fast := Engine.get_frames_per_second() >= 40
		b.pivot_offset = b.size / 2.0
		var tw: Tween = b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.95, 0.95), 0.06 if fast else 0.03)
		if fast:
			_ripple(b)
		# الصوت والاهتزاز بعد رسم الإطار الحالي كي لا يتأخر ردّ فعل الزر
		_feedback.call_deferred())
	b.button_up.connect(func():
		if not is_instance_valid(b) or not b.is_inside_tree():
			return
		var fast := Engine.get_frames_per_second() >= 40
		var tw: Tween = b.create_tween().set_parallel(true)
		tw.tween_property(b, "scale", Vector2.ONE, 0.34 if fast else 0.12).set_trans(Tween.TRANS_ELASTIC if fast else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "modulate", Color.WHITE, 0.2))

static func _feedback() -> void:
	Sfx.tap()
	if bool(UI.pref("haptic", true)):
		Input.vibrate_handheld(9)

## تموّج ناعم يتّسع من نقطة اللمس (يشبه قطرة على سطح ماء) داخل حدود الزر
static func _ripple(b: Control) -> void:
	b.clip_contents = true
	var r := Ripple.new()
	r.center = b.get_local_mouse_position()
	r.reach = maxf(b.size.x, b.size.y) * 0.9
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(r)

class Ripple extends Control:
	var center := Vector2.ZERO
	var reach := 100.0
	var t := 0.0
	func _process(d: float) -> void:
		t += d
		if t > 0.55:
			queue_free()
		queue_redraw()
	func _draw() -> void:
		var k := clampf(t / 0.55, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		draw_circle(center, reach * e, Color(1, 1, 1, 0.13 * (1.0 - k)))
		draw_arc(center, reach * e, 0.0, TAU, 48, Color(1, 1, 1, 0.10 * (1.0 - k)), 2.0, true)

## ظهور بتكبير ونعومة
static func pop(n: Control, delay := 0.0) -> void:
	if not is_instance_valid(n):
		return
	n.modulate.a = 0.0
	n.scale = Vector2(0.86, 0.86)
	var tw: Tween = n.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_callback(func():
		if is_instance_valid(n):
			n.pivot_offset = n.size / 2.0)
	tw.set_parallel(true)
	tw.tween_property(n, "modulate:a", 1.0, 0.22)
	tw.tween_property(n, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## عناصر الحاوية تظهر واحداً بعد الآخر (حتى max_n)
static func stagger(box: Node, step := 0.035, max_n := 14) -> void:
	var i := 0
	for c in box.get_children():
		if c is Control and i < max_n:
			pop(c, i * step)
			i += 1

## حركة دائمة للملصق: تنفّس + تمايل خفيف
static func idle(n: Control, phase := 0.0) -> void:
	if not is_instance_valid(n):
		return
	var set_pivot := func():
		if is_instance_valid(n):
			n.pivot_offset = n.size / 2.0
	n.resized.connect(set_pivot)
	var tw: Tween = n.create_tween().set_loops()
	tw.tween_interval(phase)
	tw.set_parallel(true)
	tw.tween_property(n, "scale", Vector2(1.05, 1.05), 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(n, "rotation", 0.05, 0.9).set_trans(Tween.TRANS_SINE)
	tw.chain().set_parallel(true)
	tw.tween_property(n, "scale", Vector2(0.97, 0.97), 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(n, "rotation", -0.05, 0.9).set_trans(Tween.TRANS_SINE)

## تصغير/تكبير مع وميض عند اللمس (للملصقات في اللوحة)
static func bounce(n: Control) -> void:
	n.pivot_offset = n.size / 2.0
	var tw: Tween = n.create_tween()
	tw.tween_property(n, "scale", Vector2(1.25, 1.25), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector2.ONE, 0.2)

## انفجار احتفالي (نجوم وقصاصات) عند مركز عقدة
static func burst(host: Node, center: Vector2) -> void:
	var b := Burst.new()
	b.origin = center
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.z_index = 300
	host.get_tree().root.add_child(b)

class Burst extends Control:
	var origin := Vector2.ZERO
	var t := 0.0
	var ps: Array = []
	func _ready() -> void:
		var cols := [UI.GOLD, UI.CYAN, Color("ffd166"), Color("ff6b9d"), Color("3ddc84"), Color.WHITE]
		for i in 34:
			var a := randf() * TAU
			var sp := randf_range(240.0, 720.0)
			ps.append([Vector2.from_angle(a) * sp, cols[i % cols.size()], randf_range(5.0, 11.0), randf() * TAU, randi() % 2])
	func _process(d: float) -> void:
		t += d
		queue_redraw()
		if t > 1.1:
			queue_free()
	func _draw() -> void:
		var k := t / 1.1
		for p in ps:
			var pos: Vector2 = origin + p[0] * t * (1.0 - 0.45 * k) + Vector2(0, 520.0 * t * t)
			var col: Color = p[1]
			col.a = 1.0 - k
			if p[4] == 0:
				draw_circle(pos, p[2] * (1.0 - 0.4 * k), col)
			else:
				var s: float = p[2]
				var ang: float = p[3] + t * 6.0
				var pts := PackedVector2Array()
				for j in 8:
					var r := s * (1.9 if j % 2 == 0 else 0.7)
					pts.append(pos + Vector2.from_angle(ang + j * TAU / 8.0) * r)
				draw_colored_polygon(pts, col)

## عنصر انتظار توليد الصورة: بطاقة لامعة يمرّ عليها بريق وتتلألأ نجوم
class Shimmer extends Control:
	var t := 0.0
	var caption := "Zeno يرسم صورتك…"
	func _init() -> void:
		custom_minimum_size = Vector2(360, 360)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		t += d
		queue_redraw()
	func _star(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for j in 8:
			var rr := r * (1.0 if j % 2 == 0 else 0.28)
			pts.append(c + Vector2.from_angle(j * TAU / 8.0 - PI / 2.0) * rr)
		draw_colored_polygon(pts, col)
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_style_box(UI.box(UI.CARD, 28, UI.LINE, 1), Rect2(Vector2.ZERO, size))
		# لون متحرك هادئ
		var hue := 0.55 + 0.08 * sin(t * 0.8)
		draw_style_box(UI.box(Color.from_hsv(hue, 0.5, 0.55, 0.22), 26), Rect2(Vector2(6, 6), size - Vector2(12, 12)))
		# شريط البريق المائل
		var bx := fposmod(t * 0.6, 1.5) * (w + 300.0) - 150.0
		for i in 36:
			var x := 14.0 + i * (w - 28.0) / 36.0
			var dist := absf(x - bx)
			var a := clampf(1.0 - dist / 150.0, 0.0, 1.0)
			if a > 0.0:
				draw_rect(Rect2(x, 16, (w - 28.0) / 36.0 + 1.0, h - 32.0), Color(1, 1, 1, 0.16 * a))
		# نجوم متلألئة
		for i in 9:
			var ph := t * 1.6 + i * 1.7
			var s := 0.5 + 0.5 * sin(ph)
			var pos := Vector2(fposmod(sin(i * 12.9898) * 43758.5453, 1.0) * (w - 80.0) + 40.0, fposmod(sin(i * 78.233) * 12345.678, 1.0) * (h - 120.0) + 40.0)
			_star(pos, 5.0 + 12.0 * s, Color(1, 1, 1, 0.25 + 0.7 * s))
		# أيقونة مركزية تنبض
		var pulse := 1.0 + 0.08 * sin(t * 3.0)
		_star(Vector2(w / 2.0, h / 2.0 - 18.0), 44.0 * pulse, Color(UI.CYAN, 0.9))
		_star(Vector2(w / 2.0 + 46.0, h / 2.0 - 54.0), 16.0 * pulse, Color(Color.WHITE, 0.9))
		var f: Font = UI.font
		var sz := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
		draw_string(f, Vector2((w - sz.x) / 2.0, h - 36.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(UI.TEXT, 0.7 + 0.3 * sin(t * 3.0)))
