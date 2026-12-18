extends Control

const UI := preload("res://scripts/game_ui.gd")
const PracticeSetup := preload("res://scripts/practice_setup.gd")
const MAPS := PracticeSetup.MAPS
const WORDMARK := preload("res://art/lobby/wordmark.png")
const GOLD := Color("ffb329")
const INK := Color("0a121e")
const FROST := Color("aeccdc")
const WIDTH := 348
const TILE := 169
const MARGIN := 36
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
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
var _skin: Label
var _tier: Label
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
	_teams = UI.label("", 21)
	_target = UI.label("", 21)
	_summary = Control.new()
	_invite = UI.label("Create a room or join with a code", 21, UI.BODY, UI.PAPER, CENTER)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SFX.set_menu(true)
	_wash.gradient = Gradient.new()
	_wash.gradient.offsets = PackedFloat32Array([0, 0.26, 0.52, 0.74, 1])
	_wash.gradient.colors = PackedColorArray([Color("091323cc"), Color("12223515"), Color("12223500"),
			Color("12223516"), Color("0d1a2a95")])
	_wash.fill_to = Vector2.RIGHT
	_shade.gradient = Gradient.new()
	_shade.gradient.colors = PackedColorArray([Color("050c1600"), Color("050c16f8")])
	_shade.fill_to = Vector2.DOWN
	_menu.name = "Menu"
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_menu.visibility_changed.connect(_sync_stage)
	_menu.draw.connect(_draw_menu)
	UI.place(_menu, _dashboard, -WIDTH - MARGIN, -338 - MARGIN, WIDTH, 338, 1, 1)
	_build_menu()
	add_child(_options)
	_options.hide()
	_options.closed.connect(_focus_play)
	add_child(_setup)
	_setup.closed.connect(_update_practice)
	resized.connect(_layout)
	_layout()
	_update_practice()
	_sync_stage()

func _sync_stage() -> void:
	_stage.visible = _menu.visible
	_stage.set_process(_menu.visible)

	if not _menu.visible:
		return
	_stage.show_weapon(Settings.lobby_gun, Settings.lobby_level)
	var armed := Settings.lobby_gun != &""
	_skin.visible = armed
	_tier.visible = armed
	if armed:
		_skin.text = Settings.Evo.SKINS[Settings.lobby_gun][0].to_upper()
		_tier.text = "WINTER EVO    /    LV. %02d" % Settings.lobby_level
		_tier.add_theme_color_override("font_color", Settings.Evo.accent(Settings.lobby_gun))

func _layout() -> void:
	var height := minf(size.y, size.x * 0.58)
	_stage.size = Vector2(height * 4 / 3, height)
	_stage.position = Vector2(roundf((size.x - _stage.size.x) / 2), size.y - height)
	queue_redraw()

func _draw() -> void:
	var map: Texture2D = MAPS[Settings.practice.map_id]
	var extent := map.get_size() * maxf(size.x / map.get_width(), size.y / map.get_height())
	draw_texture_rect(map, Rect2((size - extent) / 2, extent), false)
	draw_texture_rect(_wash, Rect2(Vector2.ZERO, size), false)
	draw_texture_rect(_shade, Rect2(0, size.y * 0.42, size.x, size.y * 0.58), false)

func _draw_menu() -> void:
	_menu.draw_texture_rect(_shade, Rect2(0, size.y - 155, size.x, 155), false)
	_menu.draw_texture_rect(WORDMARK, Rect2(MARGIN, 37, 309, 54), false)
	for i in 3:
		var x := MARGIN + 3 + 8 * i
		_menu.draw_line(Vector2(x, 118), Vector2(x + 5, 102), GOLD, 4, true)

