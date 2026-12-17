extends CanvasLayer

const UI := preload("res://scripts/ui/ui.gd")
const Catalog := preload("res://scripts/weapons/catalog.gd")
const Rooms := preload("res://scenes/rooms/room.tscn")
const Shop := preload("res://scenes/ui/shop.tscn")
const TOP_RIGHT := Vector2(1, 0)
const BOTTOM_LEFT := Vector2(0, 1)

var home := Control.new()
var dialogs := Control.new()
var runner: Node3D
var menu := ""
var _dragging := false
var _heading := 0.0
var _invite: Dictionary = {}
var _pending := ""
var _connection_status: Label

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		add_child(load("res://scenes/lobby/backdrop.tscn").instantiate())
		runner = load("res://scenes/players/runner.tscn").instantiate()
		add_child(runner)
		runner.setup(0, Net.profile.get("equipped", "ump"))
		runner.animate(0.0, false, "lobby", 0.0)
		runner.rotation.y = PI - 0.32
	var canvas := UI.full(self, Control.new())
	canvas.theme = UI.theme()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var safe := MarginContainer.new()
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.full(canvas, safe)
	if OS.has_feature("android"):
		var rect := DisplayServer.get_display_safe_area()
		var screen := DisplayServer.screen_get_size()
		var scale := canvas.size.x / maxf(1, screen.x)
		safe.add_theme_constant_override("margin_left", maxi(0, int(rect.position.x * scale) - 24))
		safe.add_theme_constant_override("margin_right", maxi(0, int((screen.x - rect.end.x) * scale) - 24))
	safe.add_child(home)
	dialogs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.full(canvas, dialogs)
	Net.profile_changed.connect(_profile)
	Net.connection_changed.connect(_connection_changed)
	Net.room_changed.connect(_room_changed)
	Net.invitation.connect(_invited)
	_build_home()
	back()

func _profile() -> void:
	if runner:
		runner.equip(Net.profile.get("equipped", "ump"))
	_build_home()
	if menu == "friends" and Net.online:
		_friends()
	elif menu == "profile":
		back()

func _connection_changed() -> void:
	if not is_inside_tree():
		return
	if not Net.online and menu in ["profile", "friends", "room", "join", "create", "invite", "confirm", "shop", "loadout"]:
		_open("")
	_build_home()
	if Net.online and menu == "server":
		var action := _pending
		_pending = ""
		back()
		if not action.is_empty():
			_go(action)
	elif menu == "server" and is_instance_valid(_connection_status):
		_connection_status.text = "Waking server…" if Net.connecting else "Server unavailable. Check the address and port."
		_connection_status.modulate = UI.MUTED if Net.connecting else UI.ORANGE

func _room_changed() -> void:
	if not is_inside_tree() or Net.room.get("playing", false):
		return
	if Net.room.is_empty() or menu not in ["friends", "settings", "shop", "loadout"]:
		back()

func _invited(data: Dictionary) -> void:
	_invite = data
	_build_home()
	Net.notice.emit("%s invited you to room %s." % [data.name, data.id])

func _open(id: String) -> void:
	menu = id
	home.visible = id.is_empty()
	UI.clear(dialogs)
	_dragging = false

func back() -> void:
	_pending = ""
	if not Net.room.is_empty():
		_go("room")
	else:
		_open("")

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed:
		_dragging = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		if menu.is_empty():
			get_tree().quit()
		else:
			_cancel()

func _cancel() -> void:
	if menu == "room":
		_confirm("LEAVE THIS ROOM?", "Leave room", func(): Net.command("leave"))
	else:
		back()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_cancel()
	if not menu.is_empty() or not runner:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	if event is InputEventMouseMotion and _dragging:
		_heading += event.relative.x * 0.008
		runner.rotation.y = PI - 0.32 + _heading

