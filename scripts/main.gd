extends Control
## شاشة البداية ثم التنقل بين الشاشات

const AuthScreen := preload("res://scripts/auth_screen.gd")
const HomeScreen := preload("res://scripts/home_screen.gd")
const ChatScreen := preload("res://scripts/chat_screen.gd")
const InfoScreen := preload("res://scripts/chat_info_screen.gd")
const PeopleScreen := preload("res://scripts/people_screen.gd")
const ProfileScreen := preload("res://scripts/profile_screen.gd")
const BotsScreen := preload("res://scripts/bots_screen.gd")
const ChannelScreen := preload("res://scripts/create_channel_screen.gd")
const DevScreen := preload("res://scripts/dev_screen.gd")

var screen: Control
var booting := true
var notifier: Notifier
var bg_tex: Texture2D
var splash: Control
var home_tab := 0  # تبويب الرئيسية الأخير، لنعود إليه

func _ready() -> void:
	add_to_group("main_node")
	theme = UI.theme
	add_child(CallManager.new())
	notifier = Notifier.new()
	notifier.main = self
	add_child(notifier)
	_load_bg()
	get_tree().quit_on_go_back = false
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	splash = _make_splash()
	add_child(splash)
	var t0 := Time.get_ticks_msec()
	var ok: bool = Api.load_session() and await Api.load_me()
	# نُبقي الشاشة ثانية على الأقل ليظهر المشهد المتحرك
	var left := 1100 - (Time.get_ticks_msec() - t0)
	if left > 0:
		await get_tree().create_timer(left / 1000.0).timeout
	booting = false
	Updater.mark_boot_ok()
	var ut := Timer.new()
	ut.wait_time = 120.0
	ut.timeout.connect(func():
		if Api.access != "":
			_pull_update())
	add_child(ut)
	ut.start()
	_announce_update.call_deferred()
	var hb := Timer.new()
	hb.wait_time = 45.0
	hb.timeout.connect(func(): if not Api.me.is_empty(): Api.heartbeat())
	add_child(hb)
	hb.start()
	splash.queue_free()
	if ok and bool(Api.me.get("banned", false)):
		go_banned()
	elif ok:
		go_home()
		_check_update()
		_pull_update()
		_check_deep_link()
	else:
		Api.logout()
		go_auth()

var _last_pull := 0.0
var _pulling := false

func _pull_update() -> void:
	if _pulling:
		return
	_pulling = true
	_last_pull = Time.get_unix_time_from_system()
	var got := await Updater.check(self)
	_pulling = false
	if Updater.apk_outdated and Time.get_unix_time_from_system() - float(UI.pref("apk_nag", 0)) > 86400.0:
		UI.set_pref("apk_nag", Time.get_unix_time_from_system())
		UI.confirm("نسخة جديدة من التطبيق متاحة فيها إصلاحات مهمة (الإشعارات والروابط وغيرها). حمّلها وثبّتها فوق الحالية، بياناتك تبقى كما هي.", "تحميل النسخة الجديدة", func(): OS.shell_open(Updater.APK_URL), true)
	if got:
		UI.confirm("تم تنزيل تحديث جديد ✨ أعد تشغيل التطبيق لتطبيقه الآن.", "إعادة التشغيل", func(): get_tree().quit(), false)

func _announce_update() -> void:
	var code := Api.app_code()
	var seen := int(UI.pref("seen_code", 0))
	if code > 0 and seen > 0 and code > seen:
		await get_tree().create_timer(1.0).timeout
		UI.toast("✨ تم تحديث التطبيق تلقائياً إلى الإصدار %d" % code)
	if code != seen:
		UI.set_pref("seen_code", code)

func _check_update() -> void:
	var rel: Dictionary = await Api.latest_release()
	if rel.is_empty() or int(rel.version_code) <= Api.app_code() or Api.app_code() == 0:
		return
	var layer := Control.new()
	layer.theme = UI.theme
	layer.z_index = 220
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 28, UI.GOLD, 1))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size.x = 680
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)
	v.add_child(UI.label("تحديث جديد %s 🚀" % str(rel.version_name), 32, UI.TEXT))
	var n := UI.label(str(rel.notes) if str(rel.notes) != "" else "تحسينات وميزات جديدة", 24, UI.MUTED)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(n)
	v.add_child(UI.button("تحديث الآن", func(): OS.shell_open(str(rel.url)), "gold", "arrow-down"))
	if not bool(rel.get("force", false)):
		v.add_child(UI.button("لاحقاً", func(): layer.queue_free(), "ghost"))
	layer.add_child(panel)
	get_tree().root.add_child(layer)

