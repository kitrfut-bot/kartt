extends Control

const UI := preload("res://scripts/game_ui.gd")
const PracticeSetup := preload("res://scripts/practice_setup.gd")
const MAPS := PracticeSetup.MAPS
const WORDMARK := preload("res://art/lobby/wordmark.png")
const GOLD := Color("ffb329")
const INK := Color("0a121e")
const FROST := Color("aeccdc")
const THANKS := "APPLE, ANKAN, AMAN, RAIHAN, TANBIR, FAHIM, IMTIAZ, IMRAN."
const WIDTH := 500
const TILE := 243
const CHECK := preload("res://art/icons/check.svg")

@onready var _stage: TextureRect = $Stage
var _menu: Control
var _dashboard: Control
var _options: Options
var _setup: PracticeSetup
var _teams: Label
var _target: Label
var _summary: Control
var _invite: Label
var _modes: Array[Button] = []
var _arenas: Array[Button] = []
var _play: Button
var _sound: Button
var _online := false
var _room: Control
var _weapons: Control
var _wash := GradientTexture2D.new()
var _shade := GradientTexture2D.new()

func _ready() -> void:
	if "--server" in OS.get_cmdline_user_args() or OS.has_feature("dedicated_server"):
		hide()
		set_process_unhandled_input(false)
		return
	_menu = Control.new()
	_dashboard = Control.new()
	_options = Options.new()
	_setup = PracticeSetup.new()
	_teams = UI.label("", 25)
	_target = UI.label("", 25)
	_summary = Control.new()
	_invite = UI.label("Create a room or join with a code", 23, UI.BODY)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SFX.set_menu(true)
	_wash.gradient = Gradient.new()
	_wash.gradient.offsets = PackedFloat32Array([0, 0.46, 0.59, 0.75, 1])
	_wash.gradient.colors = PackedColorArray([Color("080e19"), Color("0a1624"), Color("0b192ad9"),
			Color("1020344b"), Color("1b283300")])
	_wash.fill_to = Vector2.RIGHT
	_shade.gradient = Gradient.new()
	_shade.gradient.colors = PackedColorArray([Color("050c1600"), Color("050c16f8")])
	_shade.fill_to = Vector2.DOWN
	_menu.name = "Menu"
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_menu.visibility_changed.connect(_sync_stage)
	_menu.add_child(_dashboard)
	_dashboard.size = Vector2(WIDTH, 608)
	_dashboard.draw.connect(_draw_dashboard)
	_build_menu()
	add_child(_options)
	_options.hide()
	_options.closed.connect(_focus_play)
	add_child(_setup)
	_setup.closed.connect(_update_practice)
	resized.connect(_layout)
	_layout()
	_update_practice()

func _sync_stage() -> void:
	_stage.visible = _menu.visible
	_stage.set_process(_menu.visible)

func _layout() -> void:
	var margin := roundf(62 + (size.x - 1280) * 0.20)
	_dashboard.position = Vector2(margin, roundf((size.y - _dashboard.size.y) / 2))
	var height := minf(size.y, size.x * 0.63)
	_stage.size = Vector2(height * 4 / 3, height)
	_stage.position = Vector2(roundf(size.x * 0.725 - _stage.size.x / 2), size.y - height)
	queue_redraw()

func _draw() -> void:
	var w := maxf(size.y * 12 / 7, size.x * 0.8)
	var center := size.x * 0.725
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_texture_rect(MAPS[Settings.practice.map_id], Rect2(center - w / 2, 0, w, size.y), false)
	draw_texture_rect(_wash, Rect2(0, 0, center, size.y), false)
	draw_texture_rect(_shade, Rect2(0, size.y * 0.72, size.x, size.y * 0.28), false)

