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
const Layout := preload("res://scripts/touch_layout.gd")
const Scoreboard := preload("res://scripts/scoreboard.gd")
const Evo := preload("res://scripts/frost_evo.gd")
const FrostEffects := preload("res://scripts/frost_effects.gd")
const GAME_LAYER := 10
const BLUE := Scoreboard.BLUE
const RED := Scoreboard.RED
const GOLD := Color("efbd58")
const PIP_OFF := Color(0.22, 0.22, 0.25, 0.9)

var _frost := FrostEffects.new()
var _finisher_time := 0.0
var _report_tween: Tween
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
var _rescue: Panel
var _rescue_text: Label
var _rescue_bar: ProgressBar
var _recap: Label
var _damage_lane := 0
var _round_panel: Control
var _round_board := Scoreboard.new()
var _final_board := Scoreboard.new()
var _final_rows: Array[Dictionary] = []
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
	layer = GAME_LAYER
	_build()

## Connect to a player and show its current state immediately (signals don't replay).
func bind(player: Player) -> void:
	_player = player
	player.health_changed.connect(_on_health_changed)
	player.armor_changed.connect(_on_armor_changed)
	player.damaged.connect(_on_damaged)
	var w := player.weapons
	w.ammo_changed.connect(_on_ammo_changed)
	w.weapon_switched.connect(_on_weapon)
	w.frost_traced.connect(_on_frost_trail)
	w.shot_fired.connect(func(_origin, _noise): _local_fx(&"spread"))
	w.reload_started.connect(_on_reload_started)
	w.reload_finished.connect(_on_reload_finished)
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
	layer = GAME_LAYER
	if _report_tween:
		_report_tween.kill()
	_frost.clear()
	_finisher_time = 0.0
	_round_panel.modulate.a = 1.0
	_round_panel.hide()
	_combat.visible = not _buy_panel.visible
	_clear_status()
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

func set_charges(grenades: int) -> void:
	_charges.text = "G   GRENADE   %s" % ("∞" if grenades < 0 else str(grenades))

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

func set_rescue(text: String, progress: float) -> void:
	_rescue.visible = not text.is_empty()
	_rescue_text.text = text
	_rescue_bar.value = clampf(progress, 0.0, 1.0)

func show_recap(text: String) -> void:
	set_rescue("", 0.0)
	_recap.visible = not text.is_empty()
	_recap.text = "DEATH RECAP     /     " + text if not text.is_empty() else ""

func _clear_status() -> void:
	show_recap("")
	_message.modulate.a = 0.0
	if _msg_tween:
		_msg_tween.kill()

func show_damage(amount: int, head: bool) -> void:
	if amount <= 0:
		return
	var number := _label(str(amount), 34 if head else 28, HORIZONTAL_ALIGNMENT_CENTER)
	number.add_theme_color_override("font_color", GOLD if head else Color.WHITE)
	var x := 4 + _damage_lane * 45
	_damage_lane = (_damage_lane + 1) % 3
	UI.place(_combat, number, x, -64, 74, 44, 0.5, 0.5)
	var motion := number.create_tween()
	motion.tween_property(number, "position:y", number.position.y - 74, 0.64)
	motion.parallel().tween_property(number, "modulate:a", 0.0, 0.32).set_delay(0.32)
	motion.tween_callback(number.queue_free)

func add_feed(text: String, color: Color) -> void:
	var line := _label(text, 20)
	line.add_theme_color_override("font_color", color)
	_feed_line(line)

func _on_weapon(_index: int, label: String) -> void:
	if not _player.frozen and not _weapon_label.text.is_empty() and _weapon_label.text != label:
		_local_fx(&"switch")
	_weapon_label.text = label

func _on_frost_trail(start: Vector3, end: Vector3, tint: Color) -> void:
	var camera := _player.camera
	if not camera.is_position_behind(start) and not camera.is_position_behind(end):
		_frost.trail(camera.unproject_position(start), camera.unproject_position(end), tint)

func _local_fx(effect: StringName) -> void:
	var id := _player.weapons.current().id
	if Evo.unlocked(Settings.evo_level(id), effect):
		_frost.play(effect, Evo.accent(id))

func frost_hit(id: StringName, level: int) -> void:
	if Evo.unlocked(level, &"hit"):
		_frost.play(&"hit", Evo.accent(id))

