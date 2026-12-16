extends Control

const UI := preload("res://scripts/game_ui.gd")
const PracticeSetup := preload("res://scripts/practice_setup.gd")
const VISTA := preload("res://art/field/vista.webp")
const SOLDIER := preload("res://art/field/soldier.webp")
const WORDMARK := preload("res://art/field/breakline.webp")
var _menu: Control
var _guide: Control
var _options: Options
var _setup: PracticeSetup
var _teams: Label
var _target: Label
var _arena: Label
var _guide_title: Label
var _guide_goal: Label
var _play: Button
var _sound: Button
var _clock := 0.0
var _wash := GradientTexture2D.new()
var _floor := GradientTexture2D.new()

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SFX.set_menu(true)
	_wash.gradient = Gradient.new()
	_wash.gradient.offsets = PackedFloat32Array([0, 0.37, 0.565, 0.70, 1])
	_wash.gradient.colors = PackedColorArray([Color("0f1513d6"), Color("101410aa"), Color("1b18122d"),
			Color("100f0c00"), Color("14161074")])
	_wash.fill_to = Vector2.RIGHT
	_floor.gradient = Gradient.new()
	_floor.gradient.colors = PackedColorArray([Color("0b0d0900"), Color("0e100dce")])
	_floor.fill_to = Vector2.DOWN
	_menu = Control.new()
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_menu.draw.connect(_draw_brand)
	_options = Options.new()
	add_child(_options)
	_options.hide()
	_options.closed.connect(_focus_play)
	_setup = PracticeSetup.new()
	add_child(_setup)
	_setup.closed.connect(_update_practice)
	_build_guide()
	_build_menu()
	_update_practice()

func _update_practice() -> void:
	var rules := Settings.practice
	var teams := "%dv%d" % [rules.blue_size, rules.red_size]
	_teams.text = teams + " vs Bots"
	_target.text = "First to %d" % rules.rounds_to_win
	_arena.text = PracticeRules.ARENAS[rules.map_id]
	_guide_title.text = _arena.text.to_upper() + "   /   " + teams
	_guide_goal.text = "You play on the blue squad. Bots fill every other slot.\nFirst squad to win %d %s takes the match." % [
			rules.rounds_to_win, "round" if rules.rounds_to_win == 1 else "rounds"]
	_focus_play()

func _focus_play() -> void:
	_play.grab_focus()

func _draw() -> void:
	var scale_by := maxf(size.x / 2520.0, size.y / 1080.0)
	var field_size := VISTA.get_size() * scale_by
	var left := (size.x - field_size.x) * 0.5 + sin(_clock * 0.13) * 5
	draw_texture_rect(VISTA, Rect2(Vector2(left, 0), field_size), false)
	draw_texture_rect(_wash, Rect2(Vector2.ZERO, size), false)
	var hero_scale := minf(size.y / 1080.0, size.x / 1760.0)
	var pos := Vector2(size.x * 0.74 - SOLDIER.get_width() * hero_scale * 0.5,
			size.y - (1000.0 + sin(_clock * 1.48) * 2.0) * hero_scale)
	draw_texture_rect(SOLDIER, Rect2(pos, SOLDIER.get_size() * hero_scale), false)
	draw_texture_rect(_floor, Rect2(0, size.y * 0.65, size.x, size.y * 0.35), false)
	for i in 32:
		var t := fposmod(_clock * (0.046 + i % 4 * 0.009) + i * 0.618, 1.0)
		var p := Vector2(size.x * (0.40 + fmod(i * 0.347, 0.61)) - 92 * t, size.y * (1.04 - 0.49 * t))
		draw_circle(p, 0.8 + 0.48 * (i % 5), Color(1.0, 0.86, 0.53, 0.47 * sin(t * PI)), true, -1.0, true)

func _draw_brand() -> void:
	var base := Vector2(size.x * 0.067, size.y * 0.5)
	var title := Rect2(base + Vector2(1, -125), Vector2(580, 121.4))
	_menu.draw_texture_rect(WORDMARK, Rect2(title.position + Vector2(2, 4), title.size), false,
			Color("100e08aa"))
	_menu.draw_texture_rect(WORDMARK, title, false)
	_menu.draw_line(base + Vector2(2, -158), base + Vector2(53, -158), UI.GOLD, 3.0)
	_menu.draw_line(base + Vector2(252, -158), base + Vector2(305, -158), UI.GOLD, 3.0)

