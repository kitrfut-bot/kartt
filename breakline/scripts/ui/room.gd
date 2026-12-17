extends Control

const UI := preload("res://scripts/ui/ui.gd")
const MAPS := ["BREAKWATER", "SWITCHYARD"]
const Rules := preload("res://resources/settings/room_rules.gd")

var _back: Callable
var _go: Callable
var _rules: Dictionary
var _editing := false
var _offline := false
var _difficulty := 1
var _password := ""
var _owner := false
var _fields := {}

func open(screen: String, back: Callable, go: Callable, invitation: String) -> void:
	_back = back
	_go = go
	match screen:
		"join", "invite": _join(invitation)
		"offline":
			_offline = true
			_configure(false)
		"create": _configure(false)
		"room": _teams()

func _join(code: String) -> void:
	var body := UI.window(self, "JOIN ROOM", "log-in", Vector2(660, 455), _back)
	UI.title(body, "ROOM ID", 22, UI.MUTED)
	var entry := UI.field(body, "6-character room ID", code, 6)
	UI.title(body, "PASSWORD", 22, UI.MUTED)
	var password := UI.field(body, "Only for locked rooms", "", 32, true)
	UI.spacer(body)
	UI.button(body, "JOIN ROOM", func():
		Net.command("join", {"id": entry.text.strip_edges(), "password": password.text})
	, "arrow-right", true, 0, 65, 28)

func _configure(editing: bool) -> void:
	_editing = editing
	_rules = Net.room.settings.duplicate() if editing else Rules.DEFAULTS.duplicate()
	_editor()

func _editor() -> void:
	UI.clear(self)
	_fields.clear()
	var caption := "ROOM SETTINGS" if _editing else "CREATE ROOM"
	var body := UI.window(self, "OFFLINE VS BOTS" if _offline else caption, "sliders-horizontal", Vector2(1120, 733), _back)
	var presets := UI.row(body, 10)
	for pair in [[1,1], [2,2], [3,3], [4,4], [1,4]]:
		var selected: bool = _rules.a == pair[0] and _rules.b == pair[1]
		UI.expand(UI.button(presets, "%d v %d" % pair, func():
			if _read():
				_rules.a = pair[0]
				_rules.b = pair[1]
				_editor()
		, "", selected, 118))
	var columns := UI.row(body, 22)
	var left := _column(columns)
	var right := _column(columns)
	_number(left, "a", "Orange slots")
	_number(left, "b", "Cyan slots")
	_number(left, "rounds", "Best of")
	_number(left, "revive", "Revive time (s)", 1, 10)
	_number(left, "coins", "Starting coins")
	_cycle(left, "map", "Arena", MAPS)
	_cycle(right, "head_only", "Headshots only", ["OFF", "ON"])
	_cycle(right, "ammo", "Ammo", ["UNLIMITED", "LIMITED"])
	_cycle(right, "throwables", "Throwables", ["UNLIMITED", "LIMITED"])
	_number(right, "walls", "Gloo Walls")
	_number(right, "grenades", "Grenades")
	if _offline:
		var line := UI.row(right)
		UI.expand(UI.label(line, "Bot difficulty", 20))
		UI.button(line, ["EASY", "NORMAL", "HARD"][_difficulty], _cycle_difficulty, "refresh-cw", false, 240, 54, 23)
	elif not _editing:
		_fields.password = UI.field(right, "Optional room password", _password, 32, true)
	else:
		UI.label(right, "Editing resets ready status.", 19, UI.MUTED)
	UI.spacer(body)
	var bar := UI.row(body)
	if _offline:
		UI.expand(UI.label(bar, "You play on Orange. Bots fill every other slot.", 19, UI.MUTED))
		UI.button(bar, "START OFFLINE", _submit, "arrow-right", true, 330, 66, 30, 9)
	else:
		UI.expand(UI.label(bar, "Private room   /   Invite friends or share the ID", 19, UI.MUTED))
		UI.button(bar, "SAVE SETTINGS" if _editing else "CREATE ROOM", _submit, "check" if _editing else "plus", true, 330, 66, 30, 9)

