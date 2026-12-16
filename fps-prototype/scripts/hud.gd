class_name HUD
extends CanvasLayer
## Built in code with anchors and containers so it scales to any window shape. Driven by signals
## and by the match manager; nothing here polls the game each frame except the crosshair.

signal resume_requested
signal restart_requested
signal lobby_requested
signal pause_requested
signal buy_requested(item_id: StringName)
signal ready_requested

const UI := preload("res://scripts/game_ui.gd")
const BLUE := Color("8db8d3")
const RED := Color("eb7961")
const GOLD := Color("efbd58")
const PIP_OFF := Color(0.22, 0.22, 0.25, 0.9)

var _player: Player
var _reticle: Reticle
var _hp_bar: ProgressBar
var _hp_label: Label
var _armor_bar: ProgressBar
var _weapon_label: Label
var _ammo_label: Label
var _reload_bar: ProgressBar
var _blue_score: Label
var _red_score: Label
var _timer_label: Label
var _round_label: Label
var _coins_label: Label
var _blue_pips: Array[ColorRect] = []
var _red_pips: Array[ColorRect] = []
var _feed: VBoxContainer
var _message: Label
var _vignette: TextureRect
var _debug: Label
var _pause_panel: Control
var _over_panel: Control
var _over_label: Label
var _buy_panel: LoadoutMenu
var _options: Options
var _combat: Control
var _game: Control
var _over_stats: Label
var _resume_button: Button
var _restart_button: Button
var _ammo_box: Panel
var _charges: Label
var _damage_flash := 0.0
var _hp_frac := 1.0
var _msg_tween: Tween
var _reload_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build()

## Connect to a player and show its current state immediately (signals don't replay).
func bind(player: Player) -> void:
	_player = player
	player.health_changed.connect(_on_health_changed)
	player.armor_changed.connect(_on_armor_changed)
	player.damaged.connect(_on_damaged)
	var w := player.weapons
	w.ammo_changed.connect(_on_ammo_changed)
	w.weapon_switched.connect(func(_i: int, n: String) -> void: _weapon_label.text = n)
	w.reload_started.connect(_on_reload_started)
	w.reload_finished.connect(func() -> void: _reload_bar.visible = false)
	w.hit_confirmed.connect(_reticle.show_hit)
	w.spread_changed.connect(_on_spread_changed)
	_on_health_changed(player.health, player.max_health)
	_on_armor_changed(player.armor, player.max_armor)
	w.emit_state()

## On touch devices the bottom-right belongs to the fire buttons, so ammo moves under the coins.
func set_touch_layout(on: bool) -> void:
	_ammo_box.anchor_top = 0.0 if on else 1.0
	_ammo_box.anchor_bottom = _ammo_box.anchor_top
	_ammo_box.offset_top = 87 if on else -111
	_ammo_box.offset_bottom = _ammo_box.offset_top + 83

# ------------------------------------------------------------------ match display

func set_match_score(blue: int, red: int) -> void:
	_blue_score.text = str(blue)
	_red_score.text = str(red)

func set_round(n: int, first_to: int) -> void:
	_round_label.text = "ROUND %02d    /    FIRST TO %d" % [n, first_to]

func set_timer_text(text: String, urgent := false) -> void:
	_timer_label.text = text
	_buy_panel.set_timer(text, urgent)
	_timer_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35) if urgent else Color.WHITE)

func set_alive(blue_alive: int, red_alive: int) -> void:
	for i in _blue_pips.size():
		_blue_pips[i].color = BLUE if i < blue_alive else PIP_OFF
	for i in _red_pips.size():
		_red_pips[i].color = RED if i < red_alive else PIP_OFF

func set_charges(grenades: int, walls: int) -> void:
	_charges.text = "G   GRENADE  %s        Q   WALL  %s" % [
		"∞" if grenades < 0 else str(grenades), "∞" if walls < 0 else str(walls)]

