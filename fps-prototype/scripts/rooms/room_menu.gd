extends Control
## Custom room entry and staging area. No socket is opened by the offline lobby.
const UI := preload("res://scripts/game_ui.gd")
const GOLD := Color("ffb329")
const PAPER := Color("ecf5fc")
const MUTED := Color("98b1c7")
const TEAM := [Color("6ddafd"), Color("ff8272")]
const PANEL := Color("122337f2")
var _map := 0
var _size := 2
var _fill := false
var _name_field: LineEdit
var _code: LineEdit
var _content := Control.new()
var _status := UI.label("", 22, UI.BODY, GOLD)
var _busy := false
var _leaving := false

func open(map_id: int) -> void:
	_map = map_id
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.shade(self, Color("060e19db"))
	UI.place(self, _content, -518, -288, 1036, 562, 0.5, 0.5)
	UI.place(self, _status, -520, 278, 1040, 42, 0.5, 0.5)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Net.notice.connect(_notice)
	Net.room_changed.connect(_room)
	Net.closed.connect(_closed)
	Net.match_started.connect(_play)
	_entry()

func _header(title: String, subtitle: String) -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	UI.place(_content, UI.button("", _back, false, 30, "back"), 0, 7, 66, 62)
	UI.place(_content, UI.label(title, 53, UI.DISPLAY, PAPER), 90, -6, 560, 76)
	UI.place(_content, UI.label(subtitle, 24, UI.BOLD, GOLD, HORIZONTAL_ALIGNMENT_RIGHT), 546, 8, 490, 62)

func _field(holder: Control, placeholder: String, x: int, y: int, width: int, limit: int) -> LineEdit:
	var field := LineEdit.new()
	field.max_length = limit
	field.placeholder_text = placeholder
	field.add_theme_font_override("font", UI.BOLD)
	field.add_theme_font_size_override("font_size", 28)
	field.add_theme_color_override("font_color", PAPER)
	field.add_theme_color_override("font_placeholder_color", MUTED)
	for style in ["normal", "focus"]:
		var box := UI.box(Color("091627"), GOLD if style == "focus" else Color("40576d"), 4)
		box.content_margin_left = 18
		field.add_theme_stylebox_override(style, box)
	UI.place(holder, field, x, y, width, 62)
	return field

func _entry() -> void:
	_busy = false
	_header("CUSTOM ROOM", "FRIENDS    /    ONLINE")
	var plate := UI.panel(PANEL, Color("37516a"), 6)
	UI.place(_content, plate, 0, 90, 1036, 458)
	UI.place(plate, UI.label("CALLSIGN", 22, UI.BOLD, MUTED), 32, 22, 145, 62)
	_name_field = _field(plate, "Your name", 170, 22, 462, 16)
	_name_field.text = "Player %03d" % randi_range(1, 999)
	UI.place(plate, UI.label(PracticeRules.ARENAS[_map].to_upper(), 28, UI.DISPLAY, PAPER, HORIZONTAL_ALIGNMENT_RIGHT), 650, 22, 352, 62)
	UI.place(plate, UI.panel(Color("354d65")), 32, 108, 972, 1)
	UI.place(plate, UI.panel(Color("354d65")), 518, 140, 1, 282)
	UI.place(plate, UI.label("HOST A MATCH", 32, UI.DISPLAY, PAPER), 32, 130, 450, 50)
	var sizes: Array[Button] = []
	for i in 4:
		var n := i + 1
		var choice := UI.button("%dv%d" % [n, n], func():
			_size = n
			for slot in sizes.size():
				UI.decorate(sizes[slot], slot + 1 == n), n == _size)
		sizes.append(choice)
		UI.place(plate, choice, 32 + i * 115, 200, 104, 62)
	var bots := UI.button("FILL EMPTY SLOTS     /     OFF", _toggle_fill, false, 22)
	bots.name = "Bots"
	UI.place(plate, bots, 32, 274, 449, 55)
	UI.place(plate, UI.button("CREATE ROOM", _create, true, 30), 32, 354, 449, 74)
	UI.place(plate, UI.label("JOIN A FRIEND", 32, UI.DISPLAY, PAPER), 554, 130, 450, 50)
	_code = _field(plate, "Room code", 554, 200, 449, 10)
	_code.text_submitted.connect(func(_t): _join())
	UI.place(plate, UI.label("The host chooses the map and team size.", 21, UI.BODY, MUTED), 554, 275, 450, 55)
	UI.place(plate, UI.button("JOIN ROOM", _join, false, 30), 554, 354, 449, 74)

