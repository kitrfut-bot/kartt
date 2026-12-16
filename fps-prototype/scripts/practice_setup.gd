extends Control

signal closed

const UI := preload("res://scripts/game_ui.gd")

var _panel: Panel
var _apply: Button
var _fields: Dictionary[StringName, LineEdit] = {}
var _teams: Dictionary[StringName, Array] = {}
var _draft: PracticeRules
var _return_to: Control

func _ready() -> void:
	name = "PracticeSetup"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.shade(self, Color("10110ee8"))
	_panel = UI.panel(UI.PANEL, UI.LINE)
	UI.place(self, _panel, -540, -285, 1080, 570, 0.5, 0.5)
	UI.place(_panel, UI.button("", close, false, 29, "back"), 34, 26, 64, 60)
	UI.place(_panel, UI.label("PRACTICE SETUP", 49, UI.DISPLAY), 119, 18, 500, 74)
	UI.place(_panel, UI.label("OFFLINE   /   PORT 08", 24, UI.BOLD, UI.GOLD,
			HORIZONTAL_ALIGNMENT_RIGHT), 696, 30, 350, 50)
	UI.place(_panel, UI.panel(UI.LINE), 34, 108, 1012, 1)
	UI.place(_panel, UI.panel(UI.LINE), 540, 138, 1, 288)
	_team(&"blue_size", "Your squad", "Including you", 138)
	_team(&"red_size", "Rival squad", "Bots only", 246)
	_stepper(&"rounds_to_win", "First to", "1–13 round wins", 34, 354, 1)
	_stepper(&"buy_time", "Buy time", "5–60 seconds", 574, 138, 5)
	_stepper(&"round_time", "Round time", "30–300 seconds", 574, 246, 15)
	_stepper(&"starting_coins", "Starting credits", "0–99,999", 574, 354, 500)
	UI.place(_panel, UI.panel(UI.LINE), 34, 455, 1012, 1)
	UI.place(_panel, UI.button("DEFAULTS", _refresh.bind(PracticeRules.new())), 34, 478, 180, 66)
	UI.place(_panel, UI.label("Changes last for this session.", 21, UI.BODY, UI.MUTED), 237, 478, 495, 66)
	_apply = UI.button("APPLY", _save, true, 29, "check")
	UI.place(_panel, _apply, 826, 478, 220, 66)
	hide()

func _caption(title: String, hint: String, x: int, y: int) -> void:
	UI.place(_panel, UI.label(title, 27), x, y - 2, 190, 38)
	UI.place(_panel, UI.label(hint, 20, UI.BODY, UI.MUTED), x, y + 34, 190, 32)

func _team(key: StringName, title: String, hint: String, y: int) -> void:
	_caption(title, hint, 34, y)
	_teams[key] = []
	for i in 4:
		var button := UI.button(str(i + 1), _select_team.bind(key, i + 1), false, 30)
		button.name = "%s_%d" % [key, i + 1]
		_teams[key].append(button)
		UI.place(_panel, button, 226 + i * 72, y, 64, 66)

func _select_team(key: StringName, count: int) -> void:
	_draft.set(key, count)
	for i in 4:
		UI.decorate(_teams[key][i], i + 1 == count)

func _stepper(key: StringName, title: String, hint: String, x: int, y: int, step: int) -> void:
	_caption(title, hint, x, y)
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
	UI.place(_panel, minus, x + 192, y, 66, 66)
	UI.place(_panel, field, x + 266, y, 132, 66)
	UI.place(_panel, plus, x + 406, y, 66, 66)

func _commit(key: StringName, delta := 0) -> void:
	var value := _fields[key].text.strip_edges()
	var number: int = value.to_int() if value.is_valid_int() else _draft.get(key)
	_draft.set(key, number + delta)
	_draft = _draft.locked_copy()
	_fields[key].text = str(_draft.get(key))

func _refresh(rules: PracticeRules) -> void:
	_draft = rules.locked_copy()
	for key in _teams:
		_select_team(key, _draft.get(key))
	for key in _fields:
		_fields[key].text = str(_draft.get(key))

func open(from: Control) -> void:
	_return_to = from
	from.hide()
	_refresh(Settings.practice)
	show()
	_apply.grab_focus()

func _save() -> void:
	for key in _fields:
		_commit(key)
	Settings.practice = _draft.locked_copy()
	close()

func close() -> void:
	hide()
	_return_to.show()
	closed.emit()
