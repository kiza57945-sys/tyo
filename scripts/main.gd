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
var home_tab := 0  # تبويب الرئيسية الأخير، لنعود إليه

func _ready() -> void:
	theme = UI.theme
	get_tree().quit_on_go_back = false
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	await get_tree().create_timer(1.0).timeout
	booting = false
	queue_redraw()
	if Api.load_session() and await Api.load_me() and not bool(Api.me.get("banned", false)):
		go_home()
	else:
		Api.logout()
		go_auth()

func _draw() -> void:
	# خلفية متدرجة ليلية مع توهج أزرق علوي كما في هوية التطبيق
	var top := UI.BG2.darkened(0.15)
	var pts := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	draw_polygon(pts, PackedColorArray([top, top, UI.BG, UI.BG]))
	draw_circle(Vector2(size.x * 0.85, -60), 380, Color(UI.GOLD, 0.10))
	draw_circle(Vector2(size.x * 0.1, size.y * 0.9), 300, Color(UI.CYAN, 0.05))
	if booting:
		var tex: Texture2D = load("res://icon.svg")
		var s := 240.0
		draw_texture_rect(tex, Rect2(size / 2.0 - Vector2(s, s) / 2.0, Vector2(s, s)), false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and screen != null:
		if screen.has_method("back"):
			screen.back()
		elif not (screen is AuthScreen):
			go_home()
		else:
			get_tree().quit()

func show_screen(node: Control) -> void:
	if screen:
		screen.queue_free()
	screen = node
	node.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(node)

func go_auth() -> void:
	var s := AuthScreen.new()
	s.done.connect(go_home)
	show_screen(s)

func go_home(tab := -1) -> void:
	if tab >= 0:
		home_tab = tab
	var s := HomeScreen.new()
	s.tab = home_tab
	s.tab_changed.connect(func(t): home_tab = t)
	s.open_chat.connect(go_chat)
	s.open_people.connect(go_people)
	s.open_profile.connect(go_profile)
	s.open_new_channel.connect(go_new_channel)
	show_screen(s)

func go_chat(conv: Dictionary) -> void:
	var s := ChatScreen.new()
	s.conv = conv
	s.closed.connect(go_home)
	s.open_info.connect(go_info)
	show_screen(s)

func go_info(conv: Dictionary) -> void:
	var s := InfoScreen.new()
	s.conv = conv
	s.closed.connect(func(): go_chat(conv))
	s.left.connect(go_home)
	s.open_people.connect(func(): go_people_add(conv))
	show_screen(s)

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

func go_profile() -> void:
	var s := ProfileScreen.new()
	s.closed.connect(go_home)
	s.logged_out.connect(go_auth)
	s.open_bots.connect(go_bots)
	s.open_dev.connect(go_dev)
	show_screen(s)

func go_bots() -> void:
	var s := BotsScreen.new()
	s.closed.connect(go_profile)
	show_screen(s)

func go_dev() -> void:
	var s := DevScreen.new()
	s.closed.connect(go_profile)
	show_screen(s)