func _build_menu() -> void:
	UI.place(_menu, UI.label("DEV BY MIZAN", 20, UI.BOLD, GOLD), MARGIN + 34, 94, 240, 34)
	_tier = UI.label("", 21)
	_skin = UI.label("", 42, UI.DISPLAY)
	UI.place(_menu, _tier, MARGIN, -215, WIDTH, 32, 0, 1)
	UI.place(_menu, _skin, MARGIN, -188, WIDTH, 56, 0, 1)
	var weapons := UI.button("WEAPONS", _open_weapons, false, 24, "swap")
	_glass(weapons)
	UI.place(_menu, weapons, MARGIN, -116, TILE, 80, 0, 1)
	var character := UI.button("CHARACTER", func(): pass, false, 23)
	character.disabled = true
	character.tooltip_text = "Character selection is locked"
	character.add_theme_stylebox_override("disabled", UI.box(Color("101e2de0"), Color("b8d8ed44")))
	character.add_theme_color_override("font_disabled_color", Color("a6b6c4"))
	character.add_theme_constant_override("outline_size", 0)
	character.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	character.get_theme_stylebox("disabled").content_margin_right = 18
	character.draw.connect(_draw_lock.bind(character))
	UI.place(_menu, character, MARGIN + TILE + 10, -116, TILE, 80, 0, 1)
	_sound = UI.button("", _mute, false, 29, "speaker")
	_sound.tooltip_text = "Toggle sound"
	_update_sound_icon()
	_glass(_sound)
	UI.place(_menu, _sound, -MARGIN - 136, 32, 62, 62, 1.0)
	var settings := UI.button("", _options.open.bind(_menu), false, 28, "gear")
	settings.name = "SETTINGS"
	settings.tooltip_text = "Settings"
	_glass(settings)
	UI.place(_menu, settings, -MARGIN - 62, 32, 62, 62, 1.0)
	for i in 2:
		var title := "PLAY WITH BOTS" if i == 0 else "CUSTOM"
		var mode := _tile(title, _select_mode.bind(i), i, false)
		_modes.append(mode)
		UI.place(mode, UI.symbol("pad" if i == 0 else "group"), 12 if i == 0 else 25, 18, 26, 26)
		UI.place(mode, UI.label(title, 20), 45 if i == 0 else 60, 0, 126, 62)
	for i in MAPS.size():
		var title: String = PracticeRules.ARENAS[i]
		var arena := _tile(title, _select_arena.bind(i), i, true)
		_arenas.append(arena)
		UI.place(arena, UI.label(title.to_upper(), 25, UI.DISPLAY), 12, 45, 145, 42)
	UI.place(_dashboard, _summary, 0, 176, WIDTH, 60)
	UI.place(_summary, UI.symbol("group", GOLD), 0, 18, 23, 23)
	UI.place(_summary, _teams, 30, 0, 57, 60)
	UI.place(_summary, UI.symbol("cup", GOLD), 82, 18, 23, 23)
	UI.place(_summary, _target, 111, 0, 87, 60)
	var practice := UI.button("PRACTICE SETUP", _setup.open.bind(_menu), false, 19)
	_glass(practice)
	UI.place(_summary, practice, 204, 4, 144, 52)
	UI.place(_dashboard, _invite, 0, 176, WIDTH, 60)
	_play = UI.button("PLAY", _start, true, 44, "play")
	_play.add_theme_font_override("font", UI.DISPLAY)
	_play.add_theme_stylebox_override("normal", UI.box(GOLD))
	_play.add_theme_stylebox_override("hover", UI.box(Color("ffc54d")))
	_play.add_theme_stylebox_override("pressed", UI.box(Color("e6981c")))
	_play.draw.connect(_draw_play)
	UI.place(_dashboard, _play, 0, 258, WIDTH, 80)

func _draw_lock(button: Button) -> void:
	var color := Color("a6b6c4")
	button.draw_arc(Vector2(28, 37), 7, PI, TAU, 16, color, 3, true)
	button.draw_rect(Rect2(17, 37, 22, 16), color)
	button.draw_circle(Vector2(28, 44), 2.5, INK)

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
	UI.place(_dashboard, b, index * (TILE + 10), 73 if is_map else 0, TILE, 90 if is_map else 62)
	return b

func _draw_tile(b: Button, index: int, is_map: bool) -> void:
	var box := Rect2(Vector2.ZERO, b.size)
	if is_map:
		b.draw_texture_rect_region(MAPS[index], box.grow(-1), Rect2(430, 50, 940, 515))
		b.draw_texture_rect(_shade, Rect2(0, 0, TILE, 90), false)
	if b.button_pressed:
		if not is_map:
			b.draw_rect(box, Color("ffb42a29"))
		b.draw_rect(box.grow(-1.5), GOLD, false, 3)
		b.draw_colored_polygon(PackedVector2Array([Vector2(TILE - 26, 1), Vector2(TILE - 1, 1),
				Vector2(TILE - 1, 26)]), GOLD)
		b.draw_texture_rect(CHECK, Rect2(TILE - 15, 3, 12, 12), false, INK)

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