func _toggle_fill() -> void:
	_fill = not _fill
	var button: Button = _content.find_child("Bots", true, false)
	button.text = "FILL EMPTY SLOTS     /     " + ("ON" if _fill else "OFF")

func _connectable() -> bool:
	if _busy:
		return false
	if _name_field.text.strip_edges().is_empty():
		_notice("Enter a callsign first.")
		return false
	_busy = true
	_status.text = "Connecting…   The first connection may take a minute."
	return true

func _create() -> void:
	if _connectable():
		Net.create_room(_name_field.text.strip_edges(), _map, _size, _fill)

func _join() -> void:
	if _code.text.strip_edges().is_empty():
		_notice("Enter the code from your host.")
	elif _connectable():
		Net.join_room(_name_field.text.strip_edges(), _code.text.strip_edges().to_upper())

func _room(room: Dictionary) -> void:
	if _leaving or room.is_empty():
		return
	_busy = false
	_status.text = ""
	var host: bool = int(room.host) == Net.player_id
	var own := 0
	var ready := false
	var can_start := true
	_map = int(room.map)
	_size = int(room.size)
	_header("ROOM   /   " + str(room.code), "%s      •      %dv%d" % [PracticeRules.ARENAS[_map].to_upper(), _size, _size])
	for player in room.players:
		if int(player.id) == Net.player_id:
			own = int(player.team)
			ready = player.ready
		if not player.ready or not player.connected:
			can_start = false
	for side in 2:
		var plate := UI.panel(PANEL, Color("37516a"), 6)
		UI.place(_content, plate, 528 * side, 95, 508, 329)
		UI.place(plate, UI.panel(TEAM[side]), 0, 0, 508, 4)
		UI.place(plate, UI.label("BLUE" if side == 0 else "RED", 33, UI.DISPLAY, TEAM[side]), 24, 16, 196, 56)
		var pick := UI.button("YOUR TEAM" if own == side else "SWITCH SIDE", Net.pick_team.bind(side), false, 21)
		pick.disabled = own == side
		UI.place(plate, pick, 288, 18, 196, 55)
		var count := 0
		for player in room.players:
			if int(player.team) != side:
				continue
			var line := str(player.name) + ("   /   HOST" if int(player.id) == int(room.host) else "")
			var label := UI.label(line, 24, UI.BOLD, GOLD if int(player.id) == Net.player_id else PAPER)
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			UI.place(plate, label, 24, 88 + count * 56, 310, 50)
			var state := ("READY" if player.ready else "WAITING") if player.connected else "RECONNECTING"
			var tint := Color("72e5ad") if state == "READY" else MUTED
			UI.place(plate, UI.label(state, 19, UI.BOLD, tint, HORIZONTAL_ALIGNMENT_RIGHT), 338, 88 + count * 56, 146, 50)
			count += 1
		if not room.bots and count < _size:
			can_start = false
		for i in range(count, _size):
			UI.place(plate, UI.label("BOT   /   AUTO FILL" if room.bots else "+   OPEN SLOT", 21, UI.BOLD, MUTED), 24, 88 + i * 56, 350, 50)
	UI.place(_content, UI.button("LEAVE", _back), 0, 457, 240, 84)
	UI.place(_content, UI.button("UNREADY" if ready else "READY UP", Net.ready_up.bind(not ready), not ready, 29), 458, 457, 272, 84)
	var start := UI.button("START MATCH" if host else "HOST STARTS", Net.start_match, host and can_start, 29)
	start.disabled = not host or not can_start
	UI.place(_content, start, 748, 457, 288, 84)
	if not can_start:
		_status.text = "Share the room code. Fill both teams and ready up."

func _play(info: Dictionary) -> void:
	_leaving = true
	Settings.practice.map_id = int(info.map)
	SFX.set_menu(false)
	get_tree().change_scene_to_file("res://scenes/online.tscn")

func _notice(message: String) -> void:
	_busy = false
	_status.text = message

func _closed() -> void:
	if not _leaving:
		_entry()
		_status.text = "Disconnected. Create a room or join again."

func _back() -> void:
	_leaving = true
	Net.leave_room()
	queue_free()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and not _leaving:
		_back()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