func add_elimination(killer: String, victim: String, weapon: String, head: bool, color: Color,
		id := &"", level := 0, local_enemy_kill := false, last := false) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	var plate := PanelContainer.new()
	var style := UI.box(Color("131611db"))
	style.content_margin_left = 10
	style.content_margin_right = 10
	plate.add_theme_stylebox_override("panel", style)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	plate.add_child(line)
	line.add_child(UI.label(killer, 21, UI.BOLD, color))
	if "grenade" in weapon.to_lower():
		var icon := UI.symbol("grenade")
		icon.custom_minimum_size = Vector2(22, 22)
		line.add_child(icon)
	else:
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(38, 26)
		icon.draw.connect(_draw_feed_icon.bind(icon, weapon.to_lower()))
		line.add_child(icon)
	line.add_child(UI.label(weapon, 17, UI.BOLD, UI.MUTED))
	if head:
		var mark := Control.new()
		mark.custom_minimum_size = Vector2(22, 26)
		mark.draw.connect(_draw_headshot.bind(mark))
		line.add_child(mark)
	line.add_child(UI.label(victim, 21))
	_feed_line(plate)
	if Evo.unlocked(level, &"feed"):
		_frost.style_feed(plate, Evo.accent(id))
		if last:
			_finisher_time = 0.94
	if local_enemy_kill and level > 0:
		var tint := Evo.accent(id)
		if last:
			_frost.stop(&"confirm")
			_frost.play(&"final", tint)
			var crown := Evo.unlocked(level, &"quatra")
			if crown:
				_frost.play(&"quatra", tint)
			_finisher_time = FrostEffects.LIFE[&"quatra" if crown else &"final"] * 0.78
		elif Evo.unlocked(level, &"confirm"):
			_frost.play(&"confirm", tint)

func _draw_feed_icon(icon: Control, key: String) -> void:
	if key == "pistol":
		icon.draw_rect(Rect2(7, 6, 24, 6), UI.PAPER)
		icon.draw_line(Vector2(13, 10), Vector2(10, 21), UI.PAPER, 6)
		return
	icon.draw_rect(Rect2(10, 8, 18, 6), UI.PAPER)
	icon.draw_rect(Rect2(26, 9, 12, 3), UI.PAPER)
	icon.draw_line(Vector2(1, 15), Vector2(12, 10), UI.PAPER, 6)
	icon.draw_line(Vector2(13, 12), Vector2(10, 20), UI.PAPER, 4)
	if key in ["awm", "sniper"]:
		icon.draw_rect(Rect2(11, 3, 13, 3), UI.PAPER)
	elif key in ["m590", "m1887", "mag-7"]:
		icon.draw_rect(Rect2(21, 13, 13, 2), UI.PAPER)
	else:
		icon.draw_line(Vector2(19, 13), Vector2(22, 21), UI.PAPER, 5)

func _draw_headshot(mark: Control) -> void:
	var c := mark.size * 0.5
	mark.draw_circle(c, 8, GOLD, false, 2, true)
	mark.draw_circle(c, 3, GOLD)
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		mark.draw_line(c + dir * 5, c + dir * 11, GOLD, 2)

func _layout_feed() -> void:
	var edits := Layout.current()
	var area := Layout.announcement_rect(Layout.FEED, _combat.size, edits)
	var factor := area.size.x / Layout.FEED_SIZE.x
	var margin := Vector2.ONE * 6
	_feed.reset_size()
	if _feed.size.x > 0 and _combat.size.x > 2 * margin.x:
		factor = minf(factor, (_combat.size.x - 2 * margin.x) / _feed.size.x)
	_feed.scale = Vector2.ONE * factor
	# Keep the first message centred on the handle as wider rows arrive.
	var extent := _feed.size * factor
	var origin := area.position
	var moved := edits.has(Layout.FEED)
	for row in _feed.get_children():
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if moved else Control.SIZE_SHRINK_BEGIN
	if moved and _feed.get_child_count():
		var first: Control = _feed.get_child(0)
		origin = area.get_center() - Vector2(extent.x, first.get_combined_minimum_size().y * factor) * 0.5
	_feed.position = origin.clamp(margin, (_combat.size - extent - margin).max(margin))

func _feed_line(l: Control) -> void:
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

func show_round_report(winner: int, rows: Array[Dictionary], side := 0) -> void:
	_clear_status()
	if _finisher_time > 0.0:
		# Keep the final feed row and medal visible without covering the score.
		_round_panel.modulate.a = 0.0
		_report_tween = create_tween()
		_report_tween.tween_interval(_finisher_time)
		_report_tween.tween_property(_round_panel, "modulate:a", 1.0, 0.24)
		_report_tween.tween_callback(_combat.hide)
	else:
		_combat.hide()
	layer = 13  # Cover the touch controls during the round break.
	_round_panel.show()
	var result := "DRAW" if winner == -1 else ("ROUND WON" if winner == side else "ROUND LOST")
	var tint := GOLD if winner == -1 else (BLUE if winner == 0 else RED)
	var detail := _round_label.text + ("    /    REPLAY" if winner == -1 else "")
	_round_board.present(result, tint, detail, int(_blue_score.text), int(_red_score.text), rows)