func _cycle_difficulty() -> void:
	if _read():
		_difficulty = (_difficulty + 1) % 3
		_editor()

func _column(parent: Control) -> VBoxContainer:
	var margin := UI.panel(parent, Color("#16232f"), 16, 14)
	UI.expand(margin.get_parent())
	return UI.col(margin, 10)

func _number(parent: Control, key: String, caption: String, low := 0, high := 0) -> void:
	if Rules.LIMITS.has(key):
		low = Rules.LIMITS[key][0]
		high = Rules.LIMITS[key][1]
	var line := UI.row(parent, 6)
	UI.expand(UI.label(line, caption, 20))
	var input := LineEdit.new()
	input.custom_minimum_size = Vector2(124, 54)
	input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL if key == "revive" else LineEdit.KEYBOARD_TYPE_NUMBER
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.select_all_on_focus = true
	input.max_length = 6
	input.text = str(_rules[key])
	var locked: bool = key in ["walls", "grenades"] and not _rules.throwables
	var step := 0.5 if key == "revive" else (500.0 if key == "coins" else 1.0)
	UI.button(line, "−", _adjust.bind(input, -step, low, high), "", false, 52, 54).disabled = locked
	line.add_child(input)
	input.editable = not locked
	UI.button(line, "+", _adjust.bind(input, step, low, high), "", false, 52, 54).disabled = locked
	if locked:
		line.modulate.a = 0.38
	_fields[key] = {"input": input, "low": low, "high": high, "caption": caption}

func _adjust(input: LineEdit, step: float, low: int, high: int) -> void:
	input.text = String.num(clampf(input.text.to_float() + step, low, high), 1).trim_suffix(".0")

func _cycle(parent: Control, key: String, caption: String, options: Array) -> void:
	var line := UI.row(parent)
	UI.expand(UI.label(line, caption, 20))
	UI.button(line, options[int(_rules[key])], func():
		if _read():
			if key == "map":
				_rules.map = 1 - _rules.map
			else:
				_rules[key] = not _rules[key]
			_editor()
	, "refresh-cw", false, 240, 54, 23)

func _read() -> bool:
	for key in _fields:
		if key == "password":
			_password = _fields.password.text
			continue
		var field: Dictionary = _fields[key]
		var raw: String = field.input.text
		var valid := raw.is_valid_float() if key == "revive" else raw.is_valid_int()
		if not valid or raw.to_float() < field.low or raw.to_float() > field.high:
			Net.notice.emit("%s: enter %d–%d." % [field.caption, field.low, field.high])
			return false
		if key == "revive":
			_rules[key] = raw.to_float()
		else:
			_rules[key] = raw.to_int()
	return true

func _submit() -> void:
	if _read():
		if _offline:
			Net.start_offline(_rules, _difficulty)
		elif _editing:
			Net.command("configure", {"settings": _rules})
		else:
			Net.command("create", {"settings": _rules, "password": _password})

