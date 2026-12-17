extends Control

signal closed
signal mods_applied(rules: PracticeRules, fill: bool)

const UI := preload("res://scripts/game_ui.gd")
const MAPS := [preload("res://art/lobby/port.webp"), preload("res://art/lobby/foundry.webp")]

var _panel: Panel
var _preview := TextureRect.new()
var _apply: Button
var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _page: Control
var _choices := {}
var _fields: Dictionary[StringName, LineEdit] = {}
var _teams: Dictionary[StringName, Array] = {}
var _draft: PracticeRules
var _return_to: Control

var _custom: bool
var read_only: bool
var _fill: bool
var _bots: Button

func _init(room_rules: PracticeRules = null, guest := false) -> void:
	_custom = room_rules != null
	_draft = room_rules
	read_only = guest

func _ready() -> void:
	name = "PracticeSetup"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.shade(self, Color("10110ee8"))
	_panel = UI.panel(UI.PANEL, UI.LINE)
	UI.place(self, _panel, -540, -285, 1080, 570, 0.5, 0.5)
	UI.place(_panel, UI.button("", close, false, 29, "back"), 34, 26, 64, 60)
	UI.place(_panel, UI.label("PRACTICE MODS" if _custom else "PRACTICE SETUP", 49, UI.DISPLAY), 119, 18, 500, 74)
	UI.place(_panel, UI.panel(UI.LINE), 34, 108, 1012, 1)
	_add_page("MATCH")
	_team(&"blue_size", "Blue team" if _custom else "Your squad", "Slots" if _custom else "Including you", 138)
	_team(&"red_size", "Red team" if _custom else "Rival squad", "Slots" if _custom else "Bots only", 246)
	_stepper(&"rounds_to_win", "First to", "1–13 round wins", 34, 354, 1)
	_stepper(&"buy_time", "Buy time", "5–60 seconds", 574, 138, 5)
	_stepper(&"round_time", "Round time", "30–300 seconds", 574, 246, 15)
	_stepper(&"starting_coins", "Starting credits", "0–99,999", 574, 354, 500)
	_add_page("KIT + MAP")
	_choice(&"unlimited_ammo", "Ammo reserve", "Reload still required", 34, 138, ["Limited", "Unlimited"])
	_stepper(&"grenades", "Grenades", "−1 for unlimited", 34, 246, 1)
	_choice(&"map_id", "Arena", "Map for this match", 34, 354, PracticeRules.ARENAS)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	UI.place(_page, _preview, 574, 138, 472, 282)
	_add_page("COMBAT")
	_choice(&"headshot_only", "Headshots only", "Bullets only", 34, 138, ["Off", "On"])
	_choice(&"friendly_fire", "Friendly fire", "Squad damage", 34, 246, ["Off", "On"])
	_choice(&"knock_revive", "Knock & revive", "5 s hold to revive", 574, 138, ["Off", "On"])
	_choice(&"bot_difficulty", "Bot difficulty", "Both squads", 574, 246, ["Easy", "Normal", "Hard"])
	_choice(&"aim_assist", "Aim assist", "Touch & gamepad", 34, 354, PracticeRules.ASSIST)
	_choice(&"camera_mode", "Camera", "V to switch views", 574, 354, ["Both", "FPP", "TPP"])
	_show_page(0)
	UI.place(_panel, UI.panel(UI.LINE), 34, 455, 1012, 1)
	if not read_only:
		UI.place(_panel, UI.button("DEFAULTS", _defaults), 34, 478, 180, 66)
	if read_only:
		UI.place(_panel, UI.label("Only the host can change mods.", 22, UI.BODY, UI.MUTED), 34, 478, 410, 66)
	elif _custom:
		_bots = UI.button("", _toggle_fill, false, 22)
		UI.place(_panel, _bots, 237, 478, 361, 66)
	else:
		UI.place(_panel, UI.label("Changes last for this session.", 21, UI.BODY, UI.MUTED), 237, 478, 495, 66)
	_apply = UI.button("DONE" if read_only else "APPLY", _save, true, 29, "check")
	UI.place(_panel, _apply, 826, 478, 220, 66)
	hide()

func _add_page(title: String) -> void:
	var tab := UI.button(title, _show_page.bind(_tabs.size()), false, 22)
	UI.place(_panel, tab, 514 + _tabs.size() * 135, 26, 127, 60)
	_tabs.append(tab)
	_page = Control.new()
	UI.place(_panel, _page, 0, 0, 1080, 455)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pages.append(_page)
	UI.place(_page, UI.panel(UI.LINE), 540, 138, 1, 288)

