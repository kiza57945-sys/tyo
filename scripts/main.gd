extends Control
## شاشة البداية ثم التنقل بين الشاشات

const AuthScreen := preload("res://scripts/auth_screen.gd")
const HomeScreen := preload("res://scripts/home_screen.gd")
const ChatScreen := preload("res://scripts/chat_screen.gd")
const PeopleScreen := preload("res://scripts/people_screen.gd")
const ProfileScreen := preload("res://scripts/profile_screen.gd")
const BotsScreen := preload("res://scripts/bots_screen.gd")

var screen: Control
var booting := true

func _ready() -> void:
	theme = UI.theme
	get_tree().quit_on_go_back = false
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	await get_tree().create_timer(1.0).timeout
	booting = false
	queue_redraw()
	if Api.load_session() and await Api.load_me():
		go_home()
	else:
		Api.logout()
		go_auth()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.BG)
	if booting:
		var tex: Texture2D = UI.icon("crown")
		var s := 200.0
		draw_texture_rect(tex, Rect2(size / 2.0 - Vector2(s, s) / 2.0, Vector2(s, s)), false, UI.GOLD)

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

func go_home() -> void:
	var s := HomeScreen.new()
	s.open_chat.connect(go_chat)
	s.open_people.connect(go_people)
	s.open_profile.connect(go_profile)
	show_screen(s)

func go_chat(conv: Dictionary) -> void:
	var s := ChatScreen.new()
	s.conv = conv
	s.closed.connect(go_home)
	show_screen(s)

func go_people(group_mode := false) -> void:
	var s := PeopleScreen.new()
	s.group_mode = group_mode
	s.closed.connect(go_home)
	s.chat_ready.connect(go_chat)
	show_screen(s)

func go_profile() -> void:
	var s := ProfileScreen.new()
	s.closed.connect(go_home)
	s.logged_out.connect(go_auth)
	s.open_bots.connect(go_bots)
	show_screen(s)

func go_bots() -> void:
	var s := BotsScreen.new()
	s.closed.connect(go_profile)
	show_screen(s)