func _teams() -> void:
	UI.clear(self)
	var room := Net.room
	_rules = room.settings
	_owner = room.owner == Net.profile.id
	var body := UI.window(self, "ROOM   " + room.id, "lock-keyhole" if room.locked else "users-round", Vector2(1210, 735), _leave)
	var header := body.get_child(0)
	var copy := UI.button(header, "COPY ID", func():
		DisplayServer.clipboard_set(room.id)
		Net.notice.emit("Room ID copied.")
	, "copy", false, 160, 52, 22)
	header.move_child(copy, 2)
	var settings := UI.row(body)
	var details := "%s    /    %d v %d    /    BEST OF %d    /    %d COINS" % [MAPS[_rules.map], _rules.a, _rules.b, _rules.rounds, _rules.coins]
	UI.expand(UI.title(settings, details, 24, UI.MUTED))
	UI.button(settings, "LOADOUT", _go.bind("loadout"), "backpack", false, 160, 52, 22)
	UI.button(settings, "INVITE", _go.bind("friends"), "user-plus", false, 145, 52, 22)
	if _owner:
		UI.button(settings, "", _configure.bind(true), "sliders-horizontal", false, 60, 52)
	var columns := UI.row(body, 22)
	var ready := false
	for team in range(2):
		var slots: int = _rules.a if team == 0 else _rules.b
		var side := _column(columns)
		var color := UI.ORANGE if team == 0 else UI.CYAN
		var members: Array = room.players.filter(func(p): return p.team == team)
		UI.title(side, "%s     /     %d OF %d" % ["ORANGE" if team == 0 else "CYAN", members.size(), slots], 27, color)
		for index in range(slots):
			if index >= members.size():
				UI.button(side, "OPEN SLOT", _go.bind("friends"), "plus", false, 0, 66, 22).modulate.a = 0.55
				continue
			var person: Dictionary = members[index]
			var me: bool = person.id == Net.profile.id
			var owner: bool = person.id == room.owner
			if me:
				ready = person.ready
			var line := UI.row(UI.panel(side, UI.CARD, 12, 6), 10)
			UI.icon(line, "avatar", 50)
			var card := UI.col(line, -2)
			UI.expand(card)
			var name_label := UI.title(card, person.name + ("   •   YOU" if me else ""), 26)
			name_label.clip_text = true
			var status := "OWNER" if owner else ("READY" if person.ready else "NOT READY")
			if not person.online:
				status = "RECONNECTING"
			UI.title(card, status + "    /    " + person.id, 17, UI.LIME if person.online and (owner or person.ready) else UI.MUTED)
			if _owner or me:
				UI.button(line, "", Net.command.bind("team", {"team": 1 - team, "id": person.id}), "arrow-left-right", false, 54, 54)
			if _owner and not me:
				UI.button(line, "", _confirm.bind("transfer", person), "crown", false, 54, 54)
				UI.button(line, "", _confirm.bind("kick", person), "x", false, 54, 54)
	UI.spacer(body)
	var limits := "Unlimited equipment" if not _rules.throwables else "%d walls • %d grenades" % [_rules.walls, _rules.grenades]
	UI.label(body, "%s     /     %s     /     %s     /     %ss revive" % [
		"Headshots only" if _rules.head_only else "All hits", "Limited ammo" if _rules.ammo else "Unlimited ammo", limits, _rules.revive], 18, UI.MUTED)
	var footer := UI.row(body)
	UI.button(footer, "LEAVE ROOM", _leave, "log-out", false, 210, 64)
	UI.spacer(footer)
	if _owner:
		UI.button(footer, "START MATCH", Net.command.bind("start"), "arrow-right", true, 295, 64, 30, 10)
	else:
		UI.button(footer, "NOT READY" if ready else "READY", Net.command.bind("ready", {"ready": not ready}), "check", not ready, 260, 64, 30, 10)

func _leave() -> void:
	_confirm("leave", {})

func _confirm(action: String, person: Dictionary) -> void:
	UI.clear(self)
	var prompts := {"kick": "REMOVE PLAYER", "transfer": "TRANSFER OWNERSHIP", "leave": "LEAVE ROOM"}
	var body := UI.window(self, prompts[action], "users-round", Vector2(630, 285), _teams)
	UI.label(body, "Leave this room?" if action == "leave" else "Confirm for %s  /  %s?" % [person.name, person.id], 20, UI.MUTED)
	var buttons := UI.row(body)
	UI.expand(UI.button(buttons, "CANCEL", _teams))
	UI.expand(UI.button(buttons, "CONFIRM", Net.command.bind(action, {"id": person.get("id", "")}), "check", true))