func go_banned() -> void:
	var s := BanScreen.new()
	s.logout.connect(func():
		Api.logout()
		go_auth())
	show_screen(s)

func _load_bg() -> void:
	bg_tex = null
	if str(UI.pref("bg", "default")) == "image" and FileAccess.file_exists("user://bg.jpg"):
		var img := Image.load_from_file("user://bg.jpg")
		if img != null and not img.is_empty():
			bg_tex = ImageTexture.create_from_image(img)
	queue_redraw()

func set_bg_image(img: Image) -> void:
	img.save_jpg("user://bg.jpg", 0.85)
	UI.set_pref("bg", "image")
	_load_bg()

func clear_bg() -> void:
	UI.set_pref("bg", "default")
	_load_bg()

func _draw() -> void:
	if bg_tex != null:
		var ts := bg_tex.get_size()
		var sc := maxf(size.x / ts.x, size.y / ts.y)
		var dsz := ts * sc
		draw_texture_rect(bg_tex, Rect2((size - dsz) / 2.0, dsz), false)
		draw_rect(Rect2(Vector2.ZERO, size), Color(UI.BG, 0.62))
		return
	# خلفية متدرجة ليلية مع توهج أزرق علوي كما في هوية التطبيق
	var top := UI.BG2.darkened(0.15)
	var pts := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	draw_polygon(pts, PackedColorArray([top, top, UI.BG, UI.BG]))
	draw_circle(Vector2(size.x * 0.85, -60), 380, Color(UI.GOLD, 0.10))
	draw_circle(Vector2(size.x * 0.1, size.y * 0.9), 300, Color(UI.CYAN, 0.05))

func _make_splash() -> Control:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	var lc := CenterContainer.new()
	lc.add_child(UI.logo(220))
	v.add_child(lc)
	var wm := HBoxContainer.new()
	wm.alignment = BoxContainer.ALIGNMENT_CENTER
	wm.add_theme_constant_override("separation", 0)
	var a := UI.label("Zeno", 64, Color.WHITE)
	a.add_theme_font_override("font", UI.font_black)
	var b := UI.label("Chat", 64, UI.CYAN)
	b.add_theme_font_override("font", UI.font_black)
	wm.add_child(a)
	wm.add_child(b)
	v.add_child(wm)
	var pl := UI.PlaneLoader.new()
	pl.caption = "جارٍ التحميل…"
	v.add_child(pl)
	c.add_child(v)
	return c

## رابط دعوة zenochat://join/<رمز> يصل من نظام أندرويد عبر Intent
func _read_intent_url() -> String:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return ""
	var rt = Engine.get_singleton("AndroidRuntime")
	var act = rt.getActivity()
	if act == null:
		return ""
	var intent = act.getIntent()
	if intent == null:
		return ""
	var url = intent.getDataString()
	if url == null or str(url) == "":
		return ""
	intent.setData(null)  # لا نعالجه مرتين
	return str(url)

func _check_deep_link() -> void:
	if booting or Api.me.is_empty():
		return
	handle_invite_url(_read_intent_url())

static func is_invite_url(url: String) -> bool:
	return url.begins_with("zenochat://join/") or url.contains("github.io/join") or url.contains("github.io/ZenoChat")