func _show_page(index: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == index
		UI.decorate(_tabs[i], i == index)

func _choice(key: StringName, title: String, hint: String, x: int, y: int, options: Array) -> void:
	_caption(title, hint, x, y)
	if read_only:
		_readout(key, x, y, options)
		return
	var button := UI.button("", _cycle.bind(key), false, 26)
	button.name = key
	UI.place(_page, button, x + 192, y, 280, 66)
	_choices[key] = [button, options]

func _cycle(key: StringName, step := 1) -> void:
	var options: Array = _choices[key][1]
	var value: Variant = _draft.get(key)
	var index := (int(value) + step) % options.size()
	_draft.set(key, bool(index) if value is bool else index)
	_choices[key][0].text = options[index] + "   ›"
	if key == &"map_id":
		_preview.texture = MAPS[index]

func _caption(title: String, hint: String, x: int, y: int) -> void:
	UI.place(_page, UI.label(title, 27), x, y - 2, 190, 38)
	UI.place(_page, UI.label(hint, 20, UI.BODY, UI.MUTED), x, y + 34, 190, 32)

func _readout(key: StringName, x: int, y: int, options: Array = []) -> void:
	var value: Variant = _draft.get(key)
	var text := str(value) if options.is_empty() else str(options[int(value)])
	var label := UI.label(text, 30, UI.BOLD, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	label.name = key
	UI.place(_page, label, x + 192, y, 280, 66)

func _team(key: StringName, title: String, hint: String, y: int) -> void:
	_caption(title, hint, 34, y)
	if read_only:
		_readout(key, 34, y)
		return
	_teams[key] = []
	for i in 4:
		var button := UI.button(str(i + 1), _select_team.bind(key, i + 1), false, 30)
		button.name = "%s_%d" % [key, i + 1]
		_teams[key].append(button)
		UI.place(_page, button, 226 + i * 72, y, 64, 66)

func _select_team(key: StringName, count: int) -> void:
	_draft.set(key, count)
	for i in 4:
		UI.decorate(_teams[key][i], i + 1 == count)

func _stepper(key: StringName, title: String, hint: String, x: int, y: int, step: int) -> void:
	_caption(title, hint, x, y)
	if read_only:
		_readout(key, x, y)
		return
	var field := LineEdit.new()
	field.name = key
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	field.select_all_on_focus = true
	field.add_theme_font_override("font", UI.BODY)
	field.add_theme_font_size_override("font_size", 27)
	field.add_theme_color_override("font_color", UI.PAPER)
	field.add_theme_stylebox_override("normal", UI.box(UI.INK, UI.LINE))
	field.add_theme_stylebox_override("focus", UI.box(Color.TRANSPARENT, UI.GOLD, 2, 2))
	field.focus_exited.connect(_commit.bind(key))
	field.text_submitted.connect(func(_value: String) -> void: field.release_focus())
	_fields[key] = field
	var minus := UI.button("−", _commit.bind(key, -step), false, 33)
	var plus := UI.button("+", _commit.bind(key, step), false, 33)
	minus.name = "%s_minus" % key
	plus.name = "%s_plus" % key
	UI.place(_page, minus, x + 192, y, 66, 66)
	UI.place(_page, field, x + 266, y, 132, 66)
	UI.place(_page, plus, x + 406, y, 66, 66)

func _commit(key: StringName, delta := 0) -> void:
	var value := _fields[key].text.strip_edges()
	var number: int = value.to_int() if value.is_valid_int() else _draft.get(key)
	_draft.set(key, number + delta)
	_draft = _draft.locked_copy()
	_fields[key].text = str(_draft.get(key))

func _refresh(rules: PracticeRules) -> void:
	_draft = rules.locked_copy()
	for key in _choices:
		_cycle(key, 0)
	for key in _teams:
		_select_team(key, _draft.get(key))
	for key in _fields:
		_fields[key].text = str(_draft.get(key))

func _defaults() -> void:
	var rules := PracticeRules.new()
	if _custom:
		rules.blue_size = 2
		rules.red_size = 2
		_set_fill(false)
	_refresh(rules)

func _toggle_fill() -> void:
	_set_fill(not _fill)

func _set_fill(fill: bool) -> void:
	_fill = fill
	_bots.text = "FILL EMPTY SLOTS   /   " + ("ON" if fill else "OFF")

func open(from: Control, fill := false) -> void:
	_return_to = from
	from.hide()
	_show_page(0)
	if read_only:
		_preview.texture = MAPS[_draft.map_id]
		var status := "FILL EMPTY SLOTS   /   " + ("ON" if fill else "OFF")
		UI.place(_panel, UI.label(status, 22, UI.BOLD, UI.PAPER), 460, 478, 330, 66)
	else:
		_refresh(_draft if _custom else Settings.practice)
		if _custom:
			_set_fill(fill)
	show()
	_apply.grab_focus()

func _save() -> void:
	if not read_only:
		for key in _fields:
			_commit(key)
		if _custom:
			mods_applied.emit(_draft.locked_copy(), _fill)
		else:
			Settings.practice = _draft.locked_copy()
	close()

func close() -> void:
	hide()
	_return_to.show()
	closed.emit()