func _go(id: String) -> void:
	if not Net.online and id not in ["settings", "server", "shop", "loadout", "offline"]:
		_pending = id
		_server()
		return
	match id:
		"shop", "loadout":
			_open(id)
			var shop := Shop.instantiate()
			UI.full(dialogs, shop)
			shop.open(id == "loadout", back, _go.bind("server"))
		"create", "room", "join", "invite", "offline":
			_open(id)
			var rooms := Rooms.instantiate()
			UI.full(dialogs, rooms)
			rooms.open(id, back, _go, _invite.get("id", "") if id == "invite" else "")
			if id == "invite":
				_invite = {}
				_build_home()
		"server": _server()
		"profile": _player()
		"friends": _friends()
		"settings": _settings()

func _build_home() -> void:
	UI.clear(home)
	home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade := TextureRect.new()
	var texture := GradientTexture2D.new()
	texture.fill_to = Vector2(0, 1)
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([0, 0.21, 0.70, 1])
	texture.gradient.colors = PackedColorArray([Color("#091524a1"), Color.TRANSPARENT, Color.TRANSPARENT, Color("#0b17247d")])
	fade.texture = texture
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.full(home, fade)
	var brand := UI.row(home, 6)
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand.position = Vector2(42, 25)
	UI.icon(brand, "emblem", 70)
	var nameplate := UI.label(brand, "BREAKLINE", 60, Color.WHITE, UI.DISPLAY)
	nameplate.add_theme_color_override("font_shadow_color", Color("#0d233690"))
	nameplate.add_theme_constant_override("shadow_offset_y", 4)
	var actions := HBoxContainer.new()
	UI.place(home, actions, TOP_RIGHT, Vector2(-740, 28), Vector2(695, 68))
	actions.alignment = BoxContainer.ALIGNMENT_END
	var account := UI.button(actions, "", _go.bind("profile"), "", false, 234, 68)
	account.fill = UI.DIM
	var profile_row := UI.row(account)
	profile_row.position = Vector2(6, 6)
	profile_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.icon(profile_row, "avatar", 56)
	var info := UI.col(profile_row, -2)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nick := UI.title(info, Net.profile.get("name", "Rookie"), 27)
	nick.clip_text = true
	nick.custom_minimum_size.x = 142
	UI.label(info, "ID  " + Net.profile.get("id", "—"), 14, UI.MUTED)
	var balance := UI.button(actions, str(Net.profile.get("coins", "—")), _go.bind("shop"), "coin", false, 126, 68, 27)
	balance.fill = UI.DIM
	var mute := UI.button(actions, "", _toggle_music, "volume-2" if Net.prefs.music else "volume-x", false, 68, 68)
	mute.fill = UI.DIM
	UI.button(actions, "", _settings, "settings", false, 68, 68).fill = UI.DIM
	var nav := VBoxContainer.new()
	nav.add_theme_constant_override("separation", 12)
	UI.place(home, nav, Vector2(0, 0.5), Vector2(48, -115), Vector2(238, 240))
	for option in [["shop","SHOP","shopping-bag"], ["loadout","LOADOUT","backpack"], ["friends","FRIENDS","users-round"]]:
		var item := UI.button(nav, option[1], _go.bind(option[0]), option[2], false, 225, 72, 30, 10, true)
		item.fill = UI.DIM
		item.stripe = true
		if option[0] == "friends" and not Net.profile.get("requests", []).is_empty():
			var count := UI.title(item, str(Net.profile.requests.size()), 23, UI.LIME)
			count.position = Vector2(190, 20)
	var footer := HBoxContainer.new()
	UI.place(home, footer, BOTTOM_LEFT, Vector2(46, -94), Vector2(375, 56))
	var state := "ONLINE" if Net.online else ("Waking server…" if Net.connecting else "CONNECT")
	var network := UI.button(footer, state, _server, "wifi" if Net.online else "globe", false, 212, 56, 22, 7)
	network.fill = UI.DIM
	network.stripe = Net.online
	if not _invite.is_empty():
		UI.button(footer, "INVITATION", _go.bind("invite"), "log-in", true, 180, 56, 22, 7)
	var play := VBoxContainer.new()
	UI.place(home, play, Vector2.ONE, Vector2(-417, -400), Vector2(370, 364))
	play.add_theme_constant_override("separation", 10)
	var mode := UI.row(play, 14)
	mode.alignment = BoxContainer.ALIGNMENT_END
	var mode_title := UI.label(mode, "CLASH SQUAD", 52, Color.WHITE, UI.DISPLAY)
	mode_title.add_theme_color_override("font_shadow_color", Color("#0b1927cc"))
	mode_title.add_theme_constant_override("shadow_offset_y", 4)
	mode_title.add_theme_constant_override("outline_size", 7)
	mode_title.add_theme_color_override("font_outline_color", Color("#0b19274d"))
	UI.icon(mode, "swords", 48, UI.LIME)
	var create := UI.button(play, "CREATE ROOM", _go.bind("create"), "plus", true, 360, 94, 38, 15)
	create.outlined = true
	var join := UI.button(play, "JOIN ROOM", _go.bind("join"), "log-in", false, 360, 76, 33, 13)
	join.fill = UI.DIM
	join.outlined = true
	var offline := UI.button(play, "OFFLINE VS BOTS", _go.bind("offline"), "users-round", false, 360, 68, 29, 12)
	offline.fill = UI.DIM
	offline.stripe = true