## يفتح رابط دعوة داخل التطبيق (من الإشعار أو من الضغط على رابط في محادثة)
func handle_invite_url(url: String) -> void:
	if not is_invite_url(url):
		return
	var code: String = Api.invite_code_from(url)
	var pv: Dictionary = {}
	if code != "":
		pv = await Api.invite_preview(code)
	if pv.is_empty():
		UI.toast("رابط الدعوة غير صالح أو أُبطل")
		return
	var kinds := {"channel": "القناة", "group": "المجموعة", "community": "المجتمع"}
	var what: String = kinds.get(str(pv.get("kind", "")), "المحادثة")
	if pv.get("already", false):
		var c0: Dictionary = await Api.join_by_link(url)
		if not c0.is_empty():
			go_chat(c0)
		return
	UI.confirm("هل تريد الانضمام إلى %s «%s»؟ (%d عضو)" % [what, pv.get("name", ""), int(pv.get("members", 0))], "انضمام", func():
		var c: Dictionary = await Api.join_by_link(url)
		if c.is_empty():
			UI.toast("تم إرسال طلب الانضمام، بانتظار موافقة المشرف ⏳" if Api.join_pending else "تعذر الانضمام")
			return
		go_chat(c), false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		BgNotify.set_foreground(false)
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		BgNotify.set_foreground(true)
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_check_deep_link()
		if Api.access != "" and Time.get_unix_time_from_system() - _last_pull > 45.0:
			_pull_update()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and screen != null:
		if screen.has_method("back"):
			screen.back()
		elif not (screen is AuthScreen):
			go_home()
		else:
			get_tree().quit()

## سحب من الحافة لليسار للرجوع: الشاشة تتبع الإصبع ثم تنزلق للخارج أو ترتد
var _sw_idx := -1
var _sw_start := Vector2.ZERO
var _sw_on := false
var _sw_t0 := 0
var _sw_busy := false

func _swipe_ok() -> bool:
	if screen == null or _sw_busy or screen is AuthScreen:
		return false
	var rp: String = str(screen.get_script().resource_path) if screen.get_script() != null else ""
	return not rp.ends_with("home_screen.gd") and not rp.ends_with("ban_screen.gd")

func _input(e: InputEvent) -> void:
	if not _swipe_ok() and _sw_idx == -1:
		return
	var w := get_viewport_rect().size.x
	if e is InputEventScreenTouch:
		if e.pressed and _sw_idx == -1 and e.position.x < w * 0.14:
			_sw_idx = e.index
			_sw_start = e.position
			_sw_on = false
			_sw_t0 = Time.get_ticks_msec()
		elif not e.pressed and e.index == _sw_idx:
			var dx: float = e.position.x - _sw_start.x
			var dt := maxf(0.001, (Time.get_ticks_msec() - _sw_t0) / 1000.0)
			var was_on := _sw_on
			_sw_idx = -1
			_sw_on = false
			if was_on and screen != null:
				if dx > w * 0.33 or dx / dt > 1100.0:
					_swipe_commit(w)
				else:
					create_tween().tween_property(screen, "position:x", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	elif e is InputEventScreenDrag and e.index == _sw_idx and screen != null:
		var dx: float = e.position.x - _sw_start.x
		var dy: float = absf(e.position.y - _sw_start.y)
		if not _sw_on and dx > 20.0 and dx > dy * 1.6:
			_sw_on = true
		if _sw_on:
			screen.position.x = maxf(dx - 20.0, 0.0)
			get_viewport().set_input_as_handled()

func _swipe_commit(w: float) -> void:
	_sw_busy = true
	var s := screen
	var tw := create_tween()
	tw.tween_property(s, "position:x", w, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished
	_sw_busy = false
	if screen != s:
		return
	if s.has_method("back"):
		s.back()
		if is_instance_valid(s) and s == screen:
			s.position.x = 0.0
	else:
		go_home()

## الشاشة الرئيسية تبقى حيّة (مخفية) أثناء فتح محادثة، فيعود الرجوع إليها فورياً بلا إعادة بناء
var _home_kept: Control = null

func _free_kept_home() -> void:
	if _home_kept != null and is_instance_valid(_home_kept):
		_home_kept.queue_free()
	_home_kept = null

func show_screen(node: Control, keep_home := false) -> void:
	if notifier != null:
		notifier.open_conv_id = ""
	if not keep_home:
		_free_kept_home()
	if screen:
		if keep_home and screen.get_script() == HomeScreen and _home_kept == null:
			_home_kept = screen
			screen.visible = false
			screen.process_mode = Node.PROCESS_MODE_DISABLED
		else:
			screen.queue_free()
	screen = node
	node.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(node)

func go_auth() -> void:
	var s := AuthScreen.new()
	s.done.connect(func():
		if bool(Api.me.get("banned", false)):
			go_banned()
		else:
			go_home()
			_check_deep_link())  # دعوة وصلت قبل تسجيل الدخول: تُعالَج الآن
	show_screen(s)

const RestrictScreen := preload("res://scripts/restrict_screen.gd")
var _restrict_shown := false

func go_home(tab := -1) -> void:
	if Api.restricted_left() > 0 and not _restrict_shown:
		_restrict_shown = true
		var rs := RestrictScreen.new()
		rs.proceed.connect(func(): go_home(tab))
		show_screen(rs)
		return
	BgNotify.sync()
	if tab < 0 and _home_kept != null and is_instance_valid(_home_kept):
		if screen:
			screen.queue_free()
		screen = _home_kept
		_home_kept = null
		screen.visible = true
		screen.process_mode = Node.PROCESS_MODE_INHERIT
		if notifier != null:
			notifier.open_conv_id = ""
		screen.refresh()
		return
	if tab >= 0:
		home_tab = tab
	var s := HomeScreen.new()
	s.tab = home_tab
	s.tab_changed.connect(func(t): home_tab = t)
	s.open_chat.connect(go_chat)
	s.open_people.connect(go_people)
	s.open_profile.connect(go_profile)
	s.open_new_channel.connect(go_new_channel)
	s.open_communities.connect(go_communities)
	show_screen(s)

func go_chat(conv: Dictionary) -> void:
	var s := ChatScreen.new()
	s.conv = conv
	s.closed.connect(go_home)
	s.open_info.connect(go_info)
	show_screen(s, true)
	notifier.open_conv_id = str(conv.get("id", ""))

func go_info(conv: Dictionary) -> void:
	var s := InfoScreen.new()
	s.conv = conv
	s.closed.connect(func(): go_chat(conv))
	s.left.connect(go_home)
	s.open_people.connect(func(): go_people_add(conv))
	show_screen(s, true)

## mode: "direct" | "group"
func go_people(mode := "direct") -> void:
	var s := PeopleScreen.new()
	s.mode = mode
	s.closed.connect(go_home)
	s.chat_ready.connect(go_chat)
	show_screen(s)

func go_people_add(conv: Dictionary) -> void:
	var s := PeopleScreen.new()
	s.mode = "add"
	s.conv_id = str(conv.id)
	s.closed.connect(func(): go_info(conv))
	s.added.connect(func(): go_info(conv))
	show_screen(s)

func go_new_channel() -> void:
	var s := ChannelScreen.new()
	s.closed.connect(func(): go_home(1))
	s.chat_ready.connect(go_chat)
	show_screen(s)

func go_communities() -> void:
	var s := CommunitiesScreen.new()
	s.closed.connect(func(): go_home(0))
	s.open_conv.connect(func(id):
		for c in await Api.my_conversations():
			if str(c.id) == str(id):
				go_chat(c)
				return
		UI.toast("تعذر فتح المحادثة"))
	show_screen(s)

func go_profile() -> void:
	var s := SettingsScreen.new()
	s.closed.connect(func(): go_home(0))
	s.logged_out.connect(go_auth)
	s.account_switched.connect(func(): go_home())
	s.open_profile.connect(go_profile_edit)
	s.open_bots.connect(go_bots)
	s.open_dev.connect(go_dev)
	s.open_legal.connect(go_legal)
	show_screen(s)

func go_legal() -> void:
	var s := LegalScreen.new()
	s.closed.connect(go_profile)
	show_screen(s)

func go_profile_edit() -> void:
	var s := ProfileScreen.new()
	s.closed.connect(go_profile)
	s.logged_out.connect(go_auth)
	s.open_bots.connect(go_bots)
	s.open_dev.connect(go_dev)
	show_screen(s)

func go_bots() -> void:
	var s := BotsScreen.new()
	s.closed.connect(go_profile)
	s.open_chat.connect(go_chat)
	show_screen(s)

func go_dev() -> void:
	var s := DevScreen.new()
	s.closed.connect(go_profile)
	show_screen(s)