func set_final_report(rows: Array[Dictionary]) -> void:
	_final_rows = rows

func show_match_end(victory: bool, blue: int, red: int, kills: int, headshots: int) -> void:
	_pause_panel.hide()
	_game.hide()
	_buy_panel.hide()
	_round_panel.hide()
	_clear_status()
	var stats := "MATCH TOTALS     /     YOUR KILLS   %d     /     HEADSHOTS   %d" % [kills, headshots]
	_final_board.present("VICTORY" if victory else "DEFEAT", BLUE if victory else RED,
			stats, blue, red, _final_rows, 90)
	_over_panel.show()
	_restart_button.grab_focus()

func online_controls() -> void:
	_pause_panel.get_node("RESTART MATCH").hide()
	_restart_button.text = "LEAVE ROOM"
	_final_board.get_node("MAIN MENU").hide()
	_restart_button.offset_left = -160
	_restart_button.offset_right = 160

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

func _on_reload_finished() -> void:
	_reload_bar.hide()
	_frost.stop(&"reload")

func _on_reload_started(duration: float) -> void:
	var id := _player.weapons.current().id
	if Settings.evo_level(id) > 0:
		_reload_bar.hide()
		_frost.play(&"reload", Evo.accent(id), "", duration)
		return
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
	_hp_label = UI.label("200", 35)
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
	_feed.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_combat.add_child(_feed)
	add_to_group(&"kill_feed_views")
	_feed.minimum_size_changed.connect(_layout_feed)
	_combat.resized.connect(_layout_feed)
	_layout_feed()
	_rescue = UI.panel(Color("121510e0"))
	UI.place(_combat, _rescue, -218, 90, 436, 64, 0.5, 0.5)
	_rescue_text = UI.label("", 23, UI.BOLD, UI.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(_rescue, _rescue_text, 8, 0, 420, 44)
	_rescue_bar = _bar(GOLD, Vector2(398, 7))
	_rescue_bar.step = 0.0
	UI.place(_rescue, _rescue_bar, 19, 45, 398, 7)
	_rescue.hide()
	_recap = UI.label("", 23, UI.BOLD, UI.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	_recap.add_theme_stylebox_override("normal", UI.box(Color("151915e1")))
	UI.place(_combat, _recap, -330, 94, 660, 56, 0.5, 0.5)
	_recap.hide()
	_debug = _label("", 16)
	UI.place(_combat, _debug, 10, 10, 300, 35)
	_debug.hide()
	_buy_panel = LoadoutMenu.new()
	_game.add_child(_buy_panel)
	_buy_panel.purchased.connect(buy_requested.emit)
	_buy_panel.ready_pressed.connect(ready_requested.emit)
	_buy_panel.pause_pressed.connect(pause_requested.emit)
	_buy_panel.hide()
	_round_panel = _overlay(_game)
	_round_panel.add_child(_round_board)
	_combat.add_child(_frost)
	_build_menus()

func _build_menus() -> void:
	_options = Options.new()
	add_child(_options)
	_options.hide()
	_pause_panel = _overlay(self)
	UI.place(_pause_panel, UI.label("PAUSED", 79, UI.DISPLAY, UI.PAPER, HORIZONTAL_ALIGNMENT_CENTER),
			-280, -265, 560, 104, 0.5, 0.5)
	_resume_button = UI.button("RESUME", resume_requested.emit, true, 31, "play")
	UI.place(_pause_panel, _resume_button, -210, -125, 420, 76, 0.5, 0.5)
	var settings := UI.button("SETTINGS", _options.open.bind(_pause_panel), false, 27, "gear")
	UI.place(_pause_panel, settings, -210, -35, 420, 76, 0.5, 0.5)
	_options.closed.connect(settings.grab_focus)
	UI.place(_pause_panel, UI.button("RESTART MATCH", restart_requested.emit), -210, 55, 420, 76, 0.5, 0.5)
	UI.place(_pause_panel, UI.button("MAIN MENU", lobby_requested.emit), -210, 145, 420, 76, 0.5, 0.5)
	_over_panel = _overlay(self)
	_over_panel.add_child(_final_board)
	_over_label = _final_board.title
	_over_stats = _final_board.subtitle
	_restart_button = UI.button("PLAY AGAIN", restart_requested.emit, true, 28, "play")
	UI.place(_final_board, _restart_button, -328, -72, 320, 72, 0.5, 1.0)
	UI.place(_final_board, UI.button("MAIN MENU", lobby_requested.emit), 8, -72, 320, 72, 0.5, 1.0)

func _overlay(parent: Node) -> Control:
	var root := Control.new()
	parent.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.shade(root, Color("0e120fe1"))
	root.hide()
	return root