func _toggle_music() -> void:
	Net.prefs.music = 0.0 if Net.prefs.music else 0.4
	Net.save_prefs()
	_build_home()

func _server() -> void:
	_open("server")
	var body := UI.window(dialogs, "GAME SERVER", "globe", Vector2(820, 436), back)
	UI.label(body, "Use the same Breakline link as your friends. Render uses port 443.", 20, UI.MUTED)
	var labels := UI.row(body)
	UI.expand(UI.title(labels, "SERVER HOST", 21))
	UI.title(labels, "PORT", 21).custom_minimum_size.x = 142
	var row := UI.row(body)
	var address := UI.field(row, "Server hostname", Net.host, 253)
	var port := UI.field(row, "Port", str(Net.port), 5)
	port.size_flags_horizontal = Control.SIZE_SHRINK_END
	port.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_connection_status = UI.label(body, "Waking server…" if Net.connecting else ("Connected" if Net.online else "Offline"), 18)
	_connection_status.modulate = UI.LIME if Net.online else UI.MUTED
	UI.spacer(body)
	var footer := UI.row(body)
	UI.button(footer, "DEFAULT", func():
		address.text = Net.default_host
		port.text = str(Net.default_port)
	, "refresh-cw")
	UI.expand(UI.button(footer, "CONNECT", func():
		Net.connect_to(address.text.strip_edges().to_lower(), port.text.to_int())
	, "arrow-right", true))

func _player() -> void:
	_open("profile")
	var body := UI.window(dialogs, "PLAYER PROFILE", "user-round", Vector2(670, 400), back)
	var identity := UI.row(body, 18)
	UI.icon(identity, "avatar", 76)
	UI.expand(UI.title(identity, "ID   " + Net.profile.id, 32))
	UI.button(identity, "COPY ID", func():
		DisplayServer.clipboard_set(Net.profile.id)
		Net.notice.emit("Player ID copied.")
	, "copy")
	UI.label(body, "Display name", 19, UI.MUTED)
	var nick := UI.field(body, "Display name", Net.profile.name, 20)
	UI.button(body, "SAVE PROFILE", func(): Net.command("rename", {"name": nick.text}), "check", true)