func set_coins(n: int) -> void:
	_coins_label.text = str(n)

func show_message(text: String, seconds := 1.8, color := Color.WHITE) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", color)
	_message.modulate.a = 1.0
	if _msg_tween:
		_msg_tween.kill()
	_msg_tween = create_tween()
	_msg_tween.tween_interval(seconds)
	_msg_tween.tween_property(_message, "modulate:a", 0.0, 0.5)

func add_feed(text: String, color: Color) -> void:
	var l := _label(text, 20)
	l.add_theme_color_override("font_color", color)
	_feed.add_child(l)
	while _feed.get_child_count() > 5:
		_feed.get_child(0).queue_free()
		_feed.remove_child(_feed.get_child(0))
	var tw := l.create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)

func clear_feed() -> void:
	for c in _feed.get_children():
		c.queue_free()

# ------------------------------------------------------------------ buy menu

func show_buy(coins: int, owned: Array, rebuy_cost: int) -> void:
	_buy_panel.set_rebuy(rebuy_cost)
	_combat.hide()
	_buy_panel.show_offers(coins, owned, _round_label.text)

func refresh_buy(coins: int, owned: Array) -> void:
	_buy_panel.refresh(coins, owned)

func hide_buy() -> void:
	_buy_panel.hide()
	_combat.show()

func is_buy_open() -> bool:
	return _buy_panel.visible

func show_match_end(victory: bool, blue: int, red: int, kills: int, headshots: int) -> void:
	_pause_panel.hide()
	_game.hide()
	_buy_panel.hide()
	_over_label.text = "VICTORY" if victory else "DEFEAT"
	_over_label.add_theme_color_override("font_color", BLUE if victory else RED)
	_over_stats.text = "%d  :  %d   ROUNDS       /       %d  KILLS       /       %d  HEADSHOTS" % [blue, red, kills, headshots]
	_over_panel.show()
	_restart_button.grab_focus()

func show_pause(on: bool) -> void:
	_game.visible = not on
	_pause_panel.visible = on
	if on:
		_resume_button.grab_focus()
	elif _buy_panel.visible:
		_buy_panel.focus_selected()

func close_settings() -> bool:
	if not _options.visible:
		return false
	_options.close()
	return true

func set_debug(on: bool) -> void:
	_debug.visible = on

func is_debug_visible() -> bool:
	return _debug.visible

func set_debug_text(t: String) -> void:
	_debug.text = t

# ------------------------------------------------------------------ signal handlers

func _on_health_changed(current: float, maximum: float) -> void:
	_hp_bar.max_value = maximum
	_hp_bar.value = current
	_hp_label.text = str(ceili(current))
	_hp_frac = current / maximum

func _on_armor_changed(current: float, maximum: float) -> void:
	_armor_bar.max_value = maximum
	_armor_bar.value = current
	_armor_bar.visible = current > 0.0

func _on_damaged(_amount: float, from_pos: Vector3) -> void:
	_damage_flash = 1.0
	_reticle.show_damage_from(from_pos)

func _on_ammo_changed(mag: int, reserve: int, _weapon_name: String) -> void:
	_ammo_label.text = "%d / %s" % [mag, "∞" if reserve < 0 else str(reserve)]
	_ammo_label.add_theme_color_override("font_color", Color(1, 0.35, 0.3) if mag == 0 else Color.WHITE)

func _on_reload_started(duration: float) -> void:
	_reload_bar.visible = true
	_reload_bar.value = 0.0
	if _reload_tween:
		_reload_tween.kill()
	_reload_tween = create_tween()
	_reload_tween.tween_property(_reload_bar, "value", 1.0, duration)

func _on_spread_changed(deg: float) -> void:
	var vp_h := get_viewport().get_visible_rect().size.y
	_reticle.target_gap = 5.0 + Ballistics.spread_to_pixels(deg, _player.camera.fov, vp_h)