func _draw_dashboard() -> void:
	for i in 3:
		var x := 4 + 8 * i
		_dashboard.draw_line(Vector2(x, -13), Vector2(x + 5, -30), GOLD, 4, true)
	_dashboard.draw_texture_rect(WORDMARK, Rect2(0, 0, WIDTH, 88), false)
	for y in [126, 270]:
		_dashboard.draw_line(Vector2(75, y), Vector2(WIDTH, y), Color("bddcf047"), 1)
		_dashboard.draw_line(Vector2(WIDTH - 30, y), Vector2(WIDTH, y), GOLD, 2)

func _build_menu() -> void:
	var d := _dashboard
	UI.place(d, UI.label("DEV BY MIZAN", 24, UI.BOLD, GOLD), 34, -41, 240, 38)
	var footer := UI.panel(Color("060e19dd"))
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(_menu, footer, 0, -42, 0, 42, 0.0, 1.0)
	footer.anchor_right = 1.0
	var credits := HBoxContainer.new()
	credits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	credits.alignment = BoxContainer.ALIGNMENT_CENTER
	credits.add_theme_constant_override("separation", 14)
	footer.add_child(credits)
	credits.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	credits.add_child(UI.label("SPECIAL THANKS TO", 18, UI.BOLD, GOLD))
	credits.add_child(UI.label(THANKS, 18, UI.BOLD, Color("d0deeb")))
	UI.place(d, UI.label("MODE", 23, UI.BOLD, FROST), 0, 106, 75, 40)
	for i in 2:
		var title := "PLAY WITH BOTS" if i == 0 else "CUSTOM"
		var mode := _tile(title, _select_mode.bind(i), i, false)
		_modes.append(mode)
		UI.place(mode, UI.symbol("pad" if i == 0 else "group"), 17, 24, 36, 36)
		UI.place(mode, UI.label(title, 25), 68, 11, 160, 36)
		UI.place(mode, UI.label("Offline" if i == 0 else "Online with friends", 19, UI.BODY, FROST),
				68, 43, 170, 32)
	UI.place(d, UI.label("MAP", 23, UI.BOLD, FROST), 0, 250, 75, 40)
	for i in MAPS.size():
		var title: String = PracticeRules.ARENAS[i]
		var arena := _tile(title, _select_arena.bind(i), i, true)
		_arenas.append(arena)
		var caption := UI.label(title.to_upper(), 30, UI.DISPLAY)
		UI.place(arena, caption, 17, 79, 206, 47)
	UI.place(d, _summary, 0, 443, WIDTH, 62)
	UI.place(_summary, UI.symbol("group", GOLD), 0, 18, 27, 27)
	UI.place(_summary, _teams, 37, 0, 64, 62)
	UI.place(_summary, UI.symbol("cup", GOLD), 106, 18, 26, 26)
	UI.place(_summary, _target, 143, 0, 130, 62)
	var practice := UI.button("PRACTICE SETUP", _setup.open.bind(_menu), false, 23)
	_glass(practice)
	UI.place(_summary, practice, 303, 0, 197, 62)
	UI.place(d, _invite, 0, 443, WIDTH, 62)
	_play = UI.button("PLAY", _start, true, 47, "play")
	_play.add_theme_font_override("font", UI.DISPLAY)
	_play.add_theme_stylebox_override("normal", UI.box(GOLD))
	_play.add_theme_stylebox_override("hover", UI.box(Color("ffc54d")))
	_play.add_theme_stylebox_override("pressed", UI.box(Color("e6981c")))
	_play.draw.connect(_draw_play)
	UI.place(d, _play, 0, 522, WIDTH, 86)
	var weapons := UI.button("WEAPONS", _open_weapons, false, 24, "swap")
	_glass(weapons)
	UI.place(_menu, weapons, -380, 30, 188, 62, 1.0)
	_sound = UI.button("", _mute, false, 29, "speaker")
	_sound.tooltip_text = "Toggle sound"
	_update_sound_icon()
	_glass(_sound)
	UI.place(_menu, _sound, -178, 30, 62, 62, 1.0)
	var settings := UI.button("", _options.open.bind(_menu), false, 28, "gear")
	settings.name = "SETTINGS"
	settings.tooltip_text = "Settings"
	_glass(settings)
	UI.place(_menu, settings, -104, 30, 62, 62, 1.0)