func _settings() -> void:
	_open("settings")
	var body := UI.window(dialogs, "SETTINGS", "settings", Vector2(920, 715), back)
	var levels := UI.row(body)
	UI.expand(UI.title(levels, "GRAPHICS", 25))
	for i in range(3):
		UI.button(levels, ["LOW", "BALANCED", "HIGH"][i], func():
			Net.prefs.quality = i
			Net.save_prefs()
			_settings()
		, "", Net.prefs.quality == i, 154, 55, 23)
	for setting in [["camera", "Camera sensitivity", 2.5], ["ads", "Aim sensitivity", 2.5], ["scope", "Scope sensitivity", 2.5], ["assist", "Aim assist", 1.0], ["music", "Lobby music", 1.0], ["sound", "Sound effects", 1.0]]:
		var line := UI.row(body, 22)
		line.custom_minimum_size.y = 50
		UI.label(line, setting[1], 20).custom_minimum_size.x = 235
		var slider := HSlider.new()
		slider.min_value = 0.05 if setting[2] > 1.0 else 0
		slider.max_value = setting[2]
		slider.step = 0.05
		slider.value = Net.prefs[setting[0]]
		slider.size_flags_vertical = Control.SIZE_EXPAND_FILL
		line.add_child(UI.expand(slider))
		var percent := UI.title(line, "%d%%" % roundi(slider.value * 100), 24, UI.LIME)
		percent.custom_minimum_size.x = 65
		slider.value_changed.connect(func(v):
			percent.text = "%d%%" % roundi(v * 100)
			Net.prefs[setting[0]] = v
			Net.save_prefs()
		)
	var footer := UI.row(body)
	UI.expand(UI.button(footer, "SERVER", _server, "globe"))
	UI.expand(UI.button(footer, "DONE", func():
		_build_home()
		back()
	, "check", true))

func _friends() -> void:
	_open("friends")
	var body := UI.window(dialogs, "FRIENDS", "users-round", Vector2(860, 680), back)
	var input := UI.row(body)
	var target := UI.field(input, "Enter player ID", "", 24)
	UI.button(input, "ADD FRIEND", func():
		Net.command("friend", {"id": target.text.strip_edges()})
	, "user-plus", true)
	UI.label(body, "Your player ID:   " + Net.profile.id, 19, UI.MUTED)
	var list := UI.scroll(body)
	for user in Net.profile.requests:
		var row := UI.row(UI.panel(list))
		UI.expand(UI.title(row, user.name + "   •   REQUEST"))
		UI.button(row, "ACCEPT", Net.command.bind("friend", {"id": user.id}), "check", true)
		UI.button(row, "", Net.command.bind("unfriend", {"id": user.id}), "x")
	for user in Net.profile.friends:
		var row := UI.row(UI.panel(list))
		UI.icon(row, "avatar", 52)
		var info := UI.col(row, 1)
		UI.expand(info)
		UI.title(info, user.name)
		UI.label(info, ("Online" if user.online else "Offline") + "   /   " + user.id, 16, UI.LIME if user.online else UI.MUTED)
		if user.online and not Net.room.is_empty():
			UI.button(row, "INVITE", Net.command.bind("invite", {"id": user.id}), "plus", true)
		UI.button(row, "", _confirm.bind("REMOVE FRIEND?", "Remove", Net.command.bind("unfriend", {"id": user.id})), "x")
	if Net.profile.friends.is_empty() and Net.profile.requests.is_empty():
		UI.label(list, "Add friends by ID, then invite them from your room.", 20, UI.MUTED)
	if not _invite.is_empty() and Net.room.is_empty():
		UI.button(body, "JOIN " + _invite.name.to_upper() + "’S ROOM", _go.bind("invite"), "log-in", true)

func _confirm(caption: String, action: String, callback: Callable) -> void:
	var cancel := _friends if menu == "friends" else back
	_open("confirm")
	var body := UI.window(dialogs, caption, "user-round", Vector2(630, 225), cancel)
	UI.button(body, action.to_upper(), func():
		callback.call()
		cancel.call()
	, "check", true)