func _process(delta: float) -> void:
	if _player == null:
		return
	_reticle.ads_amount = _player.weapons.ads_amount
	_reticle.scope_amount = _player.weapons.scope_amount() if not _player.dead else 0.0
	_reticle.player_pos = _player.global_position
	_reticle.camera_yaw = _player.camera_rig.global_rotation.y
	_damage_flash = maxf(_damage_flash - delta * 2.2, 0.0)
	var low := clampf((0.35 - _hp_frac) / 0.35, 0.0, 1.0) * 0.45
	_vignette.modulate.a = clampf(maxf(_damage_flash * 0.65, low), 0.0, 1.0)

# ------------------------------------------------------------------ construction

func _label(text: String, size: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UI.label(text, size)
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 3)
	return l

func _bar(fill: Color, min_size: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = min_size
	b.max_value = 1.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b

func _pips(parent: HBoxContainer, store: Array[ColorRect]) -> void:
	for i in 4:
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(16, 6)
		r.color = PIP_OFF
		parent.add_child(r)
		store.append(r)

func _build() -> void:
	_game = Control.new()
	add_child(_game)
	_game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat = Control.new()
	_game.add_child(_combat)
	_combat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_combat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.8, 0.0, 0.0, 0.0), Color(0.8, 0.0, 0.0, 0.0), Color(0.8, 0.0, 0.0, 0.75)])
	grad.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	_vignette = TextureRect.new()
	_vignette.texture = gt
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	_combat.add_child(_vignette)

	_reticle = Reticle.new()
	_reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_combat.add_child(_reticle)

	var top := UI.panel(Color("171b16c9"))
	UI.place(_combat, top, -202, 18, 404, 63, 0.5)
	_blue_score = UI.label("0", 39, UI.DISPLAY, BLUE, HORIZONTAL_ALIGNMENT_CENTER)
	_red_score = UI.label("0", 39, UI.DISPLAY, RED, HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(top, _blue_score, 98, 2, 48, 55)
	UI.place(top, _red_score, 258, 2, 48, 55)
	_timer_label = UI.label("--:--", 30, UI.BOLD, UI.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(top, _timer_label, 148, 3, 108, 52)
	for i in 2:
		var tint := BLUE if i == 0 else RED
		var x := 17 if i == 0 else 308
		var title := "BLUE" if i == 0 else "RED"
		UI.place(top, UI.label(title, 19, UI.BOLD, tint, HORIZONTAL_ALIGNMENT_CENTER), x, 6, 79, 31)
		var pips := HBoxContainer.new()
		pips.add_theme_constant_override("separation", 5)
		UI.place(top, pips, x, 40, 79, 6)
		_pips(pips, _blue_pips if i == 0 else _red_pips)
		UI.place(top, UI.panel(tint), 0 if i == 0 else 290, 60, 114, 3)
	_round_label = _label("", 19, HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(top, _round_label, 15, 66, 374, 30)
	var cash := UI.panel(Color("151915b8"))
	UI.place(_combat, cash, -179, 24, 145, 51, 1.0)
	UI.place(cash, UI.symbol("coin", GOLD), 15, 12, 26, 26)
	_coins_label = UI.label("0", 27, UI.BOLD, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.place(cash, _coins_label, 42, 0, 86, 49)
	var status := UI.panel(Color("151915b8"))
	UI.place(_combat, status, 42, -97, 328, 68, 0.0, 1.0)
	UI.place(status, UI.label("+", 40, UI.BOLD, Color("fff3cf")), 17, 1, 36, 60)
	_hp_label = UI.label("100", 35)
	UI.place(status, _hp_label, 46, 0, 67, 62)
	_hp_bar = _bar(Color("fff3cf"), Vector2(198, 13))
	UI.place(status, _hp_bar, 111, 32, 198, 13)
	_armor_bar = _bar(BLUE, Vector2(198, 6))
	UI.place(status, _armor_bar, 111, 20, 198, 6)
	_charges = UI.label("", 21, UI.BOLD, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(_combat, _charges, -168, -67, 336, 43, 0.5, 1.0)
	_charges.add_theme_stylebox_override("normal", UI.box(Color("151915bc")))
	_ammo_box = UI.panel(Color("151915b8"))
	UI.place(_combat, _ammo_box, -247, -111, 213, 83, 1.0, 1.0)
	_weapon_label = UI.label("", 19, UI.BOLD, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_ammo_label = UI.label("0 / 0", 39, UI.DISPLAY, UI.PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.place(_ammo_box, _weapon_label, 5, 1, 189, 30)
	UI.place(_ammo_box, _ammo_label, 5, 22, 189, 54)
	UI.place(_ammo_box, UI.panel(UI.GOLD), 209, 0, 4, 83)
	_reload_bar = _bar(UI.GOLD, Vector2(120, 6))
	UI.place(_combat, _reload_bar, -60, 51, 120, 6, 0.5, 0.5)
	_reload_bar.hide()
	_message = _label("", 52, HORIZONTAL_ALIGNMENT_CENTER)
	_message.add_theme_font_override("font", UI.DISPLAY)
	UI.place(_combat, _message, -400, 138, 800, 80, 0.5)
	_message.modulate.a = 0.0
	_feed = VBoxContainer.new()
	UI.place(_combat, _feed, 44, 110, 330, 30)
	_debug = _label("", 16)
	UI.place(_combat, _debug, 10, 10, 300, 35)
	_debug.hide()
	_buy_panel = LoadoutMenu.new()
	_game.add_child(_buy_panel)
	_buy_panel.purchased.connect(buy_requested.emit)
	_buy_panel.ready_pressed.connect(ready_requested.emit)
	_buy_panel.pause_pressed.connect(pause_requested.emit)
	_buy_panel.hide()
	_build_menus()

func _build_menus() -> void:
	_options = Options.new()
	add_child(_options)
	_options.hide()
	_pause_panel = _overlay()
	UI.place(_pause_panel, UI.label("PAUSED", 79, UI.DISPLAY, UI.PAPER, HORIZONTAL_ALIGNMENT_CENTER),
			-280, -265, 560, 104, 0.5, 0.5)
	_resume_button = UI.button("RESUME", resume_requested.emit, true, 31, "play")
	UI.place(_pause_panel, _resume_button, -210, -125, 420, 76, 0.5, 0.5)
	var settings := UI.button("SETTINGS", _options.open.bind(_pause_panel), false, 27, "gear")
	UI.place(_pause_panel, settings, -210, -35, 420, 76, 0.5, 0.5)
	_options.closed.connect(settings.grab_focus)
	UI.place(_pause_panel, UI.button("RESTART MATCH", restart_requested.emit), -210, 55, 420, 76, 0.5, 0.5)
	UI.place(_pause_panel, UI.button("MAIN MENU", lobby_requested.emit), -210, 145, 420, 76, 0.5, 0.5)
	_over_panel = _overlay()
	_over_label = UI.label("", 136, UI.DISPLAY, BLUE, HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(_over_panel, _over_label, -480, -213, 960, 183, 0.5, 0.5)
	_over_stats = UI.label("", 31, UI.BOLD, UI.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(_over_panel, _over_stats, -491, -12, 982, 64, 0.5, 0.5)
	_restart_button = UI.button("PLAY AGAIN", restart_requested.emit, true, 30, "play")
	UI.place(_over_panel, _restart_button, -337, 108, 328, 85, 0.5, 0.5)
	UI.place(_over_panel, UI.button("MAIN MENU", lobby_requested.emit), 9, 108, 328, 85, 0.5, 0.5)

func _overlay() -> Control:
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.shade(root, Color("0e120fe1"))
	root.hide()
	return root