func _glass(b: Button) -> void:
	b.add_theme_stylebox_override("normal", UI.box(Color("142234da"), Color("b8d8ed5f")))
	b.add_theme_stylebox_override("hover", UI.box(Color("293d52"), FROST))
	b.add_theme_stylebox_override("pressed", UI.box(INK, GOLD))

func _draw_play() -> void:
	for i in 3:
		var x := WIDTH - 66 + i * 17
		_play.draw_colored_polygon(PackedVector2Array([Vector2(x, 66), Vector2(x + 13, 20),
				Vector2(x + 21, 20), Vector2(x + 8, 66)]), Color(INK, 0.12 + i * 0.08))

func _tile(title: String, action: Callable, index: int, is_map: bool) -> Button:
	var b := UI.button("", action)
	b.name = title
	b.accessibility_name = title
	b.toggle_mode = true
	_glass(b)
	b.draw.connect(_draw_tile.bind(b, index, is_map))
	UI.place(_dashboard, b, index * (TILE + 14), 294 if is_map else 150, TILE, 134 if is_map else 86)
	return b

func _draw_tile(b: Button, index: int, is_map: bool) -> void:
	var box := Rect2(Vector2.ZERO, b.size)
	if is_map:
		b.draw_texture_rect_region(MAPS[index], box.grow(-1), Rect2(430, 50, 940, 515))
		b.draw_texture_rect(_shade, Rect2(0, 32, TILE, 102), false)
	if b.button_pressed:
		if not is_map:
			b.draw_rect(box, Color("ffb42a29"))
		b.draw_rect(box.grow(-1.5), GOLD, false, 3)
		b.draw_colored_polygon(PackedVector2Array([Vector2(TILE - 36, 1), Vector2(TILE - 1, 1),
				Vector2(TILE - 1, 36)]), GOLD)
		b.draw_texture_rect(CHECK, Rect2(TILE - 20, 3, 17, 17), false, INK)

func _select_mode(index: int) -> void:
	_online = index == 1
	_summary.visible = not _online
	_invite.visible = _online
	for i in _modes.size():
		_modes[i].set_pressed_no_signal(i == index)

func _select_arena(index: int) -> void:
	Settings.practice.map_id = index
	for i in _arenas.size():
		_arenas[i].set_pressed_no_signal(i == index)
	queue_redraw()

func _update_practice() -> void:
	var rules := Settings.practice
	_teams.text = "%dv%d" % [rules.blue_size, rules.red_size]
	_target.text = "First to %d" % rules.rounds_to_win
	_select_arena(rules.map_id)
	_select_mode(int(_online))
	_focus_play()

func _focus_play() -> void:
	_play.grab_focus()

func _mute() -> void:
	Settings.muted = not Settings.muted
	Settings.update_mute()
	Settings.save()
	_update_sound_icon()

func _update_sound_icon() -> void:
	_sound.icon = UI.icon("muted" if Settings.muted else "speaker")

func _open_weapons() -> void:
	_weapons = load("res://scripts/weapons.gd").new()
	_menu.hide()
	add_child(_weapons)
	_weapons.tree_exited.connect(_return_from_room)

func _start() -> void:
	if _online:
		_room = load("res://scripts/rooms/room_menu.gd").new()
		add_child(_room)
		_menu.hide()
		_room.tree_exited.connect(_return_from_room)
		_room.open(Settings.practice.map_id)
		return
	_play.disabled = true
	SFX.set_menu(false)
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _return_from_room() -> void:
	if is_inside_tree() and get_tree().current_scene == self:
		_menu.show()
		_focus_play()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _menu and not is_instance_valid(_room):
		if is_instance_valid(_weapons):
			_weapons.queue_free()
		elif _options.visible:
			_options.close()
		elif _setup.visible:
			_setup.close()
		else:
			get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		if is_instance_valid(_weapons):
			_weapons.queue_free()
		elif _setup.visible:
			_setup.close()