func _build_menu() -> void:
	var heading := UI.label("S Q U A D   C L A S H", 23, UI.BOLD, UI.GOLD)
	UI.place(_menu, heading, 67, -179, 220, 40, 0.067, 0.5)
	_teams = UI.label("", 24, UI.BODY)
	_target = UI.label("", 24, UI.BODY)
	_arena = UI.label("", 24, UI.BODY)
	var x := 4
	for item in [["group", _teams, 220], ["pin", _arena, 178], ["cup", _target, 180]]:
		UI.place(_menu, UI.symbol(item[0], UI.GOLD), x, 30, 26, 26, 0.067, 0.5)
		UI.place(_menu, item[1], x + 38, 20, item[2] - 58, 44, 0.067, 0.5)
		x += item[2]
		if item[1] != _target:
			UI.place(_menu, UI.panel(Color("d8cab67c")), x - 26, 31, 2, 23, 0.067, 0.5)
	_play = UI.button("PLAY", _start, true, 42, "play")
	_play.add_theme_font_override("font", UI.DISPLAY)
	UI.place(_menu, _play, 0, 109, 194, 84, 0.067, 0.5)
	UI.place(_menu, UI.button("PRACTICE SETUP", _setup.open.bind(_menu), false, 25), 208, 109, 193, 84, 0.067, 0.5)
	UI.place(_menu, UI.button("HOW TO PLAY", _open_guide, false, 24, "book"), 415, 109, 193, 84, 0.067, 0.5)
	_sound = UI.button("", _mute, false, 27, "speaker")
	_sound.tooltip_text = "Toggle sound"
	_update_sound_icon()
	UI.place(_menu, _sound, -306, 22, 64, 62, 1.0)
	UI.place(_menu, UI.button("SETTINGS", _options.open.bind(_menu), false, 24, "gear"), -230, 22, 178, 62, 1.0)

func _mute() -> void:
	Settings.muted = not Settings.muted
	Settings.update_mute()
	Settings.save()
	_update_sound_icon()

func _update_sound_icon() -> void:
	_sound.icon = UI.icon("muted" if Settings.muted else "speaker")

func _start() -> void:
	_play.disabled = true
	SFX.set_menu(false)
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _build_guide() -> void:
	_guide = Control.new()
	add_child(_guide)
	_guide.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.shade(_guide)
	var box := UI.panel(UI.PANEL, UI.LINE)
	UI.place(_guide, box, -466, -263, 932, 526, 0.5, 0.5)
	UI.place(box, UI.label("HOW TO PLAY", 51, UI.DISPLAY), 40, 13, 650, 82)
	_guide_title = UI.label("", 24, UI.BOLD, UI.GOLD)
	UI.place(box, _guide_title, 684, 28, 219, 50)
	var rows := [
		["01", "Squad up", ""],
		["02", "Gear up", "Spend credits on gear before each round, then select READY.\nUnused credits carry over. Your sidearm is always free."],
		["03", "Win the round", "Leave no rival standing. At timeout, higher standing HP wins. Equal HP replays the round."],
	]
	for i in rows.size():
		var y := 102 + i * 95
		UI.place(box, UI.panel(UI.LINE), 40, y, 852, 1)
		UI.place(box, UI.label(rows[i][0], 31, UI.DISPLAY, UI.GOLD), 42, y + 7, 52, 68)
		UI.place(box, UI.label(rows[i][1], 26), 99, y + 7, 160, 68)
		var detail := UI.label(rows[i][2], 21, UI.BODY, UI.MUTED)
		if i == 0:
			_guide_goal = detail
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UI.place(box, detail, 267, y + 2, 625, 83)
	var controls := "WASD move · Mouse look · V view · C shoulder · Esc pause\nHold G to aim a throw · Q wall · Hold E near an ally to revive"
	if TouchControls.device_has_touch():
		controls = "Left stick to move · Drag right to look · Eye to switch views\nHold grenade to preview · Tap wall · Hold cross to revive"
	UI.place(box, UI.label(controls, 21, UI.BODY), 40, 406, 625, 74)
	UI.place(box, UI.button("BACK", _close_guide, true, 27, "back"), 696, 409, 194, 70)
	_guide.hide()

func _open_guide() -> void:
	_menu.hide()
	_guide.show()
	_guide.find_child("BACK", true, false).grab_focus()

func _close_guide() -> void:
	_guide.hide()
	_menu.show()
	_focus_play()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if _options.visible:
			_options.close()
		elif _setup.visible:
			_setup.close()
		elif _guide.visible:
			_close_guide()
		else:
			get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		if _setup.visible:
			_setup.close()
		elif _guide.visible:
			_close_guide()

func _process(delta: float) -> void:
	if _menu.visible:
		_clock += delta
		queue_redraw()
